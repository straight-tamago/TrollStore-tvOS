#import "TSAirDropReceiver.h"
#import "TSAirDropReceiveViewController.h"
#import "TSInstallationController.h"
#import "TSWebDAVClient.h"
#import <TSPresentationDelegate.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <sys/sysctl.h>
#import <archive.h>
#import <archive_entry.h>

NSString *const TSAirDropErrorDomain = @"TSAirDropErrorDomain";

typedef NS_ENUM(NSInteger, TSAirDropTransferStateValue) {
	TSAirDropTransferStateValueCreated = 1,
	TSAirDropTransferStateValueTransferring = 2,
	TSAirDropTransferStateValueSenderCancelled = 3,
	TSAirDropTransferStateValueCompleted = 4,
	TSAirDropTransferStateValueActionsStarted = 5,
	TSAirDropTransferStateValueReadyForOpen = 6,
	TSAirDropTransferStateValueTerminated = 7,
	TSAirDropTransferStateValueFailed = 8
};

typedef NS_ENUM(NSInteger, TSAirDropUserResponseValue) {
	TSAirDropUserResponseValueNone = 0,
	TSAirDropUserResponseValueAccepted = 1,
	TSAirDropUserResponseValueCancelled = 2
};

typedef NS_ENUM(NSInteger, TSAirDropFailureReasonValue) {
	TSAirDropFailureReasonValueNone = 0,
	TSAirDropFailureReasonValueError = 1,
	TSAirDropFailureReasonValueMixedTypes = 2,
	TSAirDropFailureReasonValueActionsFailed = 3
};

typedef NS_ENUM(NSInteger, TSAirDropDiscoverableModeValue) {
	TSAirDropDiscoverableModeValueOff = 0,
	TSAirDropDiscoverableModeValueContactsOnly = 1,
	TSAirDropDiscoverableModeValueEveryone = 2
};

static const int64_t TSAirDropMinimumHeadroomBytes = 64LL * 1024LL * 1024LL;
static void *TSAirDropProgressKVOContext = &TSAirDropProgressKVOContext;
static const NSUInteger TSAirDropMaxLifecycleEvents = 40;
static const NSUInteger TSAirDropMaxTransferEvents = 120;

static NSString *TSAirDropStateName(NSInteger state)
{
	switch(state)
	{
		case TSAirDropTransferStateValueCreated: return @"Created";
		case TSAirDropTransferStateValueTransferring: return @"Transferring";
		case TSAirDropTransferStateValueSenderCancelled: return @"SenderCancelled";
		case TSAirDropTransferStateValueCompleted: return @"Completed";
		case TSAirDropTransferStateValueActionsStarted: return @"ActionsStarted";
		case TSAirDropTransferStateValueReadyForOpen: return @"ReadyForOpen";
		case TSAirDropTransferStateValueTerminated: return @"Terminated";
		case TSAirDropTransferStateValueFailed: return @"Failed";
		default: return @"Unknown";
	}
}

static NSString *TSAirDropUserResponseName(NSInteger resp)
{
	switch(resp)
	{
		case TSAirDropUserResponseValueNone: return @"None";
		case TSAirDropUserResponseValueAccepted: return @"Accepted";
		case TSAirDropUserResponseValueCancelled: return @"Cancelled";
		default: return @"Unknown";
	}
}

static NSString *TSAirDropFailureReasonName(NSInteger reason)
{
	switch(reason)
	{
		case TSAirDropFailureReasonValueNone: return @"None";
		case TSAirDropFailureReasonValueError: return @"Error";
		case TSAirDropFailureReasonValueMixedTypes: return @"MixedTypes";
		case TSAirDropFailureReasonValueActionsFailed: return @"ActionsFailed";
		default: return @"Unknown";
	}
}

static NSString *TSAirDropDiscoverableModeName(NSInteger mode)
{
	switch(mode)
	{
		case TSAirDropDiscoverableModeValueOff: return @"Off";
		case TSAirDropDiscoverableModeValueContactsOnly: return @"ContactsOnly";
		case TSAirDropDiscoverableModeValueEveryone: return @"Everyone";
		default: return @"Unknown";
	}
}

static NSString *TSAirDropHardwareMachine(void)
{
	size_t size = 0;
	if(sysctlbyname("hw.machine", NULL, &size, NULL, 0) != 0 || size == 0 || size > 128)
	{
		return @"unknown";
	}
	char buf[129] = {0};
	if(sysctlbyname("hw.machine", buf, &size, NULL, 0) != 0)
	{
		return @"unknown";
	}
	return [NSString stringWithUTF8String:buf] ?: @"unknown";
}

static NSString *TSAirDropFormatErrorRecursive(NSError *error, NSUInteger depth)
{
	if(!error) return @"nil";
	if(depth > 5) return @"<depth limit>";

	NSMutableString *out = [NSMutableString stringWithFormat:@"domain=%@ code=%ld desc=\"%@\"",
		error.domain ?: @"(nil)", (long)error.code, error.localizedDescription ?: @""];
	if(error.localizedFailureReason.length)
	{
		[out appendFormat:@" reason=\"%@\"", error.localizedFailureReason];
	}
	if(error.localizedRecoverySuggestion.length)
	{
		[out appendFormat:@" suggestion=\"%@\"", error.localizedRecoverySuggestion];
	}
	NSError *underlying = error.userInfo[NSUnderlyingErrorKey];
	if([underlying isKindOfClass:[NSError class]])
	{
		[out appendFormat:@" underlying={%@}", TSAirDropFormatErrorRecursive(underlying, depth + 1)];
	}
	if(@available(tvOS 14.5, *))
	{
		NSArray *multi = error.userInfo[NSMultipleUnderlyingErrorsKey];
		if([multi isKindOfClass:[NSArray class]] && multi.count > 0)
		{
			[out appendString:@" underlyingMultiple=["];
			[multi enumerateObjectsUsingBlock:^(id obj, NSUInteger idx, BOOL *stop) {
				(void)stop;
				if([obj isKindOfClass:[NSError class]])
				{
					if(idx > 0) [out appendString:@"; "];
					[out appendString:TSAirDropFormatErrorRecursive((NSError *)obj, depth + 1)];
				}
			}];
			[out appendString:@"]"];
		}
	}
	return out;
}

static BOOL TSAirDropBoolProperty(id obj, SEL sel)
{
	if(!obj || ![obj respondsToSelector:sel]) return NO;
	return ((BOOL (*)(id, SEL))objc_msgSend)(obj, sel);
}

static NSInteger TSAirDropIntegerProperty(id obj, SEL sel)
{
	if(!obj || ![obj respondsToSelector:sel]) return 0;
	return ((NSInteger (*)(id, SEL))objc_msgSend)(obj, sel);
}

static void TSAirDropSetIntegerProperty(id obj, SEL sel, NSInteger value)
{
	if(!obj || ![obj respondsToSelector:sel]) return;
	((void (*)(id, SEL, NSInteger))objc_msgSend)(obj, sel, value);
}

static id TSAirDropObjectProperty(id obj, SEL sel)
{
	if(!obj || ![obj respondsToSelector:sel]) return nil;
	return ((id (*)(id, SEL))objc_msgSend)(obj, sel);
}

static void TSAirDropVoidCall(id obj, SEL sel)
{
	if(!obj || ![obj respondsToSelector:sel]) return;
	((void (*)(id, SEL))objc_msgSend)(obj, sel);
}

static void TSAirDropSetObjectProperty(id obj, SEL sel, id arg)
{
	if(!obj || ![obj respondsToSelector:sel]) return;
	((void (*)(id, SEL, id))objc_msgSend)(obj, sel, arg);
}

@implementation TSAirDropReceiver
{
	BOOL _frameworksLoaded;
	BOOL _frameworksAvailable;
	BOOL _active;
	BOOL _discoverable;
	BOOL _cleanedInitialStaleFiles;
	BOOL _handlingInstall;

	id _discoveryController;
	id _transferObserver;

	NSString *_activeTransferIdentifier;
	id _activeTransfer;
	NSString *_activeFileName;
	NSString *_activeSenderName;
	BOOL _activeTransferAccepted;
	BOOL _activeTransferValidating;
	BOOL _activeTransferDidDismissForInstall;

	NSProgress *_observedProgress;
	int64_t _lastKnownCompletedBytes;
	int64_t _lastKnownTotalBytes;
	int64_t _lastLoggedProgressBucket;
	int64_t _lastSampleBytes;
	NSTimeInterval _lastSampleTime;
	double _smoothedBytesPerSecond;

	TSAirDropReceiveViewController *_receiveModal;
	NSMutableSet<NSString *> *_handledTransferIdentifiers;
	NSMutableSet<NSString *> *_rejectedNoticeIdentifiers;

	NSObject *_diagnosticLock;
	NSDateFormatter *_diagnosticDateFormatter;
	NSMutableArray<NSString *> *_lifecycleEvents;
	NSMutableArray<NSString *> *_transferEvents;
	NSString *_frameworkDiagSummary;
	NSString *_downloadsURLDiagSummary;
	NSDictionary *_lastTransferSnapshot;

	dispatch_queue_t _workQueue;
}

+ (instancetype)sharedReceiver
{
	static TSAirDropReceiver *shared = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		shared = [[TSAirDropReceiver alloc] init];
	});
	return shared;
}

