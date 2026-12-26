#import "TSWebDAVClient.h"
#import <objc/runtime.h>

NSString *const TSCloudErrorDomain = @"TSCloudErrorDomain";

static const NSUInteger TSCloudMaxListingBytes = 8 * 1024 * 1024;
static char TSCloudListStateKey;

static NSArray<NSString *> *TSCloudPathComponents(NSURL *url)
{
	NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:YES];
	if(!components) return nil;

	NSMutableArray<NSString *> *result = [NSMutableArray array];
	NSCharacterSet *separators = [NSCharacterSet characterSetWithCharactersInString:@"/\\"];
	for(NSString *encoded in [components.percentEncodedPath componentsSeparatedByString:@"/"])
	{
		if(encoded.length == 0) continue;
		NSString *part = encoded.stringByRemovingPercentEncoding;
		if(!part.length) return nil;
		NSString *decoded = part;
		for(NSUInteger pass = 0; pass < 2 && decoded.length; pass++)
		{
			if([decoded isEqualToString:@"."] || [decoded isEqualToString:@".."] ||
			   [decoded rangeOfCharacterFromSet:separators].location != NSNotFound ||
			   [decoded rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return nil;
			NSString *next = decoded.stringByRemovingPercentEncoding;
			if([next isEqualToString:decoded]) break;
			decoded = next;
		}
		[result addObject:part];
	}
	return result;
}

static NSString *TSCloudTrimmed(NSString *text)
{
	return [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
}

static NSInteger TSCloudHTTPStatus(NSString *status)
{
	if(!status.length) return 0;
	NSScanner *scanner = [NSScanner scannerWithString:status];
	NSCharacterSet *whitespace = NSCharacterSet.whitespaceAndNewlineCharacterSet;
	NSString *version = nil;
	NSString *code = nil;
	if(![scanner scanUpToCharactersFromSet:whitespace intoString:&version] || ![version hasPrefix:@"HTTP/"] ||
	   ![scanner scanUpToCharactersFromSet:whitespace intoString:&code] || code.length != 3 ||
	   [code rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location != NSNotFound) return 0;
	return code.integerValue;
}

static int64_t TSCloudContentLength(NSString *text)
{
	const char *digits = TSCloudTrimmed(text).UTF8String;
	if(!digits || !*digits) return -1;
	int64_t size = 0;
	for(const char *digit = digits; *digit; digit++)
	{
		if(*digit < '0' || *digit > '9' || size > (INT64_MAX - (*digit - '0')) / 10) return -1;
		size = size * 10 + (*digit - '0');
	}
	return size;
}

static BOOL TSCloudCredentialCharacterIsIllegal(NSString *text)
{
	return [text rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound;
}

@interface TSWebDAVClient ()
+ (NSURL *)URLWithHref:(NSString *)href relativeToURL:(NSURL *)directoryURL;
+ (NSError *)errorWithCode:(TSCloudErrorCode)code message:(NSString *)message;
+ (NSError *)errorForHTTPStatus:(NSInteger)status;
@end

@implementation TSWebDAVItem
@end

@interface TSCloudListState : NSObject
@property (nonatomic, strong) NSMutableData *data;
@property (nonatomic, strong) NSURL *directoryURL;
@property (nonatomic, copy) void (^completion)(NSArray<TSWebDAVItem *> *items, NSError *error);
@property (nonatomic, strong) NSError *error;
@end

@implementation TSCloudListState

- (instancetype)init
{
	self = [super init];
	if(self)
	{
		_data = [NSMutableData data];
	}
	return self;
}

@end

@interface TSWebDAVListingParser : NSObject <NSXMLParserDelegate>
@property (nonatomic, strong) NSURL *directoryURL;
@property (nonatomic, strong) NSURL *baseURL;
@property (nonatomic, assign) BOOL sawMultistatus;
@property (nonatomic, strong) NSError *directoryError;
@property (nonatomic, strong) NSMutableArray<TSWebDAVItem *> *items;
@end

@implementation TSWebDAVListingParser
{
	NSMutableArray<NSString *> *_elements;
	NSMutableSet<NSURL *> *_seen;
	NSInteger _responseStatus;
	NSInteger _propStatus;
	NSInteger _propFailure;
	BOOL _hasSuccessfulProperties;
	BOOL _hasResourceType;
	BOOL _propHasResourceType;
	BOOL _propIsDirectory;
	NSMutableString *_text;
	NSString *_href;
	NSString *_displayName;
	NSString *_lengthText;
	BOOL _isDirectory;
	NSString *_propDisplayName;
	NSString *_propLengthText;
}

- (instancetype)init
{
	self = [super init];
	if(self)
	{
		_items = [NSMutableArray array];
		_elements = [NSMutableArray array];
		_seen = [NSMutableSet set];
		_text = [NSMutableString string];
	}
	return self;
}

- (void)parser:(NSXMLParser *)parser didStartElement:(NSString *)elementName namespaceURI:(NSString *)namespaceURI qualifiedName:(NSString *)qName attributes:(NSDictionary<NSString *,NSString *> *)attributeDict
{
	NSString *local = [namespaceURI isEqualToString:@"DAV:"] ? elementName : @"";
	NSString *parent = _elements.lastObject;
	[_elements addObject:local];
	NSUInteger depth = _elements.count;
	[_text setString:@""];

	if(depth == 1 && [local isEqualToString:@"multistatus"])
	{
		_sawMultistatus = YES;
	}
	else if(depth == 2 && _sawMultistatus && [local isEqualToString:@"response"])
	{
		_href = nil;
		_displayName = nil;
		_lengthText = nil;
		_isDirectory = NO;
		_hasResourceType = NO;
		_responseStatus = 0;
		_propFailure = 0;
		_hasSuccessfulProperties = NO;
	}
	else if(depth == 3 && [parent isEqualToString:@"response"] && [local isEqualToString:@"propstat"])
	{
		_propStatus = 0;
		_propHasResourceType = NO;
		_propIsDirectory = NO;
		_propDisplayName = nil;
		_propLengthText = nil;
	}
	else if(depth == 5 && [parent isEqualToString:@"prop"] && [_elements[2] isEqualToString:@"propstat"] &&
	        [local isEqualToString:@"resourcetype"])
	{
		_propHasResourceType = YES;
	}
	else if(depth == 6 && _propHasResourceType && [parent isEqualToString:@"resourcetype"] &&
	        [_elements[3] isEqualToString:@"prop"] && [_elements[2] isEqualToString:@"propstat"] &&
	        [local isEqualToString:@"collection"])
	{
		_propIsDirectory = YES;
	}
}

- (void)parser:(NSXMLParser *)parser foundCharacters:(NSString *)string
{
	[_text appendString:string];
}

- (void)parser:(NSXMLParser *)parser foundIgnorableWhitespace:(NSString *)whitespace
{
	[_text appendString:whitespace];
}

- (void)parser:(NSXMLParser *)parser foundCDATA:(NSData *)CDATABlock
{
	NSString *text = [[NSString alloc] initWithData:CDATABlock encoding:NSUTF8StringEncoding];
	if(text) [_text appendString:text];
}

- (void)parser:(NSXMLParser *)parser didEndElement:(NSString *)elementName namespaceURI:(NSString *)namespaceURI qualifiedName:(NSString *)qName
{
	NSUInteger depth = _elements.count;
	NSString *local = _elements.lastObject;
	[_elements removeLastObject];
	NSString *parent = _elements.lastObject;
	if(depth == 5 && [parent isEqualToString:@"prop"] && [_elements[2] isEqualToString:@"propstat"])
	{
		if([local isEqualToString:@"displayname"]) _propDisplayName = [_text copy];
		if([local isEqualToString:@"getcontentlength"]) _propLengthText = [_text copy];
	}
	else if(depth == 4 && [parent isEqualToString:@"propstat"] && [local isEqualToString:@"status"])
	{
		_propStatus = TSCloudHTTPStatus(_text);
	}
	else if(depth == 3 && [parent isEqualToString:@"response"])
	{
		if([local isEqualToString:@"href"]) _href = [_text copy];
		if([local isEqualToString:@"status"]) _responseStatus = TSCloudHTTPStatus(_text);
		if([local isEqualToString:@"propstat"])
		{
			if(_propStatus >= 200 && _propStatus < 300)
			{
				_hasSuccessfulProperties = YES;
				if(TSCloudTrimmed(_propDisplayName).length > 0) _displayName = _propDisplayName;
				if(_propLengthText.length > 0) _lengthText = _propLengthText;
				if(_propHasResourceType)
				{
					_hasResourceType = YES;
					_isDirectory = _propIsDirectory;
				}
			}
			else if(_propStatus && !_propFailure) _propFailure = _propStatus;
		}
	}
	else if(depth == 2 && _sawMultistatus && [local isEqualToString:@"response"])
	{
		[self commitResponse];
	}
	[_text setString:@""];
}

- (void)commitResponse
{
	NSURL *url = [TSWebDAVClient URLWithHref:_href relativeToURL:self.directoryURL];
	if(![TSWebDAVClient isURL:url allowedForBaseURL:self.baseURL]) return;
	if(![TSWebDAVClient isURL:url allowedForBaseURL:self.directoryURL]) return;
	NSArray<NSString *> *path = TSCloudPathComponents(url);
	NSUInteger parentLength = TSCloudPathComponents(self.directoryURL).count;
	BOOL failed = _responseStatus && (_responseStatus < 200 || _responseStatus >= 300);
	if(path.count == parentLength)
	{
		if(failed) self.directoryError = [TSWebDAVClient errorForHTTPStatus:_responseStatus];
		else if(_propFailure && !_hasSuccessfulProperties) self.directoryError = [TSWebDAVClient errorForHTTPStatus:_propFailure];
		else if(_hasResourceType && !_isDirectory)
		{
			self.directoryError = [TSWebDAVClient errorWithCode:TSCloudErrorWebDAV message:@"The WebDAV URL points to a file. Enter the URL of a folder."];
		}
		return;
	}
	if(failed || path.count != parentLength + 1) return;

	BOOL directory = _hasResourceType ? _isDirectory : url.hasDirectoryPath;
	NSString *extension = path.lastObject.pathExtension.lowercaseString;
	BOOL archive = [extension isEqualToString:@"ipa"] || [extension isEqualToString:@"tipa"];
	if(directory)
	{
		url = [TSWebDAVClient directoryURLFromURL:url];
		if(![TSWebDAVClient isURL:url allowedForBaseURL:self.baseURL]) return;
	}
	else if(!archive)
	{
		return;
	}

	NSString *name = TSCloudTrimmed(_displayName);
	if(name.length == 0) name = path.lastObject;
	if(name.length == 0 || [name isEqualToString:@"."] || [name isEqualToString:@".."]) return;
	if([_seen containsObject:url]) return;
	[_seen addObject:url];

	TSWebDAVItem *item = [TSWebDAVItem new];
	item.name = name;
	item.url = url;
	item.directory = directory;
	item.size = TSCloudContentLength(_lengthText);
	[self.items addObject:item];
}

@end

@interface TSWebDAVClient () <NSURLSessionDataDelegate, NSURLSessionDownloadDelegate>
@end

@implementation TSWebDAVClient
{
	NSString * (^_passwordProvider)(void);
	NSURLSession *_session;
	NSOperationQueue *_delegateQueue;
	NSLock *_lock;

	NSURLSessionDownloadTask *_downloadTask;
	TSSegmentedDownloader *_activeDownloader;
	NSURL *_downloadDestination;
	NSError *_downloadOutcome;
	BOOL _downloadMoved;
	BOOL _downloadCancelled;
	NSTimeInterval _downloadStarted;
	void (^_downloadProgress)(int64_t bytesWritten, int64_t bytesExpected, double bytesPerSecond);
	void (^_downloadCompletion)(NSError *error);
}

+ (NSError *)errorWithCode:(TSCloudErrorCode)code message:(NSString *)message
{
	return [NSError errorWithDomain:TSCloudErrorDomain code:code userInfo:@{NSLocalizedDescriptionKey : message ?: @""}];
}

+ (NSError *)errorForHTTPStatus:(NSInteger)status
{
	if(status == 401)
	{
		return [self errorWithCode:TSCloudErrorAuthentication message:@"The server rejected the user ID or app password. In InfiniCLOUD, check Apps Connection in My Page."];
	}
	if(status == 403)
	{
		return [self errorWithCode:TSCloudErrorAuthentication message:@"The server denied access (HTTP 403). Check the app password and your account’s access to this folder or file."];
	}
	if(status == 0)
	{
		return [self errorWithCode:TSCloudErrorHTTP message:@"The server did not return an HTTP response."];
	}
	return [self errorWithCode:TSCloudErrorHTTP message:[NSString stringWithFormat:@"The server returned HTTP %ld.", (long)status]];
}

+ (NSURL *)URLWithHref:(NSString *)href relativeToURL:(NSURL *)directoryURL
{
	NSString *trimmed = TSCloudTrimmed(href);
	if(trimmed.length == 0 || !directoryURL) return nil;

	return [NSURL URLWithString:trimmed relativeToURL:directoryURL].absoluteURL;
}

+ (NSURL *)HTTPSURLFromUserString:(NSString *)text error:(NSError **)error
{
	NSString *trimmed = TSCloudTrimmed(text);
	if(trimmed.length == 0)
	{
		if(error) *error = [self errorWithCode:TSCloudErrorInvalidURL message:@"Enter the WebDAV URL."];
		return nil;
	}
	if([trimmed rangeOfCharacterFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].location != NSNotFound)
	{
		if(error) *error = [self errorWithCode:TSCloudErrorInvalidURL message:@"The WebDAV URL cannot contain spaces."];
		return nil;
	}

	NSString *lower = trimmed.lowercaseString;
	if([lower hasPrefix:@"http://"])
	{
		if(error) *error = [self errorWithCode:TSCloudErrorInvalidURL message:@"WebDAV has to use HTTPS. HTTP is not allowed."];
		return nil;
	}

	NSString *withScheme = trimmed;
	if(![lower hasPrefix:@"https://"])
	{
		if([trimmed containsString:@"://"])
		{
			if(error) *error = [self errorWithCode:TSCloudErrorInvalidURL message:@"WebDAV has to use HTTPS."];
			return nil;
		}
		withScheme = [@"https://" stringByAppendingString:trimmed];
	}

	NSURLComponents *components = [NSURLComponents componentsWithString:withScheme];
	if(!components || components.host.length == 0)
	{
		if(error) *error = [self errorWithCode:TSCloudErrorInvalidURL message:@"Enter an HTTPS WebDAV URL, such as https://example.infini-cloud.net/dav/."];
		return nil;
	}
	if(components.user || components.password)
	{
		if(error) *error = [self errorWithCode:TSCloudErrorInvalidURL message:@"Put the user ID and Apps password in the fields below, not in the URL."];
		return nil;
	}

	components.scheme = @"https";
	NSURL *url = components.URL;
	if(!url || !TSCloudPathComponents(url) || components.query || components.fragment ||
	   (components.port && (components.port.integerValue < 1 || components.port.integerValue > 65535)))
	{
		if(error) *error = [self errorWithCode:TSCloudErrorInvalidURL message:@"Enter an HTTPS WebDAV URL, such as https://example.infini-cloud.net/dav/."];
		return nil;
	}
	return url;
}

+ (NSURL *)directoryURLFromURL:(NSURL *)url
{
	if(url.scheme.length == 0 || url.host.length == 0) return nil;
	NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:YES];
	if(![components.percentEncodedPath hasSuffix:@"/"])
	{
		components.percentEncodedPath = [components.percentEncodedPath stringByAppendingString:@"/"];
	}
	return components.URL;
}

+ (BOOL)isURL:(NSURL *)url allowedForBaseURL:(NSURL *)baseURL
{
	if(!url || !baseURL) return NO;
	if(![url.scheme.lowercaseString isEqualToString:@"https"]) return NO;
	if(![baseURL.scheme.lowercaseString isEqualToString:@"https"]) return NO;
	if(url.user || url.password || url.fragment || baseURL.user || baseURL.password) return NO;
	if(url.host.length == 0 || baseURL.host.length == 0) return NO;
	if(![url.host.lowercaseString isEqualToString:baseURL.host.lowercaseString]) return NO;

	NSInteger urlPort = url.port != nil ? url.port.integerValue : 443;
	NSInteger basePort = baseURL.port != nil ? baseURL.port.integerValue : 443;
	if(urlPort != basePort || urlPort < 1 || urlPort > 65535) return NO;

	NSArray<NSString *> *basePath = TSCloudPathComponents(baseURL);
	NSArray<NSString *> *path = TSCloudPathComponents(url);
	if(!basePath || !path || path.count < basePath.count) return NO;
	return [[path subarrayWithRange:NSMakeRange(0, basePath.count)] isEqualToArray:basePath];
}

+ (BOOL)isZIPArchiveAtURL:(NSURL *)url error:(NSError **)error
{
	NSError *readError = nil;
	NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:url error:&readError];
	if(!handle)
	{
		if(error) *error = readError ?: [self errorWithCode:TSCloudErrorNotArchive message:@"The download is not an IPA or TIPA archive."];
		return NO;
	}

	NSData *header = [handle readDataUpToLength:4 error:&readError];
	[handle closeFile];
	const unsigned char *bytes = header.bytes;
	BOOL zip = header.length >= 4 && bytes[0] == 'P' && bytes[1] == 'K' && bytes[2] == 3 && bytes[3] == 4;
	if(!zip)
	{
		if(error) *error = readError ?: [self errorWithCode:TSCloudErrorNotArchive message:@"The download is not an IPA or TIPA archive."];
		return NO;
	}
	return YES;
}

+ (NSArray<TSWebDAVItem *> *)itemsFromPROPFINDXML:(NSData *)xml directoryURL:(NSURL *)directoryURL baseURL:(NSURL *)baseURL error:(NSError **)error
{
	if(xml.length == 0 || xml.length > TSCloudMaxListingBytes || ![self isURL:directoryURL allowedForBaseURL:baseURL])
	{
		if(error) *error = [self errorWithCode:TSCloudErrorWebDAV message:@"The server did not return a WebDAV folder listing."];
		return nil;
	}

	TSWebDAVListingParser *collector = [TSWebDAVListingParser new];
	collector.directoryURL = directoryURL;
	collector.baseURL = baseURL;

	NSXMLParser *parser = [[NSXMLParser alloc] initWithData:xml];
	parser.delegate = collector;
	parser.shouldProcessNamespaces = YES;
	parser.shouldResolveExternalEntities = NO;
	parser.externalEntityResolvingPolicy = NSXMLParserResolveExternalEntitiesNever;
	BOOL parsed = [parser parse];
	if(!parsed || !collector.sawMultistatus)
	{
		if(error) *error = [self errorWithCode:TSCloudErrorWebDAV message:@"The server did not return a WebDAV folder listing."];
		return nil;
	}
	if(collector.directoryError)
	{
		if(error) *error = collector.directoryError;
		return nil;
	}

	[collector.items sortUsingComparator:^NSComparisonResult(TSWebDAVItem *first, TSWebDAVItem *second) {
		if(first.directory != second.directory)
		{
			return first.directory ? NSOrderedAscending : NSOrderedDescending;
		}
		return [first.name localizedCaseInsensitiveCompare:second.name];
	}];
	return collector.items;
}

- (instancetype)initWithBaseURL:(NSURL *)baseURL username:(NSString *)username passwordProvider:(NSString * (^)(void))passwordProvider
{
	self = [super init];
	if(self)
	{
		_baseURL = baseURL;
		_username = [username copy];
		_passwordProvider = [passwordProvider copy];
		_lock = [NSLock new];

		NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
		configuration.timeoutIntervalForRequest = 60;
		configuration.timeoutIntervalForResource = 12 * 60 * 60;
		configuration.waitsForConnectivity = NO;
		configuration.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
		configuration.URLCache = nil;
		configuration.URLCredentialStorage = nil;
		configuration.HTTPCookieAcceptPolicy = NSHTTPCookieAcceptPolicyNever;
		configuration.HTTPShouldSetCookies = NO;
		configuration.HTTPMaximumConnectionsPerHost = 2;
		configuration.HTTPAdditionalHeaders = @{@"User-Agent" : @"TrollStore"};

		_delegateQueue = [NSOperationQueue new];
		_delegateQueue.name = @"TSCloudWebDAV";
		_delegateQueue.maxConcurrentOperationCount = 1;
		_delegateQueue.qualityOfService = NSQualityOfServiceUserInitiated;
		_session = [NSURLSession sessionWithConfiguration:configuration delegate:self delegateQueue:_delegateQueue];
	}
	return self;
}

- (void)invalidate
{
	[_lock lock];
	NSURLSession *session = _session;
	_session = nil;
	_downloadCancelled = _downloadTask != nil;
	TSSegmentedDownloader *downloader = _activeDownloader;
	_activeDownloader = nil;
	[_lock unlock];
	[downloader cancel];
	[session invalidateAndCancel];
}

- (void)deliverListCompletion:(void (^)(NSArray<TSWebDAVItem *> *items, NSError *error))completion items:(NSArray<TSWebDAVItem *> *)items error:(NSError *)error
{
	if(!completion) return;
	[_delegateQueue addOperationWithBlock:^{
		completion(items, error);
	}];
}

- (NSMutableURLRequest *)authorizedRequestForURL:(NSURL *)url method:(NSString *)method error:(NSError **)error
{
	NSString *verb = method.uppercaseString;
	if(![verb isEqualToString:@"GET"] && ![verb isEqualToString:@"PROPFIND"])
	{
		if(error) *error = [TSWebDAVClient errorWithCode:TSCloudErrorReadOnly message:@"Cloud access is read only."];
		return nil;
	}
	if(![TSWebDAVClient isURL:url allowedForBaseURL:_baseURL])
	{
		if(error) *error = [TSWebDAVClient errorWithCode:TSCloudErrorDisallowed message:@"TrollStore will only contact the HTTPS WebDAV server you connected."];
		return nil;
	}
	if(_username.length == 0 || [_username containsString:@":"] || TSCloudCredentialCharacterIsIllegal(_username))
	{
		if(error) *error = [TSWebDAVClient errorWithCode:TSCloudErrorAuthentication message:@"Enter a user ID without colons or control characters."];
		return nil;
	}

	NSString *password = _passwordProvider ? _passwordProvider() : nil;
	if(password.length == 0 || TSCloudCredentialCharacterIsIllegal(password))
	{
		if(error) *error = [TSWebDAVClient errorWithCode:TSCloudErrorAuthentication message:@"Enter an app password without control characters."];
		return nil;
	}

	NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
	request.HTTPMethod = verb;
	request.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
	request.HTTPShouldHandleCookies = NO;
	NSString *token = [NSString stringWithFormat:@"%@:%@", _username, password];
	NSData *tokenData = [token dataUsingEncoding:NSUTF8StringEncoding];
	NSString *basic = [tokenData base64EncodedStringWithOptions:0];
	if(basic.length == 0)
	{
		if(error) *error = [TSWebDAVClient errorWithCode:TSCloudErrorAuthentication message:@"Enter the user ID and Apps password."];
		return nil;
	}
	[request setValue:[@"Basic " stringByAppendingString:basic] forHTTPHeaderField:@"Authorization"];
	return request;
}

- (void)listDirectoryAtURL:(NSURL *)directoryURL completion:(void (^)(NSArray<TSWebDAVItem *> *items, NSError *error))completion
{
	NSError *requestError = nil;
	NSMutableURLRequest *request = [self authorizedRequestForURL:directoryURL method:@"PROPFIND" error:&requestError];
	if(!request)
	{
		[self deliverListCompletion:completion items:nil error:requestError];
		return;
	}

	[request setValue:@"1" forHTTPHeaderField:@"Depth"];
	[request setValue:@"application/xml; charset=utf-8" forHTTPHeaderField:@"Content-Type"];
	request.HTTPBody = [@"<?xml version=\"1.0\" encoding=\"utf-8\"?><D:propfind xmlns:D=\"DAV:\"><D:prop><D:displayname/><D:resourcetype/><D:getcontentlength/></D:prop></D:propfind>" dataUsingEncoding:NSUTF8StringEncoding];

	[_lock lock];
	NSURLSessionDataTask *task = [_session dataTaskWithRequest:request];
	if(!task)
	{
		[_lock unlock];
		[self deliverListCompletion:completion items:nil error:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil]];
		return;
	}
	TSCloudListState *state = [TSCloudListState new];
	state.directoryURL = directoryURL;
	state.completion = completion;
	objc_setAssociatedObject(task, &TSCloudListStateKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	[task resume];
	[_lock unlock];
}

- (void)downloadURL:(NSURL *)fileURL toDestination:(NSURL *)destination progress:(void (^)(int64_t, int64_t, double))progress completion:(void (^)(NSError *))completion
{
	[self downloadURL:fileURL toDestination:destination detailedProgress:^(TSSegmentedDownloadProgress *prog) {
		if(progress) progress(prog.bytesReceived, prog.totalBytes, prog.bytesPerSecond);
	} completion:completion];
}

- (void)downloadURL:(NSURL *)fileURL toDestination:(NSURL *)destination detailedProgress:(void (^)(TSSegmentedDownloadProgress *))progress completion:(void (^)(NSError *))completion
{
	NSError *requestError = nil;
	NSMutableURLRequest *request = [self authorizedRequestForURL:fileURL method:@"GET" error:&requestError];
	if(!request || !destination.isFileURL)
	{
		[self deliverDownloadCompletion:completion error:requestError ?: [TSWebDAVClient errorWithCode:TSCloudErrorHTTP message:@"Could not start the download."]];
		return;
	}

	[_lock lock];
	if(!_session)
	{
		[_lock unlock];
		[self deliverDownloadCompletion:completion error:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil]];
		return;
	}
	if(_downloadTask || _activeDownloader)
	{
		[_lock unlock];
		[self deliverDownloadCompletion:completion error:[TSWebDAVClient errorWithCode:TSCloudErrorHTTP message:@"A download is already in progress."]];
		return;
	}

	TSSegmentedDownloaderConfiguration *config = [TSSegmentedDownloaderConfiguration new];
	config.url = fileURL;
	config.destinationURL = destination;
	config.headers = @{@"User-Agent" : @"TrollStore"};
	config.username = _username;
	config.passwordProvider = _passwordProvider;
	config.initialStreams = 4;
	config.maxStreams = 16;

	TSSegmentedDownloader *downloader = [[TSSegmentedDownloader alloc] initWithConfiguration:config];
	downloader.destinationValidator = ^NSError *(NSURL *destURL) {
		NSError *zipError = nil;
		if(![TSWebDAVClient isZIPArchiveAtURL:destURL error:&zipError])
		{
			return zipError ?: [TSWebDAVClient errorWithCode:TSCloudErrorNotArchive message:@"The download is not an IPA or TIPA archive."];
		}
		return nil;
	};

	__weak typeof(self) weakSelf = self;
	__weak TSSegmentedDownloader *weakDownloader = downloader;
	downloader.onProgress = progress;
	downloader.onFinish = ^(NSError *error) {
		TSWebDAVClient *strongSelf = weakSelf;
		if(strongSelf)
		{
			[strongSelf->_lock lock];
			if(strongSelf->_activeDownloader == weakDownloader)
			{
				strongSelf->_activeDownloader = nil;
			}
			[strongSelf->_lock unlock];
		}
		if(completion) completion(error);
	};

	_activeDownloader = downloader;
	[_lock unlock];
	[downloader start];
}

- (void)deliverDownloadCompletion:(void (^)(NSError *error))completion error:(NSError *)error
{
	if(!completion) return;
	[_delegateQueue addOperationWithBlock:^{
		completion(error);
	}];
}

- (void)cancelDownload
{
	[_lock lock];
	NSURLSessionDownloadTask *task = _downloadTask;
	TSSegmentedDownloader *downloader = _activeDownloader;
	_downloadCancelled = (task != nil) || (downloader != nil);
	[_lock unlock];
	[task cancel];
	[downloader cancel];
}

- (void)recordError:(NSError *)error forTask:(NSURLSessionTask *)task
{
	TSCloudListState *state = objc_getAssociatedObject(task, &TSCloudListStateKey);
	if(state)
	{
		if(!state.error) state.error = error;
		return;
	}

	[_lock lock];
	if(task == _downloadTask && !_downloadOutcome) _downloadOutcome = error;
	[_lock unlock];
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completionHandler
{
	NSString *method = task.originalRequest.HTTPMethod ?: request.HTTPMethod;
	NSError *error = nil;
	NSMutableURLRequest *rebuilt = [self authorizedRequestForURL:request.URL method:method error:&error];
	if(!rebuilt)
	{
		[self recordError:error forTask:task];
		completionHandler(nil);
		return;
	}
	if([method isEqualToString:@"PROPFIND"])
	{
		[rebuilt setValue:[task.originalRequest valueForHTTPHeaderField:@"Depth"] forHTTPHeaderField:@"Depth"];
		[rebuilt setValue:[task.originalRequest valueForHTTPHeaderField:@"Content-Type"] forHTTPHeaderField:@"Content-Type"];
		rebuilt.HTTPBody = task.originalRequest.HTTPBody;
	}
	completionHandler(rebuilt);
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *))completionHandler
{
	NSString *method = challenge.protectionSpace.authenticationMethod;
	if([method isEqualToString:NSURLAuthenticationMethodServerTrust])
	{
		completionHandler(NSURLSessionAuthChallengePerformDefaultHandling, nil);
		return;
	}

	NSString *host = challenge.protectionSpace.host.lowercaseString;
	NSInteger port = challenge.protectionSpace.port;
	NSInteger expectedPort = _baseURL.port != nil ? _baseURL.port.integerValue : 443;
	BOOL supported = [method isEqualToString:NSURLAuthenticationMethodHTTPBasic] || [method isEqualToString:NSURLAuthenticationMethodHTTPDigest];
	BOOL sameServer = [host isEqualToString:_baseURL.host.lowercaseString] && port == expectedPort &&
	                  [challenge.protectionSpace.protocol.lowercaseString isEqualToString:@"https"] &&
	                  !challenge.protectionSpace.isProxy && [TSWebDAVClient isURL:task.currentRequest.URL allowedForBaseURL:_baseURL];
	if(!supported || !sameServer || !challenge.protectionSpace.receivesCredentialSecurely || challenge.previousFailureCount > 0)
	{
		[self recordError:[TSWebDAVClient errorWithCode:TSCloudErrorAuthentication message:sameServer && !supported ? @"This WebDAV server must offer Basic or Digest authentication." : @"The server could not authenticate this request. Check the user ID and app password."] forTask:task];
		completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge, nil);
		return;
	}

	NSString *password = _passwordProvider ? _passwordProvider() : nil;
	if(password.length == 0 || TSCloudCredentialCharacterIsIllegal(password))
	{
		[self recordError:[TSWebDAVClient errorForHTTPStatus:401] forTask:task];
		completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge, nil);
		return;
	}

	NSURLCredential *credential = [NSURLCredential credentialWithUser:_username password:password persistence:NSURLCredentialPersistenceNone];
	completionHandler(NSURLSessionAuthChallengeUseCredential, credential);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler
{
	TSCloudListState *state = objc_getAssociatedObject(dataTask, &TSCloudListStateKey);
	if(!state)
	{
		completionHandler(NSURLSessionResponseCancel);
		return;
	}

	if(state.error)
	{
		completionHandler(NSURLSessionResponseCancel);
		return;
	}

	NSHTTPURLResponse *http = [response isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)response : nil;
	NSInteger statusCode = http.statusCode;
	if(statusCode != 207 && statusCode != 200)
	{
		state.error = [TSWebDAVClient errorForHTTPStatus:statusCode];
		completionHandler(NSURLSessionResponseCancel);
		return;
	}
	if(![TSWebDAVClient isURL:http.URL allowedForBaseURL:_baseURL])
	{
		state.error = [TSWebDAVClient errorWithCode:TSCloudErrorDisallowed message:@"The response came from outside the connected WebDAV folder."];
		completionHandler(NSURLSessionResponseCancel);
		return;
	}
	if(response.expectedContentLength > (long long)TSCloudMaxListingBytes)
	{
		state.error = [TSWebDAVClient errorWithCode:TSCloudErrorTooLarge message:@"That folder listing is too large to read."];
		completionHandler(NSURLSessionResponseCancel);
		return;
	}
	state.directoryURL = [TSWebDAVClient directoryURLFromURL:http.URL];
	completionHandler(NSURLSessionResponseAllow);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data
{
	TSCloudListState *state = objc_getAssociatedObject(dataTask, &TSCloudListStateKey);
	if(!state || state.error) return;
	if(state.data.length + data.length > TSCloudMaxListingBytes)
	{
		state.error = [TSWebDAVClient errorWithCode:TSCloudErrorTooLarge message:@"That folder listing is too large to read."];
		[dataTask cancel];
		return;
	}
	[state.data appendData:data];
}

- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)downloadTask didWriteData:(int64_t)bytesWritten totalBytesWritten:(int64_t)totalBytesWritten totalBytesExpectedToWrite:(int64_t)totalBytesExpectedToWrite
{
	NSHTTPURLResponse *response = [downloadTask.response isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)downloadTask.response : nil;
	if(response && response.statusCode != 200)
	{
		[self recordError:[TSWebDAVClient errorForHTTPStatus:response.statusCode] forTask:downloadTask];
		[downloadTask cancel];
		return;
	}

	[_lock lock];
	BOOL current = downloadTask == _downloadTask && !_downloadCancelled && !_downloadOutcome;
	void (^progress)(int64_t, int64_t, double) = _downloadProgress;
	NSTimeInterval started = _downloadStarted;
	[_lock unlock];
	if(!current || !progress) return;

	NSTimeInterval elapsed = NSProcessInfo.processInfo.systemUptime - started;
	double speed = elapsed >= 0.05 ? (double)totalBytesWritten / elapsed : 0;
	progress(totalBytesWritten, totalBytesExpectedToWrite, speed);
}

- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)downloadTask didFinishDownloadingToURL:(NSURL *)location
{
	[_lock lock];
	if(downloadTask != _downloadTask || _downloadCancelled || _downloadOutcome)
	{
		[_lock unlock];
		return;
	}
	NSURL *destination = _downloadDestination;

	NSHTTPURLResponse *response = [downloadTask.response isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)downloadTask.response : nil;
	if(!response || response.statusCode != 200)
	{
		_downloadOutcome = [TSWebDAVClient errorForHTTPStatus:response.statusCode];
		[_lock unlock];
		return;
	}
	if(![TSWebDAVClient isURL:response.URL allowedForBaseURL:_baseURL])
	{
		_downloadOutcome = [TSWebDAVClient errorWithCode:TSCloudErrorDisallowed message:@"The response came from outside the connected WebDAV folder."];
		[_lock unlock];
		return;
	}

	NSError *zipError = nil;
	if(![TSWebDAVClient isZIPArchiveAtURL:location error:&zipError])
	{
		_downloadOutcome = zipError;
		[_lock unlock];
		return;
	}
	NSError *moveError = nil;
	_downloadMoved = [NSFileManager.defaultManager moveItemAtURL:location toURL:destination error:&moveError];
	if(!_downloadMoved) _downloadOutcome = moveError ?: [TSWebDAVClient errorWithCode:TSCloudErrorHTTP message:@"Could not save the download."];
	[_lock unlock];
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error
{
	[_lock lock];
	BOOL currentDownload = task == _downloadTask;
	[_lock unlock];
	if(currentDownload)
	{
		[self finishDownloadWithTransportError:error];
		return;
	}

	TSCloudListState *state = objc_getAssociatedObject(task, &TSCloudListStateKey);
	if(!state) return;

	NSArray<TSWebDAVItem *> *items = nil;
	NSError *outcome = state.error ?: error;
	if(!outcome)
	{
		NSError *parseError = nil;
		items = [TSWebDAVClient itemsFromPROPFINDXML:state.data directoryURL:state.directoryURL baseURL:_baseURL error:&parseError];
		outcome = parseError;
	}

	void (^completion)(NSArray<TSWebDAVItem *> *, NSError *) = state.completion;
	state.completion = nil;
	if(completion) completion(outcome ? nil : items, outcome);
}

- (void)finishDownloadWithTransportError:(NSError *)transportError
{
	[_lock lock];
	NSError *outcome = _downloadOutcome ?: transportError;
	if(_downloadCancelled)
	{
		outcome = [NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];
	}
	else if(!outcome && !_downloadMoved)
	{
		outcome = [TSWebDAVClient errorWithCode:TSCloudErrorHTTP message:@"The download did not finish."];
	}

	if(outcome && _downloadMoved) [NSFileManager.defaultManager removeItemAtURL:_downloadDestination error:nil];
	void (^completion)(NSError *) = _downloadCompletion;
	_downloadTask = nil;
	_downloadDestination = nil;
	_downloadOutcome = nil;
	_downloadMoved = NO;
	_downloadCancelled = NO;
	_downloadProgress = nil;
	_downloadCompletion = nil;
	[_lock unlock];
	if(completion) completion(outcome);
}

@end
