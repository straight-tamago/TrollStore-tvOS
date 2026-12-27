//
//  TSSegmentedDownloader.m
//
//  Adapted from SegmentedDownloader.swift in mc-download-manager
//  (https://github.com/mstcvk/mc-download-manager)
//
//  MIT License
//  Copyright (c) 2026 Mesut Çevik
//  Copyright (c) 2026 TrollStore-tvOS Contributors
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in all
//  copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//  SOFTWARE.
//

#import "TSSegmentedDownloader.h"
#import <fcntl.h>
#import <unistd.h>
#import <errno.h>

static NSString *const TSSegmentedErrorDomain = @"TSSegmentedDownloaderErrorDomain";
static const NSInteger kMaxSegmentAttempts = 12;

@implementation TSSegmentInfo

- (instancetype)initWithStart:(int64_t)start end:(int64_t)end received:(int64_t)received
{
	self = [super init];
	if(self)
	{
		_start = start;
		_end = end;
		_received = received;
	}
	return self;
}

- (int64_t)length
{
	return (_end >= _start) ? (_end - _start + 1) : 0;
}

- (BOOL)isDone
{
	return _received >= self.length;
}

@end

@implementation TSSegmentedProbeResult
@end

@implementation TSSegmentedDownloadProgress
@end

@implementation TSSegmentedDownloaderConfiguration

- (instancetype)init
{
	self = [super init];
	if(self)
	{
		_initialStreams = 4;
		_maxStreams = 16;
		_minSegmentSize = 512 * 1024;
	}
	return self;
}

@end

@interface TSSpeedSample : NSObject
@property (nonatomic, assign) NSTimeInterval timestamp;
@property (nonatomic, assign) int64_t bytes;
@end

@implementation TSSpeedSample
@end

@interface TSSegmentedDownloader () <NSURLSessionDataDelegate>
@end

@implementation TSSegmentedDownloader
{
	TSSegmentedDownloaderConfiguration *_config;
	NSOperationQueue *_delegateQueue;
	NSURLSession *_session;

	TSSegmentedDownloadState _state;
	BOOL _segmented;
	NSURL *_requestURL;
	int64_t _expectedTotal;
	NSString *_expectedETag;

	NSMutableArray<TSSegmentInfo *> *_segments;
	NSMutableDictionary<NSNumber *, NSNumber *> *_taskToSegmentIndex;
	NSMutableDictionary<NSNumber *, NSURLSessionDataTask *> *_segmentTasks;
	NSMutableDictionary<NSNumber *, NSNumber *> *_segmentRetries;
	NSMutableArray<NSNumber *> *_pendingSegmentIndices;

	NSArray<NSNumber *> *_streamLadder; // @[@1, @2, @4, @8, @16]
	NSInteger _ladderIndex;
	NSInteger _activeLimit;
	NSTimeInterval _throttledUntil;
	NSTimeInterval _scaleUpCooldownUntil;
	NSTimeInterval _lastAdaptationTime;
	BOOL _pendingScaleEval;
	NSInteger _prevLadderIndex;
	double _prevBaselineBps;

	NSURLSessionDataTask *_probeTask;
	NSURLSessionDataTask *_singleTask;
	int64_t _singleReceived;
	int64_t _singleTotal;

	int _fileDescriptor;
	BOOL _stopped;
	BOOL _finished;
	BOOL _fallbackDone;
	BOOL _probeFromSingle;
	NSString *_statusDetail;

	NSTimeInterval _lastReportTime;
	NSMutableArray<TSSpeedSample *> *_speedSamples;
	double _smoothedBps;
}

+ (BOOL)isThrottleHTTPStatus:(NSInteger)status
{
	return status == 408 || status == 425 || status == 429 ||
	       status == 500 || status == 502 || status == 503 || status == 504;
}

+ (BOOL)isCancelledError:(NSError *)error
{
	return [error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorCancelled;
}

+ (NSSet<NSString *> *)credentialHeaders
{
	static NSSet<NSString *> *headers = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		headers = [NSSet setWithObjects:@"cookie", @"authorization", @"proxy-authorization", nil];
	});
	return headers;
}

+ (NSInteger)normalizedPortForURL:(NSURL *)url
{
	if(url.port) return url.port.integerValue;
	NSString *scheme = url.scheme.lowercaseString;
	if([scheme isEqualToString:@"https"]) return 443;
	if([scheme isEqualToString:@"http"]) return 80;
	return -1;
}

+ (BOOL)isSameOriginURL:(NSURL *)a asURL:(NSURL *)b
{
	if(!a || !b) return NO;
	if(a.host.length == 0 || b.host.length == 0) return NO;
	if(![a.scheme.lowercaseString isEqualToString:b.scheme.lowercaseString]) return NO;
	if(![a.host.lowercaseString isEqualToString:b.host.lowercaseString]) return NO;
	return [self normalizedPortForURL:a] == [self normalizedPortForURL:b];
}

+ (BOOL)parseStrictInt64:(NSString *)text value:(int64_t *)outValue
{
	NSString *trimmed = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
	if(trimmed.length == 0) return NO;
	const char *str = trimmed.UTF8String;
	if(!str || *str == '\0') return NO;
	for(const char *p = str; *p; p++)
	{
		if(*p < '0' || *p > '9') return NO;
	}
	errno = 0;
	char *endPtr = NULL;
	long long parsed = strtoll(str, &endPtr, 10);
	if(errno == ERANGE || endPtr == str || *endPtr != '\0' || parsed < 0) return NO;
	if(outValue) *outValue = (int64_t)parsed;
	return YES;
}