- (instancetype)init
{
	self = [super init];
	if(self)
	{
		_handledTransferIdentifiers = [NSMutableSet set];
		_rejectedNoticeIdentifiers = [NSMutableSet set];
		_diagnosticLock = [NSObject new];
		_diagnosticDateFormatter = [[NSDateFormatter alloc] init];
		_diagnosticDateFormatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
		_diagnosticDateFormatter.dateFormat = @"HH:mm:ss.SSS";
		_lifecycleEvents = [NSMutableArray array];
		_transferEvents = [NSMutableArray array];
		_workQueue = dispatch_queue_create("com.opa334.TrollStore.airdrop.work", DISPATCH_QUEUE_SERIAL);
		[self recordLifecycleEvent:@"init machine=%@ tvOS=%@", TSAirDropHardwareMachine(), UIDevice.currentDevice.systemVersion ?: @"?"];
	}
	return self;
}

- (void)dealloc
{
	[self stopProgressObservation];
}

- (BOOL)isActive
{
	return _active;
}

- (BOOL)isDiscoverable
{
	return _discoverable;
}

- (BOOL)hasActiveTransfer
{
	return _activeTransferIdentifier != nil || _handlingInstall;
}

#pragma mark - Real-Device Diagnostics

- (NSString *)formattedTimestampNow
{
	@synchronized(_diagnosticLock)
	{
		return [_diagnosticDateFormatter stringFromDate:[NSDate date]] ?: @"--:--:--.---";
	}
}

- (void)appendFormattedLine:(NSString *)line toArray:(NSMutableArray<NSString *> *)array maxCount:(NSUInteger)maxCount
{
	@synchronized(_diagnosticLock)
	{
		[array addObject:line];
		while(array.count > maxCount)
		{
			[array removeObjectAtIndex:0];
		}
	}
}

- (void)recordLifecycleEvent:(NSString *)format, ...
{
	va_list args;
	va_start(args, format);
	NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
	va_end(args);
	NSString *line = [NSString stringWithFormat:@"[%@] %@", [self formattedTimestampNow], msg];
	[self appendFormattedLine:line toArray:_lifecycleEvents maxCount:TSAirDropMaxLifecycleEvents];
	NSLog(@"[AirDrop] %@", msg);
}

- (void)recordTransferEvent:(NSString *)format, ...
{
	va_list args;
	va_start(args, format);
	NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
	va_end(args);
	NSString *line = [NSString stringWithFormat:@"[%@] %@", [self formattedTimestampNow], msg];
	[self appendFormattedLine:line toArray:_transferEvents maxCount:TSAirDropMaxTransferEvents];
	NSLog(@"[AirDrop][Transfer] %@", msg);
}

- (void)resetTransferDiagnosticLogForNewTransfer:(NSString *)identifier
{
	@synchronized(_diagnosticLock)
	{
		[_transferEvents removeAllObjects];
		_lastTransferSnapshot = nil;
	}
	[self recordTransferEvent:@"New incoming session id=%@", identifier];
}

- (NSString *)describeAction:(id)action
{
	if(!action) return @"nil";
	NSString *actId = [self safeString:TSAirDropObjectProperty(action, @selector(actionIdentifier))] ?: @"?";
	NSString *title = [self safeString:TSAirDropObjectProperty(action, @selector(localizedTitle))] ?: @"?";
	NSInteger minState = TSAirDropIntegerProperty(action, @selector(minRequiredTransferState));
	NSInteger maxState = TSAirDropIntegerProperty(action, @selector(maxTransferState));
	BOOL updResp = TSAirDropBoolProperty(action, @selector(shouldUpdateUserResponse));
	BOOL reqUnlock = TSAirDropBoolProperty(action, @selector(requiresUnlockedUI));
	id handler = TSAirDropObjectProperty(action, @selector(actionHandler));
	return [NSString stringWithFormat:@"%@(title=\"%@\", min=%ld, max=%ld, updResp=%d, unlock=%d, handler=%@)",
		actId, title, (long)minState, (long)maxState, updResp, reqUnlock, handler ? @"yes" : @"no"];
}

- (NSString *)xpcConnectionStateDescriptionForObserver:(id)observer
{
	if(!observer) return @"observer=nil";
	NSXPCConnection *conn = nil;
	@try {
		conn = [observer valueForKey:@"connection"];
	} @catch(NSException *e) {
		return [NSString stringWithFormat:@"kvc_exception=%@", e.reason ?: e.name];
	}
	if(![conn isKindOfClass:[NSXPCConnection class]]) return @"connection=nil";
	return [NSString stringWithFormat:@"service=%@ pid=%d", conn.serviceName ?: @"?", conn.processIdentifier];
}

- (NSDictionary *)captureSnapshotDictionaryFromTransfer:(id)transfer
{
	NSMutableDictionary *d = [NSMutableDictionary dictionary];
	NSString *identifier = [self safeString:TSAirDropObjectProperty(transfer, @selector(identifier))] ?: @"";
	NSInteger state = TSAirDropIntegerProperty(transfer, @selector(transferState));
	NSInteger userResponse = TSAirDropIntegerProperty(transfer, @selector(userResponse));
	NSInteger failureReason = TSAirDropIntegerProperty(transfer, @selector(failureReason));
	BOOL needsAction = TSAirDropBoolProperty(transfer, @selector(needsAction));
	BOOL isJustFiles = TSAirDropBoolProperty(transfer, @selector(isJustFiles));

	id metaData = TSAirDropObjectProperty(transfer, @selector(metaData));
	BOOL canAutoAccept = TSAirDropBoolProperty(metaData, @selector(canAutoAccept));
	BOOL didAutoAccept = TSAirDropBoolProperty(metaData, @selector(didAutoAccept));
	BOOL senderIsMe = TSAirDropBoolProperty(metaData, @selector(senderIsMe));
	BOOL verifiable = TSAirDropBoolProperty(metaData, @selector(isVerifiableIdentity));
	NSArray *rawFiles = TSAirDropObjectProperty(metaData, @selector(rawFiles));
	NSString *contentsTitle = [self safeString:TSAirDropObjectProperty(transfer, @selector(contentsTitle))];
	NSArray<NSURL *> *completedURLs = TSAirDropObjectProperty(transfer, @selector(completedURLs));
	NSProgress *progress = TSAirDropObjectProperty(transfer, @selector(transferProgress));
	NSError *transferError = TSAirDropObjectProperty(transfer, @selector(error));
	NSArray *possibleActions = TSAirDropObjectProperty(transfer, @selector(possibleActions));
	id selectedAction = TSAirDropObjectProperty(transfer, @selector(selectedAction));
	id cancelAction = TSAirDropObjectProperty(transfer, @selector(cancelAction));

	NSMutableArray<NSString *> *possibleDesc = [NSMutableArray array];
	for(id act in (possibleActions ?: @[]))
	{
		[possibleDesc addObject:[self describeAction:act]];
	}

	d[@"identifier"] = identifier;
	d[@"state"] = @(state);
	d[@"userResponse"] = @(userResponse);
	d[@"failureReason"] = @(failureReason);
	d[@"needsAction"] = @(needsAction);
	d[@"isJustFiles"] = @(isJustFiles);
	d[@"canAutoAccept"] = @(canAutoAccept);
	d[@"didAutoAccept"] = @(didAutoAccept);
	d[@"senderIsMe"] = @(senderIsMe);
	d[@"verifiable"] = @(verifiable);
	if(rawFiles) d[@"rawFiles"] = [rawFiles copy];
	if(contentsTitle) d[@"contentsTitle"] = contentsTitle;
	NSString *senderDisplay = [self displaySenderNameFromMetaData:metaData];
	if(senderDisplay) d[@"senderDisplay"] = senderDisplay;
	if(completedURLs) d[@"completedURLs"] = [completedURLs copy];
	if(progress)
	{
		d[@"progress"] = progress;
		d[@"completedBytes"] = @(progress.completedUnitCount);
		d[@"totalBytes"] = @(progress.totalUnitCount);
	}
	if(transferError) d[@"error"] = transferError;
	d[@"possibleActionsDesc"] = possibleDesc;
	if(selectedAction) d[@"selectedActionDesc"] = [self describeAction:selectedAction];
	if(cancelAction) d[@"cancelActionDesc"] = [self describeAction:cancelAction];
	return d;
}

