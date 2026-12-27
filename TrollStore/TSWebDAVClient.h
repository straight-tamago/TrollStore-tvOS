#import <Foundation/Foundation.h>
#import "TSSegmentedDownloader.h"

extern NSString *const TSCloudErrorDomain;

typedef NS_ENUM(NSInteger, TSCloudErrorCode) {
	TSCloudErrorInvalidURL = 1,
	TSCloudErrorAuthentication = 2,
	TSCloudErrorHTTP = 3,
	TSCloudErrorWebDAV = 4,
	TSCloudErrorNotArchive = 5,
	TSCloudErrorDisallowed = 6,
	TSCloudErrorReadOnly = 7,
	TSCloudErrorTooLarge = 8
};

@interface TSWebDAVItem : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) NSURL *url;
@property (nonatomic, assign, getter=isDirectory) BOOL directory;
@property (nonatomic, assign) long long size;
@end

@interface TSWebDAVClient : NSObject

@property (nonatomic, readonly) NSURL *baseURL;
@property (nonatomic, readonly, copy) NSString *username;

+ (NSURL *)HTTPSURLFromUserString:(NSString *)text error:(NSError **)error;
+ (NSURL *)directoryURLFromURL:(NSURL *)url;
+ (BOOL)isURL:(NSURL *)url allowedForBaseURL:(NSURL *)baseURL;
+ (BOOL)isZIPArchiveAtURL:(NSURL *)url error:(NSError **)error;
+ (NSArray<TSWebDAVItem *> *)itemsFromPROPFINDXML:(NSData *)xml directoryURL:(NSURL *)directoryURL baseURL:(NSURL *)baseURL error:(NSError **)error;

- (instancetype)initWithBaseURL:(NSURL *)baseURL username:(NSString *)username passwordProvider:(NSString * (^)(void))passwordProvider;
- (void)listDirectoryAtURL:(NSURL *)directoryURL completion:(void (^)(NSArray<TSWebDAVItem *> *items, NSError *error))completion;
- (void)downloadURL:(NSURL *)fileURL toDestination:(NSURL *)destination progress:(void (^)(int64_t bytesWritten, int64_t bytesExpected, double bytesPerSecond))progress completion:(void (^)(NSError *error))completion;
- (void)downloadURL:(NSURL *)fileURL toDestination:(NSURL *)destination detailedProgress:(void (^)(TSSegmentedDownloadProgress *progress))progress completion:(void (^)(NSError *error))completion;
- (void)cancelDownload;
- (void)invalidate;

@end
