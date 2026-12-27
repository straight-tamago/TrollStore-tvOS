#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface TSAirDropReceiver : NSObject

+ (instancetype)sharedReceiver;

@property (nonatomic, readonly, getter=isActive) BOOL active;
@property (nonatomic, readonly, getter=isDiscoverable) BOOL discoverable;
@property (nonatomic, readonly) BOOL hasActiveTransfer;

// Foreground lifecycle hooks (call from TSSceneDelegate)
- (void)applicationDidBecomeActive;
- (void)applicationWillResignActive;
- (void)applicationDidEnterBackground;

// Clean up any leftover staged AirDrop files from previous sessions when idle
- (void)cleanupStaleStagingFilesIfIdle;

// Validation & staging helpers (also used directly by verification tests)
+ (BOOL)isSupportedPackageFileName:(nullable NSString *)fileName;
+ (NSString *)sanitizedFileNameFromName:(nullable NSString *)rawName fallbackExtension:(nullable NSString *)fallbackExt;
+ (BOOL)hasSufficientDiskSpaceForExpectedBytes:(int64_t)expectedBytes atDirectoryPath:(NSString *)dirPath error:(NSError * _Nullable * _Nullable)error;
+ (nullable NSString *)validatedSinglePackageFileNameFromRawFiles:(nullable NSArray *)rawFiles
                                                    contentsTitle:(nullable NSString *)contentsTitle
                                                    completedURLs:(nullable NSArray<NSURL *> *)completedURLs
                                                      isJustFiles:(BOOL)isJustFiles
                                                            error:(NSError * _Nullable * _Nullable)error;
+ (nullable NSURL *)prepareStagingFileURLForFileName:(NSString *)fileName error:(NSError * _Nullable * _Nullable)error;
+ (BOOL)validateAndStageCompletedPackageAtURL:(NSURL *)sourceURL
                               destinationURL:(NSURL *)destinationURL
                       cleanupSourceContainer:(BOOL)cleanupSourceContainer
                                        error:(NSError * _Nullable * _Nullable)error;

@end

@interface TSAirDropReceiver (ObserverCallbacks)
// Called by Sharing.framework's SFAirDropTransferObserverDelegate
- (void)updatedTransfer:(id)transfer;
- (void)removedTransfer:(id)transfer;
@end

NS_ASSUME_NONNULL_END