- (NSString *)buildDiagnosticReportForCallSite:(NSString *)callSite
                                  failureTitle:(NSString *)title
                                failureMessage:(NSString *)message
                                transferInfo:(nullable NSDictionary *)info
{
	NSMutableString *r = [NSMutableString string];
	[r appendFormat:@"TrollStore tvOS AirDrop Diagnostics (%@)\n", [self formattedTimestampNow]];
	[r appendString:@"==================================================\n"];
	[r appendFormat:@"Failure Call Site : %@\n", callSite ?: @"(unknown)"];
	[r appendFormat:@"Failure Title     : %@\n", title ?: @"(none)"];
	[r appendFormat:@"Failure Summary   : %@\n", message ?: @"(none)"];
	[r appendFormat:@"Device / OS       : %@ · tvOS %@\n", TSAirDropHardwareMachine(), UIDevice.currentDevice.systemVersion ?: @"?"];
	[r appendFormat:@"App Active / Disc : active=%d discoverable=%d\n", _active, _discoverable];
	if(_discoveryController)
	{
		NSInteger mode = TSAirDropIntegerProperty(_discoveryController, @selector(discoverableMode));
		BOOL vis = TSAirDropBoolProperty(_discoveryController, @selector(isVisible));
		[r appendFormat:@"Discovery Mode    : %ld (%@) visible=%d\n", (long)mode, TSAirDropDiscoverableModeName(mode), vis];
	}
	else
	{
		[r appendString:@"Discovery Mode    : controller=nil\n"];
	}
	[r appendFormat:@"XPC Observer      : %@\n", [self xpcConnectionStateDescriptionForObserver:_transferObserver]];
	[r appendFormat:@"Frameworks        : %@\n", _frameworkDiagSummary ?: @"not loaded"];
	[r appendFormat:@"Downloads URL     : %@\n", _downloadsURLDiagSummary ?: @"not probed"];

	NSDictionary *snap = info;
	@synchronized(_diagnosticLock)
	{
		if(!snap) snap = _lastTransferSnapshot;
	}
	if(snap)
	{
		NSInteger st = [snap[@"state"] integerValue];
		NSInteger ur = [snap[@"userResponse"] integerValue];
		NSInteger fr = [snap[@"failureReason"] integerValue];
		NSError *err = snap[@"error"];
		NSArray<NSURL *> *urls = snap[@"completedURLs"];
		NSArray *possible = snap[@"possibleActionsDesc"];

		[r appendString:@"\n--- Latest Transfer State ---\n"];
		[r appendFormat:@"Transfer ID       : %@\n", snap[@"identifier"] ?: _activeTransferIdentifier ?: @"?"];
		[r appendFormat:@"Filename / Sender : %@ · %@\n", _activeFileName ?: @"?", snap[@"senderDisplay"] ?: _activeSenderName ?: @"?"];
		[r appendFormat:@"Raw State         : %ld (%@)\n", (long)st, TSAirDropStateName(st)];
		[r appendFormat:@"User Response     : %ld (%@) acceptedFlag=%d\n", (long)ur, TSAirDropUserResponseName(ur), _activeTransferAccepted];
		[r appendFormat:@"Failure Reason    : %ld (%@)\n", (long)fr, TSAirDropFailureReasonName(fr)];
		[r appendFormat:@"AutoAccept / Me   : canAutoAccept=%d didAutoAccept=%d senderIsMe=%d verifiable=%d isJustFiles=%d needsAction=%d\n",
			[snap[@"canAutoAccept"] boolValue], [snap[@"didAutoAccept"] boolValue],
			[snap[@"senderIsMe"] boolValue], [snap[@"verifiable"] boolValue],
			[snap[@"isJustFiles"] boolValue], [snap[@"needsAction"] boolValue]];
		[r appendFormat:@"Progress Bytes    : completed=%lld total=%lld (lastKnown completed=%lld total=%lld)\n",
			[snap[@"completedBytes"] longLongValue], [snap[@"totalBytes"] longLongValue],
			_lastKnownCompletedBytes, _lastKnownTotalBytes];
		[r appendFormat:@"NSError           : %@\n", TSAirDropFormatErrorRecursive(err, 0)];
		[r appendFormat:@"Possible Actions  : %@\n", possible.count ? [possible componentsJoinedByString:@", "] : @"[]"];
		[r appendFormat:@"Selected Action   : %@\n", snap[@"selectedActionDesc"] ?: @"nil"];
		[r appendFormat:@"Cancel Action     : %@\n", snap[@"cancelActionDesc"] ?: @"nil"];
		[r appendFormat:@"Completed URLs    : %lu items\n", (unsigned long)urls.count];
		for(NSURL *u in urls)
		{
			BOOL exists = [NSFileManager.defaultManager fileExistsAtPath:u.path];
			NSDictionary *attrs = exists ? [NSFileManager.defaultManager attributesOfItemAtPath:u.path error:nil] : nil;
			[r appendFormat:@"  - %@ (exists=%d size=%lld)\n", u.path, exists, [attrs[NSFileSize] longLongValue]];
		}
		NSArray *rawFiles = snap[@"rawFiles"];
		if(rawFiles.count)
		{
			[r appendFormat:@"Metadata rawFiles : %@\n", rawFiles];
		}
	}

	NSArray<NSString *> *lifeCopy = nil;
	NSArray<NSString *> *xferCopy = nil;
	@synchronized(_diagnosticLock)
	{
		lifeCopy = [_lifecycleEvents copy];
		xferCopy = [_transferEvents copy];
	}
	[r appendString:@"\n--- Transfer Event Trace ---\n"];
	for(NSString *line in xferCopy)
	{
		[r appendFormat:@"%@\n", line];
	}
	if(xferCopy.count == 0) [r appendString:@"(none)\n"];

	[r appendString:@"\n--- Lifecycle & Discovery Trace ---\n"];
	for(NSString *line in lifeCopy)
	{
		[r appendFormat:@"%@\n", line];
	}
	if(lifeCopy.count == 0) [r appendString:@"(none)\n"];

	return r;
}

+ (BOOL)completedFileExistsAndNonEmptyAtURL:(nullable NSURL *)url
{
	if(![url isKindOfClass:[NSURL class]] || !url.isFileURL) return NO;
	BOOL isDir = NO;
	if(![[NSFileManager defaultManager] fileExistsAtPath:url.path isDirectory:&isDir] || isDir) return NO;
	NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:url.path error:nil];
	return [attrs[NSFileSize] longLongValue] > 0;
}

#pragma mark - Private Framework Loading

- (BOOL)loadSharingFrameworksIfNeeded
{
	if(_frameworksLoaded) return _frameworksAvailable;
	_frameworksLoaded = YES;

	NSBundle *sharingBundle = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/Sharing.framework"];
	NSBundle *sharingUIBundle = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/SharingUI.framework"];

	NSError *sharingErr = nil;
	NSError *sharingUIErr = nil;
	BOOL loadedSharing = sharingBundle ? [sharingBundle loadAndReturnError:&sharingErr] : NO;
	BOOL loadedSharingUI = sharingUIBundle ? [sharingUIBundle loadAndReturnError:&sharingUIErr] : NO;

	Class observerClass = NSClassFromString(@"SFAirDropTransferObserver");
	Class discoveryClass = NSClassFromString(@"SFAirDropDiscoveryController");
	_frameworksAvailable = (loadedSharing && loadedSharingUI && observerClass != Nil && discoveryClass != Nil);

	_frameworkDiagSummary = [NSString stringWithFormat:@"Sharing=%d(%@) SharingUI=%d(%@) Observer=%@ Discovery=%@",
		loadedSharing, sharingErr ? TSAirDropFormatErrorRecursive(sharingErr, 0) : @"ok",
		loadedSharingUI, sharingUIErr ? TSAirDropFormatErrorRecursive(sharingUIErr, 0) : @"ok",
		observerClass ? @"ok" : @"nil",
		discoveryClass ? @"ok" : @"nil"];

	NSError *dlErr = nil;
	NSURL *dlURL = [[NSFileManager defaultManager] URLForDirectory:NSDownloadsDirectory
	                                                        inDomain:NSUserDomainMask
	                                               appropriateForURL:nil
	                                                          create:NO
	                                                           error:&dlErr];
	BOOL dlExists = dlURL ? [[NSFileManager defaultManager] fileExistsAtPath:dlURL.path] : NO;
	_downloadsURLDiagSummary = dlURL
		? [NSString stringWithFormat:@"%@ (exists=%d)", dlURL.path, dlExists]
		: [NSString stringWithFormat:@"nil (%@)", TSAirDropFormatErrorRecursive(dlErr, 0)];

	[self recordLifecycleEvent:@"loadFrameworks -> available=%d [%@] DownloadsURL=%@", _frameworksAvailable, _frameworkDiagSummary, _downloadsURLDiagSummary];
	return _frameworksAvailable;
}

#pragma mark - Foreground Lifecycle

- (void)applicationDidBecomeActive
{
	dispatch_block_t work = ^{
		self->_active = YES;
		[self recordLifecycleEvent:@"applicationDidBecomeActive (handlingInstall=%d activeXfer=%@)", self->_handlingInstall, self->_activeTransferIdentifier ?: @"nil"];
		if(!self->_cleanedInitialStaleFiles)
		{
			self->_cleanedInitialStaleFiles = YES;
			[self cleanupStaleStagingFilesIfIdle];
		}

		if(![self loadSharingFrameworksIfNeeded]) return;

#if TARGET_OS_SIMULATOR
		// SharingUI/sharingd XPC daemon is not functional on tvOS Simulator.
		return;
#else
		[self startDiscoveryIfNeeded];
		[self startTransferObserverIfNeeded];
#endif
	};

	if(NSThread.isMainThread) work();
	else dispatch_async(dispatch_get_main_queue(), work);
}

- (void)applicationWillResignActive
{
	dispatch_block_t work = ^{
		self->_active = NO;
		[self recordLifecycleEvent:@"applicationWillResignActive (activeXfer=%@)", self->_activeTransferIdentifier ?: @"nil"];
		// Immediately end availability for new incoming AirDrop transfers when leaving active focus.
		[self stopDiscoveryAndRelease];
	};

	if(NSThread.isMainThread) work();
	else dispatch_async(dispatch_get_main_queue(), work);
}

