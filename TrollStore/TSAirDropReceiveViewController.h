#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, TSAirDropReceiveUIState) {
	TSAirDropReceiveUIStateAwaitingAuthorization = 0,
	TSAirDropReceiveUIStateWaitingForTransfer,
	TSAirDropReceiveUIStateReceiving,
	TSAirDropReceiveUIStateValidating,
	TSAirDropReceiveUIStateCompleted,
	TSAirDropReceiveUIStateFailed,
	TSAirDropReceiveUIStateCancelled
};

@interface TSAirDropReceiveSnapshot : NSObject
@property (nonatomic, assign) TSAirDropReceiveUIState state;
@property (nonatomic, copy) NSString *fileName;
@property (nonatomic, copy, nullable) NSString *senderName;
@property (nonatomic, assign) int64_t bytesReceived;
@property (nonatomic, assign) int64_t totalBytes;
@property (nonatomic, assign) double bytesPerSecond; // <= 0 means unavailable / unmeasured
@property (nonatomic, copy, nullable) NSString *statusDetail;
@property (nonatomic, copy, nullable) NSString *diagnosticReport;
@end

@interface TSAirDropReceiveViewController : UIViewController

@property (nonatomic, copy, nullable) void (^onAccept)(void);
@property (nonatomic, copy, nullable) void (^onDeclineOrCancel)(void);
@property (nonatomic, copy, nullable) void (^onClose)(void);
@property (nonatomic, copy, nullable) NSString *diagnosticReport;

- (instancetype)initWithSnapshot:(TSAirDropReceiveSnapshot *)snapshot;
- (void)updateWithSnapshot:(TSAirDropReceiveSnapshot *)snapshot;
- (void)showFailureWithMessage:(NSString *)message title:(nullable NSString *)title;
- (void)showFailureWithMessage:(NSString *)message title:(nullable NSString *)title diagnosticReport:(nullable NSString *)diagnosticReport;

@end

NS_ASSUME_NONNULL_END
