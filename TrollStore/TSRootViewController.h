#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, TSRootTabIndex) {
	TSRootTabApps = 0,
	TSRootTabCloud = 1,
	TSRootTabSettings = 2
};

@interface TSRootViewController : UIViewController

@property (nonatomic, assign, readonly) TSRootTabIndex selectedTabIndex;

- (void)selectTabIndex:(TSRootTabIndex)index;

@end