- (void)applicationDidEnterBackground
{
	dispatch_block_t work = ^{
		self->_active = NO;
		[self recordLifecycleEvent:@"applicationDidEnterBackground (activeXfer=%@)", self->_activeTransferIdentifier ?: @"nil"];
		[self stopDiscoveryAndRelease];
		[self cancelAndTearDownActiveTransferIfBackgrounded];
		[self stopTransferObserverAndRelease];
		[self cleanupStaleStagingFilesIfIdle];
	};

	if(NSThread.isMainThread) work();
	else dispatch_async(dispatch_get_main_queue(), work);
}

- (void)startDiscoveryIfNeeded
{
	Class discoveryClass = NSClassFromString(@"SFAirDropDiscoveryController");
	if(!discoveryClass) return;

	if(!_discoveryController)
	{
		_discoveryController = [[discoveryClass alloc] init];
		TSAirDropSetObjectProperty(_discoveryController, @selector(setDelegate:), self);
	}
	TSAirDropSetIntegerProperty(_discoveryController, @selector(setDiscoverableMode:), TSAirDropDiscoverableModeValueEveryone);
	NSInteger mode = TSAirDropIntegerProperty(_discoveryController, @selector(discoverableMode));
	_discoverable = (mode != TSAirDropDiscoverableModeValueOff);
	[self recordLifecycleEvent:@"startDiscovery mode=%ld (%@) visible=%d", (long)mode, TSAirDropDiscoverableModeName(mode), TSAirDropBoolProperty(_discoveryController, @selector(isVisible))];
}

- (void)stopDiscoveryAndRelease
{
	if(_discoveryController)
	{
		TSAirDropSetIntegerProperty(_discoveryController, @selector(setDiscoverableMode:), TSAirDropDiscoverableModeValueOff);
		TSAirDropSetObjectProperty(_discoveryController, @selector(setDelegate:), nil);
		TSAirDropVoidCall(_discoveryController, @selector(invalidate));
		_discoveryController = nil;
		[self recordLifecycleEvent:@"stopDiscoveryAndRelease invalidated"];
	}
	_discoverable = NO;
}

- (void)startTransferObserverIfNeeded
{
	Class observerClass = NSClassFromString(@"SFAirDropTransferObserver");
	if(!observerClass) return;

	if(!_transferObserver)
	{
		_transferObserver = [[observerClass alloc] init];
		TSAirDropSetObjectProperty(_transferObserver, @selector(setDelegate:), self);
		TSAirDropVoidCall(_transferObserver, @selector(activate));
		[self recordLifecycleEvent:@"startTransferObserver activated (%@)", [self xpcConnectionStateDescriptionForObserver:_transferObserver]];
	}
}

- (void)stopTransferObserverAndRelease
{
	[self stopProgressObservation];
	if(_transferObserver)
	{
		[self recordLifecycleEvent:@"stopTransferObserver invalidating (%@)", [self xpcConnectionStateDescriptionForObserver:_transferObserver]];
		TSAirDropSetObjectProperty(_transferObserver, @selector(setDelegate:), nil);
		TSAirDropVoidCall(_transferObserver, @selector(invalidate));
		_transferObserver = nil;
	}
}

- (void)cancelAndTearDownActiveTransferIfBackgrounded
{
	if(_activeTransfer && !_activeTransferValidating && !_activeTransferDidDismissForInstall)
	{
		if(_activeTransferIdentifier)
		{
			[_handledTransferIdentifiers addObject:_activeTransferIdentifier];
		}
		[self triggerCancelOnTransfer:_activeTransfer];
	}

	[self stopProgressObservation];

	if(_receiveModal)
	{
		TSAirDropReceiveViewController *modal = _receiveModal;
		_receiveModal = nil;
		if(modal.presentingViewController)
		{
			[modal dismissViewControllerAnimated:NO completion:nil];
		}
	}

	[self resetActiveTransferTracking];
}

- (void)cleanupStaleStagingFilesIfIdle
{
	if(self.hasActiveTransfer) return;
	NSURL *root = [[self class] stagingDirectoryRoot];
	if(!root) return;
	[[NSFileManager defaultManager] removeItemAtURL:root error:nil];
}

#pragma mark - SFAirDropDiscoveryControllerDelegate

- (void)discoveryControllerSettingsDidChange:(id)controller
{
	(void)controller;
	dispatch_async(dispatch_get_main_queue(), ^{
		if(!self->_active)
		{
			self->_discoverable = NO;
			return;
		}
		if(self->_discoveryController)
		{
			NSInteger mode = TSAirDropIntegerProperty(self->_discoveryController, @selector(discoverableMode));
			self->_discoverable = (mode != TSAirDropDiscoverableModeValueOff);
			[self recordLifecycleEvent:@"discoverySettingsDidChange mode=%ld (%@) visible=%d",
				(long)mode, TSAirDropDiscoverableModeName(mode), TSAirDropBoolProperty(self->_discoveryController, @selector(isVisible))];
		}
	});
}

- (void)discoveryControllerVisibilityDidChange:(id)controller
{
	[self discoveryControllerSettingsDidChange:controller];
}

#pragma mark - SFAirDropTransferObserverDelegate

- (void)updatedTransfer:(id)transfer
{
	if(!transfer) return;
	// Synchronously snapshot fields before Sharing mutates `transfer` on subsequent XPC events.
	NSDictionary *captured = [self captureSnapshotDictionaryFromTransfer:transfer];
	NSString *identifier = captured[@"identifier"];
	NSInteger st = [captured[@"state"] integerValue];
	NSInteger ur = [captured[@"userResponse"] integerValue];
	NSInteger fr = [captured[@"failureReason"] integerValue];
	NSArray *urls = captured[@"completedURLs"];
	NSError *err = captured[@"error"];
	[self recordTransferEvent:@"updatedTransfer id=%@ state=%ld(%@) resp=%ld(%@) reason=%ld(%@) bytes=%lld/%lld urls=%lu err=%@",
		identifier,
		(long)st, TSAirDropStateName(st),
		(long)ur, TSAirDropUserResponseName(ur),
		(long)fr, TSAirDropFailureReasonName(fr),
		[captured[@"completedBytes"] longLongValue],
		[captured[@"totalBytes"] longLongValue],
		(unsigned long)urls.count,
		TSAirDropFormatErrorRecursive(err, 0)];

	dispatch_async(dispatch_get_main_queue(), ^{
		[self handleUpdatedTransferOnMainQueue:transfer captured:captured];
	});
}

- (void)removedTransfer:(id)transfer
{
	if(!transfer) return;
	NSString *identifier = [self safeString:TSAirDropObjectProperty(transfer, @selector(identifier))];
	NSInteger st = TSAirDropIntegerProperty(transfer, @selector(transferState));
	NSInteger fr = TSAirDropIntegerProperty(transfer, @selector(failureReason));
	[self recordTransferEvent:@"removedTransfer id=%@ state=%ld(%@) reason=%ld(%@)",
		identifier ?: @"nil", (long)st, TSAirDropStateName(st), (long)fr, TSAirDropFailureReasonName(fr)];
	dispatch_async(dispatch_get_main_queue(), ^{
		if(identifier && [self->_activeTransferIdentifier isEqualToString:identifier])
		{
			[self stopProgressObservation];
			if(!self->_activeTransferValidating && !self->_activeTransferDidDismissForInstall && !self->_receiveModal.diagnosticReport.length)
			{
				[self dismissModalAndReset];
			}
		}
	});
}

#pragma mark - Transfer Handling State Machine