+ (BOOL)parseContentRange:(NSString *)header
                rangeStart:(int64_t *)outStart
                  rangeEnd:(int64_t *)outEnd
                totalBytes:(int64_t *)outTotal
{
	if(header.length == 0) return NO;
	NSString *trimmed = [header stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
	if(![trimmed.lowercaseString hasPrefix:@"bytes "]) return NO;
	NSString *spec = [[trimmed substringFromIndex:6] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
	NSRange slashRange = [spec rangeOfString:@"/" options:NSBackwardsSearch];
	if(slashRange.location == NSNotFound) return NO;

	NSString *rangePart = [[spec substringToIndex:slashRange.location] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
	NSString *totalPart = [[spec substringFromIndex:slashRange.location + 1] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];

	NSRange dashRange = [rangePart rangeOfString:@"-"];
	if(dashRange.location == NSNotFound) return NO;

	NSString *startPart = [rangePart substringToIndex:dashRange.location];
	NSString *endPart = [rangePart substringFromIndex:dashRange.location + 1];

	int64_t startVal = 0;
	int64_t endVal = 0;
	if(![self parseStrictInt64:startPart value:&startVal] || ![self parseStrictInt64:endPart value:&endVal]) return NO;
	if(endVal < startVal) return NO;

	int64_t totalVal = -1;
	if(![totalPart isEqualToString:@"*"])
	{
		if(![self parseStrictInt64:totalPart value:&totalVal] || totalVal <= 0 || endVal >= totalVal) return NO;
	}

	if(outStart) *outStart = startVal;
	if(outEnd) *outEnd = endVal;
	if(outTotal) *outTotal = totalVal;
	return YES;
}

+ (NSArray<TSSegmentInfo *> *)makeSegmentsForTotal:(int64_t)total minSegmentSize:(int64_t)minSegmentSize
{
	if(total <= 0) return @[];
	int64_t safeMin = MAX(minSegmentSize, 512 * 1024);
	// Partition into enough work units so adaptive scaling (1/2/4/8/16) has headroom
	// while keeping segment sizes large enough (>= 512 KiB, or larger for multi-GB files).
	int64_t desiredSegments = (total >= 256LL * 1024 * 1024) ? 64 : 32;
	int64_t maxPossible = MAX(1, total / safeMin);
	NSInteger count = (NSInteger)MIN(desiredSegments, maxPossible);
	if(count < 1) count = 1;

	NSMutableArray<TSSegmentInfo *> *result = [NSMutableArray arrayWithCapacity:(NSUInteger)count];
	int64_t size = total / (int64_t)count;
	for(NSInteger i = 0; i < count; i++)
	{
		int64_t start = (int64_t)i * size;
		int64_t end = (i == count - 1) ? (total - 1) : (start + size - 1);
		[result addObject:[[TSSegmentInfo alloc] initWithStart:start end:end received:0]];
	}
	return result;
}

+ (NSString *)fileNameFromContentDisposition:(NSString *)header
{
	if(header.length == 0) return nil;

	NSRegularExpression *rfc5987 = [NSRegularExpression regularExpressionWithPattern:@"filename\\*\\s*=\\s*[^']*'[^']*'[^;]+" options:NSRegularExpressionCaseInsensitive error:nil];
	NSTextCheckingResult *m1 = [rfc5987 firstMatchInString:header options:0 range:NSMakeRange(0, header.length)];
	if(m1)
	{
		NSString *sub = [header substringWithRange:m1.range];
		NSRange sep = [sub rangeOfString:@"''"];
		if(sep.location != NSNotFound)
		{
			NSString *encoded = [[sub substringFromIndex:NSMaxRange(sep)] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
			NSString *decoded = encoded.stringByRemovingPercentEncoding;
			decoded = [decoded stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"\""]];
			if(decoded.length > 0) return decoded;
		}
	}

	NSRegularExpression *quoted = [NSRegularExpression regularExpressionWithPattern:@"filename\\s*=\\s*\"([^\"]*)\"" options:NSRegularExpressionCaseInsensitive error:nil];
	NSTextCheckingResult *m2 = [quoted firstMatchInString:header options:0 range:NSMakeRange(0, header.length)];
	if(m2 && m2.numberOfRanges > 1)
	{
		NSString *name = [header substringWithRange:[m2 rangeAtIndex:1]];
		if(name.length > 0) return name;
	}

	NSRegularExpression *unquoted = [NSRegularExpression regularExpressionWithPattern:@"filename\\s*=\\s*([^;]+)" options:NSRegularExpressionCaseInsensitive error:nil];
	NSTextCheckingResult *m3 = [unquoted firstMatchInString:header options:0 range:NSMakeRange(0, header.length)];
	if(m3 && m3.numberOfRanges > 1)
	{
		NSString *name = [[header substringWithRange:[m3 rangeAtIndex:1]] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
		if(name.length > 0) return name;
	}
	return nil;
}

- (instancetype)initWithConfiguration:(TSSegmentedDownloaderConfiguration *)configuration
{
	self = [super init];
	if(self)
	{
		_config = configuration;
		_requestURL = configuration.url;
		_expectedTotal = -1;
		_singleTotal = -1;
		_fileDescriptor = -1;
		_state = TSSegmentedDownloadStateIdle;

		_streamLadder = @[@1, @2, @4, @8, @16];
		NSInteger initial = configuration.initialStreams > 0 ? configuration.initialStreams : 4;
		_ladderIndex = 2; // 4 streams
		for(NSUInteger idx = 0; idx < _streamLadder.count; idx++)
		{
			if(_streamLadder[idx].integerValue == initial)
			{
				_ladderIndex = (NSInteger)idx;
				break;
			}
		}
		_activeLimit = _streamLadder[(NSUInteger)_ladderIndex].integerValue;

		_segments = [NSMutableArray array];
		_taskToSegmentIndex = [NSMutableDictionary dictionary];
		_segmentTasks = [NSMutableDictionary dictionary];
		_segmentRetries = [NSMutableDictionary dictionary];
		_pendingSegmentIndices = [NSMutableArray array];
		_speedSamples = [NSMutableArray array];

		_delegateQueue = [NSOperationQueue new];
		_delegateQueue.maxConcurrentOperationCount = 1;
		_delegateQueue.name = @"ts.cloud.segmented-downloader";
		_delegateQueue.qualityOfService = NSQualityOfServiceUserInitiated;

		NSURLSessionConfiguration *sessionConfig = [NSURLSessionConfiguration ephemeralSessionConfiguration];
		sessionConfig.HTTPMaximumConnectionsPerHost = 24;
		sessionConfig.timeoutIntervalForRequest = 30;
		sessionConfig.timeoutIntervalForResource = 12 * 60 * 60;
		sessionConfig.HTTPShouldSetCookies = NO;
		sessionConfig.HTTPCookieAcceptPolicy = NSHTTPCookieAcceptPolicyNever;
		sessionConfig.URLCache = nil;
		sessionConfig.URLCredentialStorage = nil;
		sessionConfig.waitsForConnectivity = NO;
		sessionConfig.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;

		_session = [NSURLSession sessionWithConfiguration:sessionConfig delegate:self delegateQueue:_delegateQueue];
	}
	return self;
}

- (void)dealloc
{
	[self closeFile];
}

#pragma mark - Control

- (void)start
{
	__weak typeof(self) weakSelf = self;
	[_delegateQueue addOperationWithBlock:^{
		TSSegmentedDownloader *strongSelf = weakSelf;
		if(!strongSelf || strongSelf->_stopped || strongSelf->_finished) return;
		if(strongSelf->_config.disableSegmented)
		{
			strongSelf->_expectedTotal = -1;
			strongSelf->_singleTotal = -1;
			if(![strongSelf openFileAndPreallocate:0]) return;
			strongSelf->_segmented = NO;
			strongSelf->_state = TSSegmentedDownloadStateDownloading;
			strongSelf->_statusDetail = @"Downloading";
			[strongSelf launchSingleStream];
			[strongSelf reportProgressForced:YES];
		}
		else
		{
			[strongSelf startProbe];
		}
	}];
}

- (void)cancel
{
	__weak typeof(self) weakSelf = self;
	[_delegateQueue addOperationWithBlock:^{
		TSSegmentedDownloader *strongSelf = weakSelf;
		if(!strongSelf || strongSelf->_finished || strongSelf->_stopped) return;
		strongSelf->_stopped = YES;
		strongSelf->_state = TSSegmentedDownloadStateCancelled;
		strongSelf->_statusDetail = @"Cancelled";
		[strongSelf->_session invalidateAndCancel];
		[strongSelf closeFile];
		[strongSelf removePartialFile];
		[strongSelf reportProgressForced:YES];
		void (^finish)(NSError *) = strongSelf.onFinish;
		strongSelf.onFinish = nil;
		strongSelf.onProgress = nil;
		strongSelf.onProbe = nil;
		if(finish)
		{
			finish([NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:@{NSLocalizedDescriptionKey : @"Download cancelled."}]);
		}
	}];
}

#pragma mark - File Helpers

- (BOOL)openFileAndPreallocate:(int64_t)preallocateBytes
{
	[self closeFile];
	NSURL *dest = _config.destinationURL;
	if(!dest.isFileURL)
	{
		[self failWithError:[NSError errorWithDomain:TSSegmentedErrorDomain code:1 userInfo:@{NSLocalizedDescriptionKey : @"Invalid download destination."}]];
		return NO;
	}

	NSError *dirError = nil;
	NSURL *parent = dest.URLByDeletingLastPathComponent;
	if(parent && ![NSFileManager.defaultManager createDirectoryAtURL:parent withIntermediateDirectories:YES attributes:nil error:&dirError])
	{
		[self failWithError:dirError];
		return NO;
	}

	const char *path = dest.fileSystemRepresentation;
	int fd = open(path, O_CREAT | O_RDWR | O_TRUNC, 0644);
	if(fd < 0)
	{
		int err = errno;
		[self failWithError:[NSError errorWithDomain:NSPOSIXErrorDomain code:err userInfo:@{NSLocalizedDescriptionKey : [NSString stringWithFormat:@"Could not open destination file: %s", strerror(err)]}]];
		return NO;
	}

	if(preallocateBytes > 0)
	{
		if(ftruncate(fd, (off_t)preallocateBytes) != 0)
		{
			int err = errno;
			close(fd);
			[self removePartialFile];
			[self failWithError:[NSError errorWithDomain:NSPOSIXErrorDomain code:err userInfo:@{NSLocalizedDescriptionKey : [NSString stringWithFormat:@"Not enough disk space (%s).", strerror(err)]}]];
			return NO;
		}
	}

	_fileDescriptor = fd;
	return YES;
}

- (BOOL)writeData:(NSData *)data atOffset:(int64_t)offset
{
	if(_fileDescriptor < 0 || data.length == 0) return _fileDescriptor >= 0;
	const uint8_t *bytes = (const uint8_t *)data.bytes;
	size_t remaining = data.length;
	off_t currentOffset = (off_t)offset;

	while(remaining > 0)
	{
		ssize_t written = pwrite(_fileDescriptor, bytes, remaining, currentOffset);
		if(written < 0)
		{
			if(errno == EINTR) continue;
			int err = errno;
			[self failWithError:[NSError errorWithDomain:NSPOSIXErrorDomain code:err userInfo:@{NSLocalizedDescriptionKey : [NSString stringWithFormat:@"Disk write error: %s", strerror(err)]}]];
			return NO;
		}
		bytes += written;
		remaining -= (size_t)written;
		currentOffset += written;
	}
	return YES;
}

- (void)closeFile
{
	if(_fileDescriptor >= 0)
	{
		fsync(_fileDescriptor);
		close(_fileDescriptor);
		_fileDescriptor = -1;
	}
}

- (void)removePartialFile
{
	if(_config.destinationURL.isFileURL)
	{
		[NSFileManager.defaultManager removeItemAtURL:_config.destinationURL error:nil];
	}
}

#pragma mark - Request Building

- (NSMutableURLRequest *)makeRequestForURL:(NSURL *)url rangeHeader:(nullable NSString *)range
{
	NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
	req.HTTPMethod = @"GET";
	req.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
	req.HTTPShouldHandleCookies = NO;

	BOOL sameOrigin = [TSSegmentedDownloader isSameOriginURL:url asURL:_config.url];
	NSSet<NSString *> *credHeaders = [TSSegmentedDownloader credentialHeaders];
	[_config.headers enumerateKeysAndObjectsUsingBlock:^(NSString *key, NSString *val, BOOL *stop) {
		if(sameOrigin || ![credHeaders containsObject:key.lowercaseString])
		{
			[req setValue:val forHTTPHeaderField:key];
		}
	}];

	if(sameOrigin && _config.username.length > 0 && _config.passwordProvider)
	{
		NSString *password = _config.passwordProvider();
		if(password.length > 0)
		{
			NSString *pair = [NSString stringWithFormat:@"%@:%@", _config.username, password];
			NSString *encoded = [[pair dataUsingEncoding:NSUTF8StringEncoding] base64EncodedStringWithOptions:0];
			if(encoded.length > 0)
			{
				[req setValue:[@"Basic " stringByAppendingString:encoded] forHTTPHeaderField:@"Authorization"];
			}
		}
	}

	[req setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
	if(range.length > 0) [req setValue:range forHTTPHeaderField:@"Range"];
	return req;
}

#pragma mark - Probe & Mode Selection

- (void)startProbe
{
	_state = TSSegmentedDownloadStateProbing;
	_statusDetail = @"Checking range support";
	[self reportProgressForced:YES];

	NSMutableURLRequest *req = [self makeRequestForURL:_requestURL rangeHeader:@"bytes=0-0"];
	_probeTask = [_session dataTaskWithRequest:req];
	[_probeTask resume];
}

- (void)handleProbeResponse:(NSHTTPURLResponse *)http
{
	NSInteger status = http.statusCode;
	if(status < 200 || status >= 300)
	{
		if(!_fallbackDone && status != 401 && status != 404 && ![TSSegmentedDownloader isThrottleHTTPStatus:status])
		{
			_fallbackDone = YES;
			_probeFromSingle = YES;
			if(![self openFileAndPreallocate:0]) return;
			_segmented = NO;
			_state = TSSegmentedDownloadStateDownloading;
			_statusDetail = @"Downloading";
			[self launchSingleStream];
			[self reportProgressForced:YES];
		}
		else
		{
			[self failWithHTTPStatus:status];
		}
		return;
	}

	int64_t total = -1;
	BOOL supportsRanges = NO;
	if(status == 206)
	{
		int64_t rStart = -1, rEnd = -1, rTotal = -1;
		NSString *cr = [http valueForHTTPHeaderField:@"Content-Range"];
		if([TSSegmentedDownloader parseContentRange:cr rangeStart:&rStart rangeEnd:&rEnd totalBytes:&rTotal] &&
		   rStart == 0 && rTotal > 0)
		{
			total = rTotal;
			supportsRanges = YES;
		}
	}
	else
	{
		NSString *cl = [http valueForHTTPHeaderField:@"Content-Length"];
		int64_t parsedCL = -1;
		if([TSSegmentedDownloader parseStrictInt64:cl value:&parsedCL] && parsedCL > 0)
		{
			total = parsedCL;
		}
		else if(http.expectedContentLength > 0)
		{
			total = http.expectedContentLength;
		}
		// Server returned HTTP 200 to Range: bytes=0-0, so it ignored Range.
		supportsRanges = NO;
	}

	if(http.URL) _requestURL = http.URL;
	_expectedETag = [http valueForHTTPHeaderField:@"ETag"];
	_expectedTotal = total;

	NSString *suggestedName = [TSSegmentedDownloader fileNameFromContentDisposition:[http valueForHTTPHeaderField:@"Content-Disposition"]];
	NSString *ctype = [[[http valueForHTTPHeaderField:@"Content-Type"] componentsSeparatedByString:@";"].firstObject stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];

	if(self.onProbe)
	{
		TSSegmentedProbeResult *probe = [TSSegmentedProbeResult new];
		probe.totalBytes = total;
		probe.supportsRanges = supportsRanges;
		probe.etag = _expectedETag;
		probe.suggestedFileName = suggestedName;
		probe.contentType = ctype;
		probe.finalURL = http.URL;
		self.onProbe(probe);
	}

	int64_t multiThreshold = MAX(_config.minSegmentSize * 4, 2LL * 1024 * 1024);
	if(supportsRanges && total >= multiThreshold)
	{
		NSArray<TSSegmentInfo *> *segs = [TSSegmentedDownloader makeSegmentsForTotal:total minSegmentSize:_config.minSegmentSize];
		if(segs.count > 1)
		{
			[_segments setArray:segs];
			if(![self openFileAndPreallocate:total]) return;
			_segmented = YES;
			_state = TSSegmentedDownloadStateDownloading;
			_statusDetail = @"Downloading";
			[self launchPendingSegments];
			[self reportProgressForced:YES];
			return;
		}
	}

	_singleTotal = total;
	if(![self openFileAndPreallocate:0]) return;
	_segmented = NO;
	_state = TSSegmentedDownloadStateDownloading;
	_statusDetail = @"Downloading";
	[self launchSingleStream];
	[self reportProgressForced:YES];
}

#pragma mark - Segment Scheduling & Adaptive Concurrency

- (NSInteger)maxAllowedLadderIndex
{
	NSInteger maxStreams = _config.maxStreams > 0 ? _config.maxStreams : 16;
	NSInteger maxIdx = 0;
	for(NSUInteger i = 0; i < _streamLadder.count; i++)
	{
		if(_streamLadder[i].integerValue <= maxStreams) maxIdx = (NSInteger)i;
	}
	return maxIdx;
}

- (void)launchPendingSegments
{
	[_pendingSegmentIndices removeAllObjects];
	for(NSUInteger i = 0; i < _segments.count; i++)
	{
		if(!_segments[i].isDone) [_pendingSegmentIndices addObject:@(i)];
	}
	NSInteger maxIdx = [self maxAllowedLadderIndex];
	if(_ladderIndex > maxIdx) _ladderIndex = maxIdx;
	_activeLimit = MIN(_streamLadder[(NSUInteger)_ladderIndex].integerValue, (NSInteger)_segments.count);
	if(_activeLimit < 1) _activeLimit = 1;

	_lastAdaptationTime = NSProcessInfo.processInfo.systemUptime;
	_scaleUpCooldownUntil = _lastAdaptationTime + 1.5;
	_pendingScaleEval = NO;

	if(_pendingSegmentIndices.count == 0)
	{
		[self finishSuccess];
	}
	else
	{
		[self fillSlots];
	}
}

- (void)fillSlots
{
	if(_stopped || _finished || !_segmented) return;

	NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
	if(_throttledUntil > now)
	{
		NSTimeInterval wait = _throttledUntil - now + 0.05;
		__weak typeof(self) weakSelf = self;
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
			TSSegmentedDownloader *strongSelf = weakSelf;
			if(!strongSelf) return;
			[strongSelf->_delegateQueue addOperationWithBlock:^{
				[strongSelf fillSlots];
			}];
		});
		return;
	}

	if(_state == TSSegmentedDownloadStateRetrying && _segmentTasks.count == 0 && _pendingSegmentIndices.count > 0)
	{
		_state = TSSegmentedDownloadStateDownloading;
		_statusDetail = @"Downloading";
	}

	while((NSInteger)_segmentTasks.count < _activeLimit && _pendingSegmentIndices.count > 0)
	{
		NSNumber *idxNum = _pendingSegmentIndices.firstObject;
		[_pendingSegmentIndices removeObjectAtIndex:0];
		NSUInteger idx = idxNum.unsignedIntegerValue;
		if(idx >= _segments.count || _segments[idx].isDone) continue;
		[self launchSegmentAtIndex:idx];
	}

	if(_segmentTasks.count == 0 && _pendingSegmentIndices.count == 0)
	{
		[self checkAllDone];
	}
}

- (void)launchSegmentAtIndex:(NSUInteger)index
{
	TSSegmentInfo *seg = _segments[index];
	int64_t startOffset = seg.start + seg.received;
	if(startOffset > seg.end) return;

	NSString *rangeHeader = [NSString stringWithFormat:@"bytes=%lld-%lld", startOffset, seg.end];
	NSMutableURLRequest *req = [self makeRequestForURL:_requestURL rangeHeader:rangeHeader];
	NSURLSessionDataTask *task = [_session dataTaskWithRequest:req];
	NSNumber *taskKey = @(task.taskIdentifier);
	_segmentTasks[taskKey] = task;
	_taskToSegmentIndex[taskKey] = @(index);
	[task resume];
}

- (void)launchSingleStream
{
	_singleReceived = 0;
	NSMutableURLRequest *req = [self makeRequestForURL:_requestURL rangeHeader:nil];
	_singleTask = [_session dataTaskWithRequest:req];
	[_singleTask resume];
}

- (void)fallbackToSingleStream
{
	if(_fallbackDone || _stopped || _finished) return;
	_fallbackDone = YES;

	NSArray<NSURLSessionDataTask *> *tasks = _segmentTasks.allValues;
	[_segmentTasks removeAllObjects];
	[_taskToSegmentIndex removeAllObjects];
	[_pendingSegmentIndices removeAllObjects];
	[_segmentRetries removeAllObjects];
	for(NSURLSessionDataTask *t in tasks) [t cancel];
	[_segments removeAllObjects];

	_expectedTotal = -1;
	_singleTotal = -1;
	_activeLimit = 1;
	_segmented = NO;
	[_speedSamples removeAllObjects];
	_smoothedBps = 0;

	if(![self openFileAndPreallocate:0]) return;
	_state = TSSegmentedDownloadStateDownloading;
	_statusDetail = @"Single stream fallback";
	[self launchSingleStream];
	[self reportProgressForced:YES];
}

- (void)handleThrottleForSegmentIndex:(NSUInteger)index status:(NSInteger)status
{
	if(_ladderIndex > 0) _ladderIndex -= 1;
	_activeLimit = _streamLadder[(NSUInteger)_ladderIndex].integerValue;
	_pendingScaleEval = NO;
	NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
	_scaleUpCooldownUntil = now + 10.0;

	NSNumber *key = @(index);
	NSInteger attempt = _segmentRetries[key].integerValue + 1;
	_segmentRetries[key] = @(attempt);
	if(attempt > kMaxSegmentAttempts)
	{
		[self failWithHTTPStatus:status];
		return;
	}

	NSTimeInterval delay = MIN(15.0, 1.5 * (double)attempt);
	_throttledUntil = MAX(_throttledUntil, now + delay);
	_state = TSSegmentedDownloadStateRetrying;
	_statusDetail = [NSString stringWithFormat:@"Throttled (HTTP %ld), retrying", (long)status];

	if(![_pendingSegmentIndices containsObject:key])
	{
		[_pendingSegmentIndices insertObject:key atIndex:0];
	}
	[self reportProgressForced:YES];
	[self fillSlots];
}

- (void)retrySegmentAtIndex:(NSUInteger)index afterError:(nullable NSError *)error
{
	NSNumber *key = @(index);
	NSInteger attempt = _segmentRetries[key].integerValue + 1;
	_segmentRetries[key] = @(attempt);
	if(attempt > kMaxSegmentAttempts)
	{
		NSError *err = error ?: [NSError errorWithDomain:TSSegmentedErrorDomain code:2 userInfo:@{NSLocalizedDescriptionKey : [NSString stringWithFormat:@"Segment %lu failed after %ld retries.", (unsigned long)(index + 1), (long)kMaxSegmentAttempts]}];
		[self failWithError:err];
		return;
	}

	if(_ladderIndex > 0 && attempt >= 2)
	{
		_ladderIndex -= 1;
		_activeLimit = _streamLadder[(NSUInteger)_ladderIndex].integerValue;
	}
	_pendingScaleEval = NO;
	NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
	_scaleUpCooldownUntil = now + 8.0;

	NSTimeInterval delay = MIN(10.0, (double)attempt);
	_throttledUntil = MAX(_throttledUntil, now + delay);
	_state = TSSegmentedDownloadStateRetrying;
	_statusDetail = [NSString stringWithFormat:@"Retrying segment (%ld/%ld)", (long)attempt, (long)kMaxSegmentAttempts];

	if(![_pendingSegmentIndices containsObject:key])
	{
		[_pendingSegmentIndices addObject:key];
	}
	[self reportProgressForced:YES];
	[self fillSlots];
}

- (void)evaluateAdaptiveConcurrency:(double)currentBps
{
	if(!_segmented || _stopped || _finished) return;
	NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
	if(_throttledUntil > now) return;
	if(now - _lastAdaptationTime < 1.8) return;
	_lastAdaptationTime = now;

	NSInteger maxIdx = [self maxAllowedLadderIndex];
	if(_pendingScaleEval)
	{
		_pendingScaleEval = NO;
		if(_prevBaselineBps > 0 && currentBps < _prevBaselineBps * 0.92)
		{
			// Stepping up hurt throughput; revert and cool down.
			_ladderIndex = _prevLadderIndex;
			_activeLimit = _streamLadder[(NSUInteger)_ladderIndex].integerValue;
			_scaleUpCooldownUntil = now + 8.0;
			return;
		}
		if(_prevBaselineBps > 0 && currentBps < _prevBaselineBps * 1.05)
		{
			// Marginal gain: hold at current concurrency without climbing further right away.
			_scaleUpCooldownUntil = now + 6.0;
			return;
		}
	}

	if(now < _scaleUpCooldownUntil) return;
	if(_ladderIndex >= maxIdx) return;

	NSInteger nextStreams = _streamLadder[(NSUInteger)(_ladderIndex + 1)].integerValue;
	NSInteger remainingUnits = (NSInteger)_pendingSegmentIndices.count + (NSInteger)_segmentTasks.count;
	if(remainingUnits < nextStreams) return;

	if(currentBps > 0)
	{
		_prevLadderIndex = _ladderIndex;
		_prevBaselineBps = currentBps;
		_ladderIndex += 1;
		_activeLimit = _streamLadder[(NSUInteger)_ladderIndex].integerValue;
		_pendingScaleEval = YES;
		[self fillSlots];
	}
}

#pragma mark - Completion & Progress Accounting

- (int64_t)currentUniqueReceivedBytes
{
	if(!_segmented) return _singleReceived;
	int64_t total = 0;
	for(TSSegmentInfo *seg in _segments)
	{
		total += seg.received;
	}
	return total;
}

- (int64_t)currentTotalBytes
{
	return _segmented ? _expectedTotal : _singleTotal;
}

- (double)updateThroughputWithBytes:(int64_t)bytes now:(NSTimeInterval)now
{
	TSSpeedSample *sample = [TSSpeedSample new];
	sample.timestamp = now;
	sample.bytes = bytes;
	[_speedSamples addObject:sample];

	NSTimeInterval cutoff = now - 2.5;
	while(_speedSamples.count > 2 && _speedSamples.firstObject.timestamp < cutoff)
	{
		[_speedSamples removeObjectAtIndex:0];
	}

	if(_speedSamples.count >= 2)
	{
		TSSpeedSample *first = _speedSamples.firstObject;
		NSTimeInterval dt = now - first.timestamp;
		int64_t db = bytes - first.bytes;
		if(dt >= 0.25 && db >= 0)
		{
			double instant = (double)db / dt;
			_smoothedBps = (_smoothedBps <= 0) ? instant : (_smoothedBps * 0.6 + instant * 0.4);
		}
	}
	return _smoothedBps;
}

- (void)reportProgressForced:(BOOL)forced
{
	NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
	if(!forced && (now - _lastReportTime) < 0.20) return;
	_lastReportTime = now;

	int64_t received = [self currentUniqueReceivedBytes];
	int64_t total = [self currentTotalBytes];
	double bps = (_state == TSSegmentedDownloadStateDownloading) ? [self updateThroughputWithBytes:received now:now] : _smoothedBps;

	if(_segmented && _state == TSSegmentedDownloadStateDownloading && _speedSamples.count >= 2)
	{
		[self evaluateAdaptiveConcurrency:bps];
	}

	NSInteger streams = 1;
	if(_segmented)
	{
		streams = MAX((NSInteger)_segmentTasks.count, 1);
		if(_state == TSSegmentedDownloadStateDownloading && _activeLimit > streams && _pendingSegmentIndices.count > 0)
		{
			streams = _activeLimit;
		}
	}

	if(self.onProgress)
	{
		TSSegmentedDownloadProgress *prog = [TSSegmentedDownloadProgress new];
		prog.state = _state;
		prog.bytesReceived = received;
		prog.totalBytes = total;
		prog.bytesPerSecond = MAX(0.0, bps);
		prog.activeStreams = (_state == TSSegmentedDownloadStateProbing) ? 1 : streams;
		prog.segmented = _segmented;
		prog.statusDetail = _statusDetail;
		self.onProgress(prog);
	}
}

- (void)checkAllDone
{
	if(_segments.count == 0) return;
	for(TSSegmentInfo *seg in _segments)
	{
		if(!seg.isDone) return;
	}
	if(_expectedTotal > 0 && [self currentUniqueReceivedBytes] != _expectedTotal)
	{
		[self failWithError:[NSError errorWithDomain:TSSegmentedErrorDomain code:3 userInfo:@{NSLocalizedDescriptionKey : @"Downloaded size mismatch after segment completion."}]];
		return;
	}
	[self finishSuccess];
}

- (void)finishSuccess
{
	if(_finished || _stopped) return;

	[self closeFile];

	if(self.destinationValidator)
	{
		_state = TSSegmentedDownloadStateVerifying;
		_statusDetail = @"Verifying archive";
		[self reportProgressForced:YES];

		NSError *validationError = self.destinationValidator(_config.destinationURL);
		if(validationError)
		{
			[self removePartialFile];
			[self failWithError:validationError];
			return;
		}
	}

	_finished = YES;
	_state = TSSegmentedDownloadStateCompleted;
	_statusDetail = @"Completed";
	[_session finishTasksAndInvalidate];
	[self reportProgressForced:YES];

	void (^finish)(NSError *) = self.onFinish;
	self.onFinish = nil;
	self.onProgress = nil;
	self.onProbe = nil;
	if(finish) finish(nil);
}

- (void)failWithHTTPStatus:(NSInteger)status
{
	NSString *msg = nil;
	if(status == 401)
	{
		msg = @"The server rejected the user ID or app password. In InfiniCLOUD, check Apps Connection in My Page.";
	}
	else if(status == 403)
	{
		msg = @"The server denied access (HTTP 403). Check the app password and your account's access to this file.";
	}
	else
	{
		msg = [NSString stringWithFormat:@"The server returned HTTP %ld.", (long)status];
	}
	[self failWithError:[NSError errorWithDomain:TSSegmentedErrorDomain code:status userInfo:@{NSLocalizedDescriptionKey : msg}]];
}

- (void)failWithError:(NSError *)error
{
	if(_finished || _stopped) return;
	_finished = YES;
	_state = TSSegmentedDownloadStateFailed;
	_statusDetail = error.localizedDescription ?: @"Download failed";
	[self closeFile];
	[self removePartialFile];
	[_session invalidateAndCancel];
	[self reportProgressForced:YES];

	void (^finish)(NSError *) = self.onFinish;
	self.onFinish = nil;
	self.onProgress = nil;
	self.onProbe = nil;
	if(finish) finish(error);
}

#pragma mark - NSURLSessionDataDelegate

- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
willPerformHTTPRedirection:(NSHTTPURLResponse *)response
        newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest * _Nullable))completionHandler
{
	if(![request.URL.scheme.lowercaseString isEqualToString:@"https"])
	{
		[self failWithError:[NSError errorWithDomain:TSSegmentedErrorDomain code:4 userInfo:@{NSLocalizedDescriptionKey : @"Refused redirect to an insecure non-HTTPS URL."}]];
		completionHandler(nil);
		return;
	}

	NSMutableURLRequest *mutableReq = [request mutableCopy];
	if(![TSSegmentedDownloader isSameOriginURL:mutableReq.URL asURL:_config.url])
	{
		for(NSString *hdr in [TSSegmentedDownloader credentialHeaders])
		{
			[mutableReq setValue:nil forHTTPHeaderField:hdr];
		}
	}
	completionHandler(mutableReq);
}

- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge
 completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential * _Nullable))completionHandler
{
	NSString *method = challenge.protectionSpace.authenticationMethod;
	if([method isEqualToString:NSURLAuthenticationMethodServerTrust])
	{
		completionHandler(NSURLSessionAuthChallengePerformDefaultHandling, nil);
		return;
	}

	BOOL supported = [method isEqualToString:NSURLAuthenticationMethodHTTPBasic] ||
	                 [method isEqualToString:NSURLAuthenticationMethodHTTPDigest];
	NSURL *origin = _config.url;
	NSInteger expectedPort = [TSSegmentedDownloader normalizedPortForURL:origin];
	BOOL sameServer = [challenge.protectionSpace.host.lowercaseString isEqualToString:origin.host.lowercaseString] &&
	                  challenge.protectionSpace.port == expectedPort &&
	                  [challenge.protectionSpace.protocol.lowercaseString isEqualToString:@"https"] &&
	                  !challenge.protectionSpace.isProxy &&
	                  [TSSegmentedDownloader isSameOriginURL:task.currentRequest.URL asURL:origin];

	if(!supported || !sameServer || !challenge.protectionSpace.receivesCredentialSecurely || challenge.previousFailureCount > 0)
	{
		completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge, nil);
		return;
	}

	NSString *password = _config.passwordProvider ? _config.passwordProvider() : nil;
	if(_config.username.length == 0 || password.length == 0)
	{
		completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge, nil);
		return;
	}

	NSURLCredential *cred = [NSURLCredential credentialWithUser:_config.username password:password persistence:NSURLCredentialPersistenceNone];
	completionHandler(NSURLSessionAuthChallengeUseCredential, cred);
}

