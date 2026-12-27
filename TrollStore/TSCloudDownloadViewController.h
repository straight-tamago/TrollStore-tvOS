#import <UIKit/UIKit.h>
#import "TSSegmentedDownloader.h"

NS_ASSUME_NONNULL_BEGIN

@interface TSCloudDownloadViewController : UIViewController

@property (nonatomic, copy, nullable) void (^onCancel)(void);
@property (nonatomic, copy, nullable) void (^onRetry)(void);
@property (nonatomic, copy, nullable) void (^onClose)(void);

- (instancetype)initWithFileName:(NSString *)fileName
                        subtitle:(NSString *)subtitle
                    expectedSize:(int64_t)expectedSize;

- (void)updateWithProgress:(TSSegmentedDownloadProgress *)progress;
- (void)showFailureWithMessage:(NSString *)message;
- (void)resetForRetryWithExpectedSize:(int64_t)expectedSize;

@end

NS_ASSUME_NONNULL_END