- (void)handleUpdatedTransferOnMainQueue:(id)transfer captured:(NSDictionary *)captured
{
	NSString *identifier = captured[@"identifier"];
	if(!identifier.length) return;
	if([_handledTransferIdentifiers containsObject:identifier]) return;

	if(!_active)
	{
		// Reject incoming requests if TrollStore is no longer active in the foreground.
		[_handledTransferIdentifiers addObject:identifier];
		[self recordTransferEvent:@"Rejected id=%@ because TrollStore is inactive", identifier];
		[self triggerCancelOnTransfer:transfer];
		return;
	}

	NSInteger state = [captured[@"state"] integerValue];
	NSInteger userResponse = [captured[@"userResponse"] integerValue];
	NSInteger failureReason = [captured[@"failureReason"] integerValue];
	BOOL canAutoAccept = [captured[@"canAutoAccept"] boolValue];
	BOOL didAutoAccept = [captured[@"didAutoAccept"] boolValue];
	BOOL senderIsMe = [captured[@"senderIsMe"] boolValue];
	BOOL isJustFiles = [captured[@"isJustFiles"] boolValue];
	NSArray *rawFiles = captured[@"rawFiles"];
	NSString *contentsTitle = captured[@"contentsTitle"];
	NSArray<NSURL *> *completedURLs = captured[@"completedURLs"];
	NSProgress *progress = captured[@"progress"];
	NSError *transferError = captured[@"error"];

	// Fall back to live property if an updated completedURL landed synchronously before dispatch ran.
	if(completedURLs.count == 0)
	{
		NSArray<NSURL *> *liveURLs = TSAirDropObjectProperty(transfer, @selector(completedURLs));
		if(liveURLs.count > 0) completedURLs = liveURLs;
	}

	// Ignore stale already-terminated transfers we never started tracking.
	if(![_activeTransferIdentifier isEqualToString:identifier] &&
	   (state == TSAirDropTransferStateValueSenderCancelled ||
	    state == TSAirDropTransferStateValueTerminated ||
	    state == TSAirDropTransferStateValueFailed))
	{
		[_handledTransferIdentifiers addObject:identifier];
		return;
	}

	// Only track one incoming/active transfer or installation at a time.
	if(_activeTransferIdentifier && ![_activeTransferIdentifier isEqualToString:identifier])
	{
		[_handledTransferIdentifiers addObject:identifier];
		[self triggerCancelOnTransfer:transfer];
		return;
	}
	if(_handlingInstall && ![_activeTransferIdentifier isEqualToString:identifier])
	{
		[_handledTransferIdentifiers addObject:identifier];
		[self triggerCancelOnTransfer:transfer];
		return;
	}

	// Validate package type & single-file requirement.
	NSError *typeError = nil;
	NSString *validatedName = [[self class] validatedSinglePackageFileNameFromRawFiles:rawFiles
	                                                                      contentsTitle:contentsTitle
	                                                                      completedURLs:completedURLs
	                                                                        isJustFiles:isJustFiles
	                                                                              error:&typeError];
	if(!validatedName)
	{
		[_handledTransferIdentifiers addObject:identifier];
		[self recordTransferEvent:@"Unsupported package rejected id=%@ err=%@", identifier, TSAirDropFormatErrorRecursive(typeError, 0)];
		[self triggerCancelOnTransfer:transfer];
		[self presentUnsupportedAlertOnceForIdentifier:identifier message:typeError.localizedDescription ?: @"TrollStore only accepts .ipa and .tipa files via AirDrop."];
		if([_activeTransferIdentifier isEqualToString:identifier])
		{
			[self dismissModalAndReset];
		}
		return;
	}

	NSString *senderDisplayName = captured[@"senderDisplay"];

	// Initialize tracking if new transfer.
	if(!_activeTransferIdentifier)
	{
		[self resetTransferDiagnosticLogForNewTransfer:identifier];
		if(progress && progress.totalUnitCount > 0)
		{
			NSURL *stagingRoot = [[self class] stagingDirectoryRoot];
			NSError *spaceError = nil;
			if(stagingRoot && ![[self class] hasSufficientDiskSpaceForExpectedBytes:progress.totalUnitCount atDirectoryPath:stagingRoot.path error:&spaceError])
			{
				[_handledTransferIdentifiers addObject:identifier];
				[self triggerCancelOnTransfer:transfer];
				[self presentUnsupportedAlertOnceForIdentifier:identifier message:spaceError.localizedDescription ?: @"Not enough free storage space for this package."];
				return;
			}
		}

		_activeTransferIdentifier = identifier;
		_activeTransfer = transfer;
		_activeFileName = validatedName;
		_activeSenderName = senderDisplayName;
		_activeTransferAccepted = (userResponse == TSAirDropUserResponseValueAccepted) || canAutoAccept || didAutoAccept;
		_lastKnownCompletedBytes = 0;
		_lastKnownTotalBytes = 0;
		_lastLoggedProgressBucket = -1;
		_lastSampleBytes = 0;
		_lastSampleTime = 0;
		_smoothedBytesPerSecond = 0;
		[self recordTransferEvent:@"Tracking started file=%@ sender=%@ canAuto=%d didAuto=%d senderIsMe=%d actions=%@",
			validatedName, senderDisplayName ?: @"unknown", canAutoAccept, didAutoAccept, senderIsMe, captured[@"possibleActionsDesc"]];
	}
	else
	{
		_activeTransfer = transfer;
		if(validatedName.length) _activeFileName = validatedName;
		if(senderDisplayName.length) _activeSenderName = senderDisplayName;
		if(userResponse == TSAirDropUserResponseValueAccepted || didAutoAccept)
		{
			_activeTransferAccepted = YES;
		}
	}

	@synchronized(_diagnosticLock)
	{
		_lastTransferSnapshot = captured;
	}

	if(progress)
	{
		if(progress.totalUnitCount > 0) _lastKnownTotalBytes = progress.totalUnitCount;
		if(progress.completedUnitCount > _lastKnownCompletedBytes) _lastKnownCompletedBytes = progress.completedUnitCount;
		if(_observedProgress != progress)
		{
			[self startProgressObservationForProgress:progress];
		}
	}

	// Check completed files FIRST:
	// On tvOS 16.5 sharingd, SDAirDropTransferManager synchronously advances transferState from
	// Completed (4) -> ActionsStarted (5) before notifying XPC observers. For senderIsMe IPA transfers,
	// SDAirDropHandlerIPA also tries IXAppInstallCoordinator in-daemon during ActionsStarted (5), which
	// subsequently fails with state=8 / failureReason=3 (ActionsFailed) and error=nil even though
	// completedURLs has already been written. Handle Completed (4), ActionsStarted (5), ReadyForOpen (6),
	// or a completed non-empty package before failing on ActionsFailed (3).
	BOOL isCompletedState = (state == TSAirDropTransferStateValueCompleted ||
	                         state == TSAirDropTransferStateValueActionsStarted ||
	                         state == TSAirDropTransferStateValueReadyForOpen);
	BOOL isRecoverablePostTransferHandlerFailure = (state == TSAirDropTransferStateValueFailed &&
	                                                failureReason == TSAirDropFailureReasonValueActionsFailed &&
	                                                transferError == nil &&
	                                                completedURLs.count > 0 &&
	                                                [[self class] completedFileExistsAndNonEmptyAtURL:completedURLs.firstObject]);
	if((isCompletedState && completedURLs.count > 0) || isRecoverablePostTransferHandlerFailure)
	{
		if(!_activeTransferValidating && !_activeTransferDidDismissForInstall)
		{
			[_handledTransferIdentifiers addObject:identifier];
			[self recordTransferEvent:@"Completed file handoff triggered at state=%ld(%@) reason=%ld(%@) url=%@",
				(long)state, TSAirDropStateName(state),
				(long)failureReason, TSAirDropFailureReasonName(failureReason),
				completedURLs.firstObject.path ?: @"?"];
			[self completeTransferWithURL:completedURLs.firstObject progress:progress];
		}
		return;
	}

	// Terminal cancellation / failure states from sharingd
	if(state == TSAirDropTransferStateValueSenderCancelled)
	{
		[_handledTransferIdentifiers addObject:identifier];
		[self stopProgressObservation];
		NSString *msg = @"The sender cancelled the AirDrop transfer.";
		if(transferError)
		{
			msg = [NSString stringWithFormat:@"Cancelled: %@ (%@ %ld)",
				transferError.localizedDescription ?: @"Sender cancelled", transferError.domain ?: @"?", (long)transferError.code];
		}
		[self showModalFailureWithTitle:@"Transfer Cancelled"
		                        message:msg
		                       callSite:@"handleUpdatedTransferOnMainQueue:SenderCancelled"
		                   transferInfo:captured];
		return;
	}

	if(state == TSAirDropTransferStateValueFailed || transferError != nil)
	{
		[_handledTransferIdentifiers addObject:identifier];
		[self stopProgressObservation];
		NSString *msg = nil;
		if(transferError)
		{
			NSError *underlying = transferError.userInfo[NSUnderlyingErrorKey];
			if([underlying isKindOfClass:[NSError class]])
			{
				msg = [NSString stringWithFormat:@"%@ (%@ %ld · underlying %@ %ld: %@)",
					transferError.localizedDescription ?: @"AirDrop error",
					transferError.domain ?: @"?", (long)transferError.code,
					underlying.domain ?: @"?", (long)underlying.code,
					underlying.localizedDescription ?: @""];
			}
			else
			{
				msg = [NSString stringWithFormat:@"%@ (%@ %ld)",
					transferError.localizedDescription ?: @"AirDrop error",
					transferError.domain ?: @"?", (long)transferError.code];
			}
		}
		else
		{
			msg = [NSString stringWithFormat:@"AirDrop failed (%@ · state=%ld %@ · no NSError)",
				TSAirDropFailureReasonName(failureReason), (long)state, TSAirDropStateName(state)];
		}
		[self showModalFailureWithTitle:@"Transfer Failed"
		                        message:msg
		                       callSite:@"handleUpdatedTransferOnMainQueue:TransferFailed"
		                   transferInfo:captured];
		return;
	}

	if(state == TSAirDropTransferStateValueTerminated)
	{
		[_handledTransferIdentifiers addObject:identifier];
		[self stopProgressObservation];
		[self recordTransferEvent:@"Terminated received validating=%d dismissed=%d", _activeTransferValidating, _activeTransferDidDismissForInstall];
		if(!_activeTransferValidating && !_activeTransferDidDismissForInstall && !_receiveModal.diagnosticReport.length)
		{
			[self dismissModalAndReset];
		}
		return;
	}

	// Present authorization or active transfer modal
	if(state == TSAirDropTransferStateValueCreated && !_activeTransferAccepted && userResponse == TSAirDropUserResponseValueNone)
	{
		[self ensureModalPresentedWithState:TSAirDropReceiveUIStateAwaitingAuthorization transfer:transfer progress:progress];
	}
	else if(state == TSAirDropTransferStateValueTransferring ||
	        state == TSAirDropTransferStateValueActionsStarted ||
	        _activeTransferAccepted)
	{
		TSAirDropReceiveUIState uiState = (state == TSAirDropTransferStateValueTransferring || state == TSAirDropTransferStateValueActionsStarted)
			? TSAirDropReceiveUIStateReceiving
			: TSAirDropReceiveUIStateWaitingForTransfer;
		[self ensureModalPresentedWithState:uiState transfer:transfer progress:progress];
	}
}