- (void)URLSession:(NSURLSession *)session
          dataTask:(NSURLSessionDataTask *)dataTask
didReceiveResponse:(NSURLResponse *)response
 completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler
{
	if(_stopped || _finished)
	{
		completionHandler(NSURLSessionResponseCancel);
		return;
	}

	NSHTTPURLResponse *http = [response isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)response : nil;
	if(!http)
	{
		completionHandler(NSURLSessionResponseCancel);
		[self failWithError:[NSError errorWithDomain:TSSegmentedErrorDomain code:5 userInfo:@{NSLocalizedDescriptionKey : @"Invalid server response."}]];
		return;
	}

	if(dataTask == _probeTask)
	{
		completionHandler(NSURLSessionResponseCancel);
		_probeTask = nil;
		[self handleProbeResponse:http];
		return;
	}

	NSNumber *taskKey = @(dataTask.taskIdentifier);
	NSNumber *segIndexNum = _taskToSegmentIndex[taskKey];
	if(segIndexNum)
	{
		NSUInteger idx = segIndexNum.unsignedIntegerValue;
		NSInteger status = http.statusCode;

		if(status == 206)
		{
			if(idx >= _segments.count)
			{
				completionHandler(NSURLSessionResponseCancel);
				return;
			}
			TSSegmentInfo *seg = _segments[idx];
			int64_t expectedOffset = seg.start + seg.received;

			int64_t rStart = -1, rEnd = -1, rTotal = -1;
			NSString *cr = [http valueForHTTPHeaderField:@"Content-Range"];
			if(![TSSegmentedDownloader parseContentRange:cr rangeStart:&rStart rangeEnd:&rEnd totalBytes:&rTotal] ||
			   rStart != expectedOffset)
			{
				completionHandler(NSURLSessionResponseCancel);
				[self fallbackToSingleStream];
				return;
			}
			if(rTotal > 0 && _expectedTotal > 0 && rTotal != _expectedTotal)
			{
				completionHandler(NSURLSessionResponseCancel);
				[self failWithError:[NSError errorWithDomain:TSSegmentedErrorDomain code:6 userInfo:@{NSLocalizedDescriptionKey : @"The remote file changed during download."}]];
				return;
			}
			NSString *respETag = [http valueForHTTPHeaderField:@"ETag"];
			if(_expectedETag.length == 0 && respETag.length > 0)
			{
				_expectedETag = respETag;
			}
			else if(_expectedETag.length > 0 && respETag.length > 0 && ![respETag isEqualToString:_expectedETag])
			{
				completionHandler(NSURLSessionResponseCancel);
				[self failWithError:[NSError errorWithDomain:TSSegmentedErrorDomain code:7 userInfo:@{NSLocalizedDescriptionKey : @"The remote file ETag changed during download."}]];
				return;
			}

			_segmentRetries[segIndexNum] = @0;
			if(_state == TSSegmentedDownloadStateRetrying)
			{
				_state = TSSegmentedDownloadStateDownloading;
				_statusDetail = @"Downloading";
			}
			completionHandler(NSURLSessionResponseAllow);
			return;
		}

		if(status == 200)
		{
			completionHandler(NSURLSessionResponseCancel);
			[self fallbackToSingleStream];
			return;
		}

		if([TSSegmentedDownloader isThrottleHTTPStatus:status])
		{
			completionHandler(NSURLSessionResponseCancel);
			[_segmentTasks removeObjectForKey:taskKey];
			[_taskToSegmentIndex removeObjectForKey:taskKey];
			[self handleThrottleForSegmentIndex:idx status:status];
			return;
		}

		completionHandler(NSURLSessionResponseCancel);
		[_segmentTasks removeObjectForKey:taskKey];
		[_taskToSegmentIndex removeObjectForKey:taskKey];
		if(_fallbackDone) [self failWithHTTPStatus:status];
		else [self fallbackToSingleStream];
		return;
	}

	if(dataTask == _singleTask)
	{
		NSInteger status = http.statusCode;
		if(status < 200 || status >= 300)
		{
			completionHandler(NSURLSessionResponseCancel);
			[self failWithHTTPStatus:status];
			return;
		}

		int64_t parsedCL = -1;
		NSString *cl = [http valueForHTTPHeaderField:@"Content-Length"];
		if([TSSegmentedDownloader parseStrictInt64:cl value:&parsedCL] && parsedCL > 0)
		{
			_singleTotal = parsedCL;
		}
		else if(http.expectedContentLength > 0)
		{
			_singleTotal = http.expectedContentLength;
		}
		else
		{
			_singleTotal = -1;
		}

		if(_probeFromSingle)
		{
			_probeFromSingle = NO;
			if(http.URL) _requestURL = http.URL;
			if(self.onProbe)
			{
				TSSegmentedProbeResult *probe = [TSSegmentedProbeResult new];
				probe.totalBytes = _singleTotal;
				probe.supportsRanges = NO;
				probe.etag = [http valueForHTTPHeaderField:@"ETag"];
				probe.suggestedFileName = [TSSegmentedDownloader fileNameFromContentDisposition:[http valueForHTTPHeaderField:@"Content-Disposition"]];
				probe.contentType = [[[http valueForHTTPHeaderField:@"Content-Type"] componentsSeparatedByString:@";"].firstObject stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
				probe.finalURL = http.URL;
				self.onProbe(probe);
			}
		}

		completionHandler(NSURLSessionResponseAllow);
		[self reportProgressForced:YES];
		return;
	}

	completionHandler(NSURLSessionResponseCancel);
}

- (void)URLSession:(NSURLSession *)session
          dataTask:(NSURLSessionDataTask *)dataTask
    didReceiveData:(NSData *)data
{
	if(_stopped || _finished || _fileDescriptor < 0) return;

	NSNumber *taskKey = @(dataTask.taskIdentifier);
	NSNumber *segIndexNum = _taskToSegmentIndex[taskKey];
	if(segIndexNum)
	{
		NSUInteger idx = segIndexNum.unsignedIntegerValue;
		if(idx >= _segments.count) return;
		TSSegmentInfo *seg = _segments[idx];
		int64_t remaining = seg.length - seg.received;
		if(remaining <= 0) return;

		NSData *chunk = data;
		if((int64_t)data.length > remaining)
		{
			chunk = [data subdataWithRange:NSMakeRange(0, (NSUInteger)remaining)];
		}

		if(![self writeData:chunk atOffset:(seg.start + seg.received)]) return;
		seg.received += (int64_t)chunk.length;
		[self reportProgressForced:NO];
		return;
	}

	if(dataTask == _singleTask)
	{
		if(![self writeData:data atOffset:_singleReceived]) return;
		_singleReceived += (int64_t)data.length;
		// Guard against servers sending incorrect/smaller Content-Length metadata:
		// never allow downloaded > total to report a bogus 100% while still running.
		BOOL totalInvalidated = NO;
		if(_singleTotal > 0 && _singleReceived > _singleTotal)
		{
			_singleTotal = -1;
			totalInvalidated = YES;
		}
		[self reportProgressForced:totalInvalidated];
	}
}

- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
didCompleteWithError:(NSError *)error
{
	if(_stopped || _finished) return;

	if(task == _probeTask)
	{
		_probeTask = nil;
		if(_state == TSSegmentedDownloadStateProbing && error && ![TSSegmentedDownloader isCancelledError:error])
		{
			[self failWithError:error];
		}
		return;
	}

	NSNumber *taskKey = @(task.taskIdentifier);
	NSNumber *segIndexNum = _taskToSegmentIndex[taskKey];
	if(segIndexNum)
	{
		[_taskToSegmentIndex removeObjectForKey:taskKey];
		[_segmentTasks removeObjectForKey:taskKey];
		if(error && [TSSegmentedDownloader isCancelledError:error]) return;

		NSUInteger idx = segIndexNum.unsignedIntegerValue;
		if(idx < _segments.count && _segments[idx].isDone)
		{
			[self fillSlots];
		}
		else
		{
			[self retrySegmentAtIndex:idx afterError:error];
		}
		return;
	}

	if(task == _singleTask)
	{
		_singleTask = nil;
		if(error)
		{
			if(![TSSegmentedDownloader isCancelledError:error]) [self failWithError:error];
			return;
		}
		if(_singleTotal > 0 && _singleReceived < _singleTotal)
		{
			[self failWithError:[NSError errorWithDomain:TSSegmentedErrorDomain code:8 userInfo:@{NSLocalizedDescriptionKey : [NSString stringWithFormat:@"Connection closed early (%lld of %lld bytes).", _singleReceived, _singleTotal]}]];
			return;
		}
		[self finishSuccess];
	}
}

@end
