#import <UIKit/UIKit.h>
#import "TSAppInfo.h"
#import <CoreServices.h>

typedef NS_ENUM(NSInteger, TSAppsFilterMode) {
	TSAppsFilterAll = 0,
	TSAppsFilterSystem,
	TSAppsFilterUser,
	TSAppsFilterJIT
};

@interface TSAppTableViewController : UIViewController <LSApplicationWorkspaceObserverProtocol>
{
	UIImage *_placeholderIcon;
	NSArray<TSAppInfo *> *_cachedAppInfos;
	NSMutableDictionary<NSString *, UIImage *> *_cachedIcons;
	NSMutableDictionary<NSString *, NSNumber *> *_cachedSizes;
	NSString *_searchKey;
}

@property (nonatomic, copy) void (^onStatsChanged)(NSUInteger appCount, int64_t totalAppsBytes);

- (void)installFromURLTapped;
- (void)presentSearchPrompt;
- (NSUInteger)totalInstalledAppCount;
- (int64_t)totalInstalledAppsBytes;

@end