- (void)ensureModalPresentedWithState:(TSAirDropReceiveUIState)uiState transfer:(id)transfer progress:(nullable NSProgress *)progress
{
	TSAirDropReceiveSnapshot *snapshot = [self buildSnapshotWithState:uiState progress:progress detail:nil];
	if(!_receiveModal)
	{
		TSAirDropReceiveViewController *modal = [[TSAirDropReceiveViewController alloc] initWithSnapshot:snapshot];
		_receiveModal = modal;

		__weak typeof(self) weakSelf = self;
		__weak typeof(transfer) weakTransfer = transfer;
		modal.onAccept = ^{
			TSAirDropReceiver *strongSelf = weakSelf;
			id strongTransfer = weakTransfer ?: strongSelf->_activeTransfer;
			if(!strongSelf || !strongTransfer) return;

			NSProgress *curProg = TSAirDropObjectProperty(strongTransfer, @selector(transferProgress));
			if(curProg && curProg.totalUnitCount > 0)
			{
				NSURL *root = [[strongSelf class] stagingDirectoryRoot];
				NSError *spaceErr = nil;
				if(root && ![[strongSelf class] hasSufficientDiskSpaceForExpectedBytes:curProg.totalUnitCount atDirectoryPath:root.path error:&spaceErr])
				{
					[strongSelf triggerCancelOnTransfer:strongTransfer];
					[strongSelf showModalFailureWithTitle:@"Insufficient Storage"
					                              message:spaceErr.localizedDescription ?: @"Not enough free storage space for this package."
					                             callSite:@"ensureModalPresented:onAccept:InsufficientStorage"
					                         transferInfo:nil];
					return;
				}
			}

			strongSelf->_activeTransferAccepted = YES;
			[strongSelf recordTransferEvent:@"User tapped Accept id=%@", strongSelf->_activeTransferIdentifier ?: @"?"];
			[strongSelf triggerAcceptOnTransfer:strongTransfer];
			TSAirDropReceiveSnapshot *waitSnap = [strongSelf buildSnapshotWithState:TSAirDropReceiveUIStateWaitingForTransfer progress:curProg detail:@"Waiting for transfer…"];
			[strongSelf->_receiveModal updateWithSnapshot:waitSnap];
		};

		modal.onDeclineOrCancel = ^{
			TSAirDropReceiver *strongSelf = weakSelf;
			if(!strongSelf) return;
			[strongSelf recordTransferEvent:@"User tapped Decline/Cancel id=%@", strongSelf->_activeTransferIdentifier ?: @"?"];
			if(strongSelf->_activeTransferIdentifier)
			{
				[strongSelf->_handledTransferIdentifiers addObject:strongSelf->_activeTransferIdentifier];
			}
			id strongTransfer = weakTransfer ?: strongSelf->_activeTransfer;
			if(strongTransfer)
			{
				[strongSelf triggerCancelOnTransfer:strongTransfer];
			}
			[strongSelf dismissModalAndReset];
		};

		modal.onClose = ^{
			[weakSelf dismissModalAndReset];
		};

		UIViewController *hostVC = [self topPresentableViewController];
		if(hostVC)
		{
			[hostVC presentViewController:modal animated:YES completion:nil];
		}
		else
		{
			_receiveModal = nil;
		}
	}
	else
	{
		[_receiveModal updateWithSnapshot:snapshot];
	}
}

- (void)showModalFailureWithTitle:(NSString *)title
                          message:(NSString *)message
                         callSite:(NSString *)callSite
                     transferInfo:(nullable NSDictionary *)info
{
	[self resetSpeedTracking];
	[self recordTransferEvent:@"Displaying failure modal site=%@ title=\"%@\" msg=\"%@\"", callSite ?: @"?", title ?: @"?", message ?: @"?"];
	NSString *report = [self buildDiagnosticReportForCallSite:callSite
	                                            failureTitle:title
	                                          failureMessage:message
	                                            transferInfo:info];
	if(!_receiveModal)
	{
		[self ensureModalPresentedWithState:TSAirDropReceiveUIStateFailed transfer:_activeTransfer progress:_observedProgress];
	}
	[_receiveModal showFailureWithMessage:message title:title diagnosticReport:report];
	if(_activeTransferIdentifier)
	{
		_activeTransferIdentifier = nil;
		_activeTransfer = nil;
	}
}

- (void)dismissModalAndReset
{
	[self stopProgressObservation];
	TSAirDropReceiveViewController *modal = _receiveModal;
	_receiveModal = nil;
	[self resetActiveTransferTracking];
	if(modal.presentingViewController)
	{
		[modal dismissViewControllerAnimated:YES completion:nil];
	}
}

- (void)resetActiveTransferTracking
{
	_activeTransferIdentifier = nil;
	_activeTransfer = nil;
	_activeFileName = nil;
	_activeSenderName = nil;
	_activeTransferAccepted = NO;
	_activeTransferValidating = NO;
	_activeTransferDidDismissForInstall = NO;
	_lastKnownCompletedBytes = 0;
	_lastKnownTotalBytes = 0;
	_lastLoggedProgressBucket = -1;
	[self resetSpeedTracking];
}

- (void)resetSpeedTracking
{
	_lastSampleBytes = 0;
	_lastSampleTime = 0;
	_smoothedBytesPerSecond = 0;
}

#pragma mark - Progress KVO

- (void)startProgressObservationForProgress:(NSProgress *)progress
{
	if(_observedProgress == progress) return;
	[self stopProgressObservation];
	_observedProgress = progress;
	[_observedProgress addObserver:self forKeyPath:@"completedUnitCount" options:NSKeyValueObservingOptionNew context:TSAirDropProgressKVOContext];
	[_observedProgress addObserver:self forKeyPath:@"totalUnitCount" options:NSKeyValueObservingOptionNew context:TSAirDropProgressKVOContext];
}

