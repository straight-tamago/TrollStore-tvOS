#import <UIKit/UIKit.h>

@interface TSSettingsListController : UIViewController
- (void)checkForUpdatesPressed;
- (void)reloadSettings;
- (NSDictionary *)collectPersistenceDiagnosticsSummary;
@end