- (void)stopProgressObservation
{
	if(!_observedProgress) return;
	@try {
		[_observedProgress removeObserver:self forKeyPath:@"completedUnitCount" context:TSAirDropProgressKVOContext];
		[_observedProgress removeObserver:self forKeyPath:@"totalUnitCount" context:TSAirDropProgressKVOContext];
	} @catch(NSException *exception) {
		(void)exception;
	}
	_observedProgress = nil;
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey,id> *)change context:(void *)context
{
	if(context != TSAirDropProgressKVOContext)
	{
		[super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
		return;
	}

	dispatch_async(dispatch_get_main_queue(), ^{
		if(!self->_observedProgress || object != self->_observedProgress) return;
		int64_t comp = self->_observedProgress.completedUnitCount;
		int64_t tot = self->_observedProgress.totalUnitCount;
		if(tot > 0) self->_lastKnownTotalBytes = tot;
		if(comp > self->_lastKnownCompletedBytes) self->_lastKnownCompletedBytes = comp;
		int64_t bucket = (tot > 0 && comp > 0) ? ((comp * 4) / tot) : (comp > 0 ? 0 : -1);
		if(bucket > self->_lastLoggedProgressBucket)
		{
			self->_lastLoggedProgressBucket = bucket;
			[self recordTransferEvent:@"Progress KVO %lld / %lld", comp, tot];
		}
		if(!self->_receiveModal || self->_activeTransferValidating || self->_activeTransferDidDismissForInstall) return;
		TSAirDropReceiveUIState st = (comp > 0 || self->_activeTransferAccepted)
			? TSAirDropReceiveUIStateReceiving
			: TSAirDropReceiveUIStateAwaitingAuthorization;
		TSAirDropReceiveSnapshot *snap = [self buildSnapshotWithState:st progress:self->_observedProgress detail:nil];
		[self->_receiveModal updateWithSnapshot:snap];
	});
}

- (TSAirDropReceiveSnapshot *)buildSnapshotWithState:(TSAirDropReceiveUIState)state
                                            progress:(nullable NSProgress *)progress
                                              detail:(nullable NSString *)detail
{
	TSAirDropReceiveSnapshot *snap = [TSAirDropReceiveSnapshot new];
	snap.state = state;
	snap.fileName = _activeFileName ?: @"Package.ipa";
	snap.senderName = _activeSenderName;
	snap.statusDetail = detail;

	int64_t total = progress ? progress.totalUnitCount : _lastKnownTotalBytes;
	if(total <= 0 && _lastKnownTotalBytes > 0) total = _lastKnownTotalBytes;
	int64_t completed = progress ? MAX(0, progress.completedUnitCount) : _lastKnownCompletedBytes;
	if(completed <= 0 && _lastKnownCompletedBytes > 0) completed = _lastKnownCompletedBytes;
	snap.totalBytes = total > 0 ? total : -1;
	snap.bytesReceived = completed;

	if(state == TSAirDropReceiveUIStateReceiving && progress && completed > 0)
	{
		NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
		if(_lastSampleTime > 0 && completed > _lastSampleBytes)
		{
			NSTimeInterval dt = now - _lastSampleTime;
			if(dt >= 0.05)
			{
				double instant = (double)(completed - _lastSampleBytes) / dt;
				_smoothedBytesPerSecond = (_smoothedBytesPerSecond > 1.0)
					? (_smoothedBytesPerSecond * 0.65 + instant * 0.35)
					: instant;
				_lastSampleBytes = completed;
				_lastSampleTime = now;
			}
		}
		else if(_lastSampleTime <= 0)
		{
			_lastSampleBytes = completed;
			_lastSampleTime = now;
		}
		snap.bytesPerSecond = _smoothedBytesPerSecond;
	}
	else
	{
		snap.bytesPerSecond = 0;
	}

	return snap;
}

#pragma mark - Completion, Staging, Validation & Install Handoff

- (void)completeTransferWithURL:(NSURL *)completedURL progress:(nullable NSProgress *)progress
{
	_activeTransferValidating = YES;
	[self stopProgressObservation];

	if(_receiveModal)
	{
		TSAirDropReceiveSnapshot *validatingSnap = [self buildSnapshotWithState:TSAirDropReceiveUIStateValidating progress:progress detail:@"Validating package…"];
		[_receiveModal updateWithSnapshot:validatingSnap];
	}

	NSString *preferredName = _activeFileName ?: completedURL.lastPathComponent;
	dispatch_async(_workQueue, ^{
		NSError *stageError = nil;
		NSString *safeName = [[self class] sanitizedFileNameFromName:preferredName fallbackExtension:completedURL.pathExtension];
		NSURL *destinationURL = [[self class] prepareStagingFileURLForFileName:safeName error:&stageError];
		BOOL ok = NO;
		if(destinationURL)
		{
			ok = [[self class] validateAndStageCompletedPackageAtURL:completedURL
			                                         destinationURL:destinationURL
			                                 cleanupSourceContainer:YES
			                                                  error:&stageError];
		}

		dispatch_async(dispatch_get_main_queue(), ^{
			if(!ok || !destinationURL)
			{
				self->_activeTransferValidating = NO;
				if(destinationURL)
				{
					[[NSFileManager defaultManager] removeItemAtURL:destinationURL.URLByDeletingLastPathComponent error:nil];
				}
				[self recordTransferEvent:@"Validation/staging failed: %@", TSAirDropFormatErrorRecursive(stageError, 0)];
				[self showModalFailureWithTitle:@"Invalid Package"
				                        message:stageError.localizedDescription ?: @"The received AirDrop file is not a valid IPA or TIPA archive."
				                       callSite:@"completeTransferWithURL:ValidationFailed"
				                   transferInfo:nil];
				return;
			}

			if(self->_receiveModal)
			{
				TSAirDropReceiveSnapshot *doneSnap = [self buildSnapshotWithState:TSAirDropReceiveUIStateCompleted progress:progress detail:@"Opening installer…"];
				[self->_receiveModal updateWithSnapshot:doneSnap];
			}

			self->_activeTransferDidDismissForInstall = YES;
			self->_handlingInstall = YES;

			NSString *stagedPath = destinationURL.path;
			NSURL *stagedDirURL = destinationURL.URLByDeletingLastPathComponent;

			TSAirDropReceiveViewController *modal = self->_receiveModal;
			self->_receiveModal = nil;
			[self resetActiveTransferTracking];

			void (^handoff)(void) = ^{
				dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
					[TSInstallationController presentInstallationAlertIfEnabledForFile:stagedPath isRemoteInstall:NO completion:^(BOOL success, NSError *installError) {
						[[NSFileManager defaultManager] removeItemAtURL:stagedDirURL error:nil];
						dispatch_async(dispatch_get_main_queue(), ^{
							self->_handlingInstall = NO;
							(void)success;
							(void)installError;
						});
					}];
				});
			};

			if(modal.presentingViewController)
			{
				[modal dismissViewControllerAnimated:YES completion:handoff];
			}
			else
			{
				handoff();
			}
		});
	});
}

#pragma mark - Transfer Action Helpers

- (void)triggerAcceptOnTransfer:(id)transfer
{
	NSArray *possibleActions = TSAirDropObjectProperty(transfer, @selector(possibleActions));
	id acceptAction = possibleActions.firstObject;
	if(acceptAction)
	{
		[self recordTransferEvent:@"triggerAcceptOnTransfer count=%lu triggering=%@",
			(unsigned long)possibleActions.count, [self describeAction:acceptAction]];
		TSAirDropVoidCall(acceptAction, @selector(triggerAction));
	}
	else
	{
		[self recordTransferEvent:@"WARN triggerAcceptOnTransfer: possibleActions empty (state=%ld resp=%ld)",
			(long)TSAirDropIntegerProperty(transfer, @selector(transferState)),
			(long)TSAirDropIntegerProperty(transfer, @selector(userResponse))];
	}
}

- (void)triggerCancelOnTransfer:(id)transfer
{
	id cancelAction = TSAirDropObjectProperty(transfer, @selector(cancelAction));
	if(cancelAction)
	{
		[self recordTransferEvent:@"triggerCancelOnTransfer triggering=%@", [self describeAction:cancelAction]];
		TSAirDropVoidCall(cancelAction, @selector(triggerAction));
	}
	else
	{
		[self recordTransferEvent:@"triggerCancelOnTransfer: cancelAction=nil"];
	}
}

#pragma mark - UI Presentation Helpers

- (UIViewController *)topPresentableViewController
{
	UIViewController *vc = TSPresentationDelegate.presentationViewController;
	if(!vc) return nil;
	while(vc.presentedViewController && !vc.presentedViewController.isBeingDismissed)
	{
		vc = vc.presentedViewController;
	}
	return vc;
}

- (void)presentUnsupportedAlertOnceForIdentifier:(NSString *)identifier message:(NSString *)message
{
	if(identifier.length)
	{
		if([_rejectedNoticeIdentifiers containsObject:identifier]) return;
		[_rejectedNoticeIdentifiers addObject:identifier];
	}
	UIViewController *hostVC = [self topPresentableViewController];
	if(!hostVC) return;

	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"AirDrop Rejected" message:message preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
	[hostVC presentViewController:alert animated:YES completion:nil];
}

- (NSString *)displaySenderNameFromMetaData:(id)metaData
{
	NSString *computerName = [self safeString:TSAirDropObjectProperty(metaData, @selector(senderComputerName))];
	NSString *compositeName = [self safeString:TSAirDropObjectProperty(metaData, @selector(senderCompositeName))];
	NSString *firstName = [self safeString:TSAirDropObjectProperty(metaData, @selector(senderFirstName))];

	if(compositeName.length && computerName.length && ![compositeName isEqualToString:computerName])
	{
		return [NSString stringWithFormat:@"%@ (%@)", compositeName, computerName];
	}
	if(computerName.length) return computerName;
	if(compositeName.length) return compositeName;
	if(firstName.length) return firstName;
	return nil;
}

- (NSString *)safeString:(id)value
{
	return [value isKindOfClass:[NSString class]] ? (NSString *)value : nil;
}

#pragma mark - Pure Validation & Staging Helpers

+ (BOOL)isSupportedPackageFileName:(nullable NSString *)fileName
{
	if(![fileName isKindOfClass:[NSString class]] || fileName.length == 0) return NO;
	NSString *ext = fileName.pathExtension.lowercaseString;
	return [ext isEqualToString:@"ipa"] || [ext isEqualToString:@"tipa"];
}

+ (NSString *)sanitizedFileNameFromName:(nullable NSString *)rawName fallbackExtension:(nullable NSString *)fallbackExt
{
	NSString *ext = rawName.pathExtension.lowercaseString;
	if(![ext isEqualToString:@"ipa"] && ![ext isEqualToString:@"tipa"])
	{
		NSString *fb = fallbackExt.lowercaseString;
		ext = ([fb isEqualToString:@"ipa"] || [fb isEqualToString:@"tipa"]) ? fb : @"ipa";
	}

	NSString *base = [[rawName lastPathComponent] stringByDeletingPathExtension] ?: @"";
	NSMutableCharacterSet *invalidSet = [NSMutableCharacterSet characterSetWithCharactersInString:@"/\\:"];
	[invalidSet formUnionWithCharacterSet:NSCharacterSet.controlCharacterSet];
	NSArray *parts = [base componentsSeparatedByCharactersInSet:invalidSet];
	base = [[parts componentsJoinedByString:@"_"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
	while([base hasPrefix:@"."])
	{
		base = [base substringFromIndex:1];
	}
	if(!base.length || [base isEqualToString:@".."])
	{
		base = @"Package";
	}
	if(base.length > 180)
	{
		base = [base substringToIndex:180];
	}
	return [NSString stringWithFormat:@"%@.%@", base, ext];
}

+ (BOOL)hasSufficientDiskSpaceForExpectedBytes:(int64_t)expectedBytes atDirectoryPath:(NSString *)dirPath error:(NSError **)error
{
	if(expectedBytes <= 0 || !dirPath.length) return YES;
	NSError *attrError = nil;
	NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfFileSystemForPath:dirPath error:&attrError];
	NSNumber *freeSizeNum = attrs[NSFileSystemFreeSize];
	if(!freeSizeNum) return YES;

	int64_t freeBytes = freeSizeNum.longLongValue;
	int64_t requiredBytes = (expectedBytes > (INT64_MAX - TSAirDropMinimumHeadroomBytes))
		? INT64_MAX
		: (expectedBytes + TSAirDropMinimumHeadroomBytes);
	if(freeBytes < requiredBytes)
	{
		if(error)
		{
			NSString *needStr = [NSByteCountFormatter stringFromByteCount:requiredBytes countStyle:NSByteCountFormatterCountStyleFile];
			NSString *freeStr = [NSByteCountFormatter stringFromByteCount:freeBytes countStyle:NSByteCountFormatterCountStyleFile];
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:101 userInfo:@{
				NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Insufficient storage space (%@ free, %@ required).", freeStr, needStr]
			}];
		}
		return NO;
	}
	return YES;
}

+ (nullable NSString *)validatedSinglePackageFileNameFromRawFiles:(nullable NSArray *)rawFiles
                                                    contentsTitle:(nullable NSString *)contentsTitle
                                                    completedURLs:(nullable NSArray<NSURL *> *)completedURLs
                                                      isJustFiles:(BOOL)isJustFiles
                                                            error:(NSError **)error
{
	if(completedURLs.count > 1 || rawFiles.count > 1)
	{
		if(error)
		{
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:102 userInfo:@{
				NSLocalizedDescriptionKey: @"Multiple files were sent. Please AirDrop a single .ipa or .tipa file at a time."
			}];
		}
		return nil;
	}

	if(!isJustFiles && completedURLs.count == 0 && rawFiles.count == 0)
	{
		if(error)
		{
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:103 userInfo:@{
				NSLocalizedDescriptionKey: @"Only .ipa and .tipa files are supported via AirDrop."
			}];
		}
		return nil;
	}

	if(rawFiles.count == 1 && [rawFiles.firstObject isKindOfClass:[NSDictionary class]])
	{
		NSDictionary *entry = rawFiles.firstObject;
		if([entry[@"FileIsDirectory"] boolValue])
		{
			if(error)
			{
				*error = [NSError errorWithDomain:TSAirDropErrorDomain code:104 userInfo:@{
					NSLocalizedDescriptionKey: @"Folders cannot be installed. Please send an .ipa or .tipa archive."
				}];
			}
			return nil;
		}
		NSString *name = [entry[@"FileName"] isKindOfClass:[NSString class]] ? entry[@"FileName"] : nil;
		if(!name.length && [entry[@"FileBomPath"] isKindOfClass:[NSString class]])
		{
			name = [entry[@"FileBomPath"] lastPathComponent];
		}
		if([self isSupportedPackageFileName:name])
		{
			return name;
		}
		if(error)
		{
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:105 userInfo:@{
				NSLocalizedDescriptionKey: [NSString stringWithFormat:@"\"%@\" is not an .ipa or .tipa file.", name.length ? name : @"This item"]
			}];
		}
		return nil;
	}

	NSURL *completedURL = completedURLs.firstObject;
	if(completedURL && [completedURL isKindOfClass:[NSURL class]])
	{
		NSString *name = completedURL.lastPathComponent;
		if([self isSupportedPackageFileName:name]) return name;
		if(error)
		{
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:105 userInfo:@{
				NSLocalizedDescriptionKey: [NSString stringWithFormat:@"\"%@\" is not an .ipa or .tipa file.", name.length ? name : @"This item"]
			}];
		}
		return nil;
	}

	if([self isSupportedPackageFileName:contentsTitle])
	{
		return contentsTitle;
	}

	if(error)
	{
		*error = [NSError errorWithDomain:TSAirDropErrorDomain code:105 userInfo:@{
			NSLocalizedDescriptionKey: @"Only .ipa and .tipa files are supported via AirDrop."
		}];
	}
	return nil;
}

+ (nullable NSURL *)stagingDirectoryRoot
{
	NSString *base = NSTemporaryDirectory();
	if(!base.length) return nil;
	return [NSURL fileURLWithPath:[base stringByAppendingPathComponent:@"AirDrop"] isDirectory:YES];
}

+ (nullable NSURL *)prepareStagingFileURLForFileName:(NSString *)fileName error:(NSError **)error
{
	NSURL *root = [self stagingDirectoryRoot];
	if(!root) return nil;
	NSURL *sessionDir = [root URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
	if(![[NSFileManager defaultManager] createDirectoryAtURL:sessionDir withIntermediateDirectories:YES attributes:nil error:error])
	{
		return nil;
	}
	NSString *safeName = [self sanitizedFileNameFromName:fileName fallbackExtension:fileName.pathExtension];
	return [sessionDir URLByAppendingPathComponent:safeName isDirectory:NO];
}

+ (BOOL)validateAndStageCompletedPackageAtURL:(NSURL *)sourceURL
                               destinationURL:(NSURL *)destinationURL
                       cleanupSourceContainer:(BOOL)cleanupSourceContainer
                                        error:(NSError **)error
{
	if(!sourceURL.isFileURL || !destinationURL.isFileURL)
	{
		if(error)
		{
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:106 userInfo:@{
				NSLocalizedDescriptionKey: @"Invalid file URL for AirDrop transfer."
			}];
		}
		return NO;
	}

	NSFileManager *fm = [NSFileManager defaultManager];
	void (^cleanupEmptySourceDir)(void) = ^{
		if(!cleanupSourceContainer) return;
		NSURL *sourceDir = sourceURL.URLByDeletingLastPathComponent;
		NSString *dirName = sourceDir.lastPathComponent;
		if(dirName.length && ![dirName isEqualToString:@"tmp"] && ![dirName isEqualToString:@"Inbox"] && ![dirName isEqualToString:@"AirDrop"])
		{
			NSArray *remaining = [fm contentsOfDirectoryAtPath:sourceDir.path error:nil];
			if(remaining && remaining.count == 0)
			{
				[fm removeItemAtURL:sourceDir error:nil];
				NSURL *sessionDir = sourceDir.URLByDeletingLastPathComponent;
				if([sessionDir.URLByDeletingLastPathComponent.lastPathComponent isEqualToString:@"com.apple.AirDrop"])
				{
					NSArray *sessionRem = [fm contentsOfDirectoryAtPath:sessionDir.path error:nil];
					if(sessionRem && sessionRem.count == 0)
					{
						[fm removeItemAtURL:sessionDir error:nil];
					}
				}
			}
		}
	};
	void (^cleanupSource)(void) = ^{
		if(!cleanupSourceContainer) return;
		[fm removeItemAtURL:sourceURL error:nil];
		cleanupEmptySourceDir();
	};

	BOOL isDir = NO;
	if(![fm fileExistsAtPath:sourceURL.path isDirectory:&isDir] || isDir)
	{
		if(error)
		{
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:107 userInfo:@{
				NSLocalizedDescriptionKey: @"The received AirDrop file is missing or is a directory."
			}];
		}
		return NO;
	}

	if(![self isSupportedPackageFileName:sourceURL.lastPathComponent] && ![self isSupportedPackageFileName:destinationURL.lastPathComponent])
	{
		cleanupSource();
		if(error)
		{
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:105 userInfo:@{
				NSLocalizedDescriptionKey: @"Only .ipa and .tipa archives can be installed."
			}];
		}
		return NO;
	}

	NSDictionary *attrs = [fm attributesOfItemAtPath:sourceURL.path error:error];
	int64_t fileSize = [attrs[NSFileSize] longLongValue];
	if(fileSize <= 0)
	{
		cleanupSource();
		if(error && !*error)
		{
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:108 userInfo:@{
				NSLocalizedDescriptionKey: @"The received AirDrop archive is empty."
			}];
		}
		return NO;
	}

	if(![TSWebDAVClient isZIPArchiveAtURL:sourceURL error:error])
	{
		cleanupSource();
		return NO;
	}

	NSURL *destParent = destinationURL.URLByDeletingLastPathComponent;
	[fm removeItemAtURL:destinationURL error:nil];

	// Prefer atomic move first (O(1) on same APFS volume for multi-GB packages) before fallback copy.
	NSError *moveError = nil;
	BOOL staged = [fm moveItemAtURL:sourceURL toURL:destinationURL error:&moveError];
	if(!staged)
	{
		if(![self hasSufficientDiskSpaceForExpectedBytes:fileSize atDirectoryPath:destParent.path error:error])
		{
			return NO;
		}
		staged = [fm copyItemAtURL:sourceURL toURL:destinationURL error:error];
		if(staged && cleanupSourceContainer)
		{
			[fm removeItemAtURL:sourceURL error:nil];
		}
	}

	if(!staged)
	{
		if(error && !*error) *error = moveError;
		return NO;
	}

	cleanupEmptySourceDir();

	// Stream-validate readable ZIP archive headers via libarchive without loading package into RAM.
	struct archive *a = archive_read_new();
	archive_read_support_format_zip(a);
	int r = archive_read_open_filename(a, destinationURL.path.fileSystemRepresentation, 10240);
	BOOL validArchive = NO;
	if(r == ARCHIVE_OK)
	{
		struct archive_entry *entry = NULL;
		int headerResult = archive_read_next_header(a, &entry);
		validArchive = (headerResult == ARCHIVE_OK && entry != NULL);
	}
	const char *errStr = !validArchive ? archive_error_string(a) : NULL;
	NSString *archiveMsg = errStr ? [NSString stringWithUTF8String:errStr] : nil;
	archive_read_free(a);

	if(!validArchive)
	{
		[fm removeItemAtURL:destinationURL error:nil];
		if(error)
		{
			*error = [NSError errorWithDomain:TSAirDropErrorDomain code:109 userInfo:@{
				NSLocalizedDescriptionKey: archiveMsg.length
					? [NSString stringWithFormat:@"Corrupt or incomplete package archive (%@).", archiveMsg]
					: @"Corrupt or incomplete package archive."
			}];
		}
		return NO;
	}

	return YES;
}

@end
