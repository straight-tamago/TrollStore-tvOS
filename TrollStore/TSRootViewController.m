#import "TSRootViewController.h"
#import "TSAppTableViewController.h"
#import "TSCloudViewController.h"
#import "TSSettingsListController.h"
#import "TSGlassUI.h"
#import <TSPresentationDelegate.h>

@interface TSRootViewController ()

@property (nonatomic, strong) TSGlassBackgroundView *backgroundView;
@property (nonatomic, strong) UIView *topBarView;
@property (nonatomic, strong) UIImageView *brandIconView;
@property (nonatomic, strong) UILabel *brandTitleLabel;
@property (nonatomic, strong) UILabel *brandSubtitleLabel;

@property (nonatomic, strong) UIView *tabBarContainerView;
@property (nonatomic, strong) TSGlassPillButton *appsTabButton;
@property (nonatomic, strong) TSGlassPillButton *cloudTabButton;
@property (nonatomic, strong) TSGlassPillButton *settingsTabButton;

@property (nonatomic, strong) UIView *appsRightControlsView;
@property (nonatomic, strong) TSGlassPillButton *searchButton;
@property (nonatomic, strong) TSGlassPillButton *installIPAButton;
@property (nonatomic, strong) UIView *storagePillView;
@property (nonatomic, strong) UIImageView *storageIconView;
@property (nonatomic, strong) UILabel *storageSummaryLabel;

@property (nonatomic, strong) UIView *settingsRightControlsView;
@property (nonatomic, strong) UIView *systemStatusPillView;
@property (nonatomic, strong) UILabel *systemStatusLabel;
@property (nonatomic, strong) TSGlassPillButton *checkUpdatesButton;

@property (nonatomic, strong) UIView *contentContainerView;

@property (nonatomic, strong) TSAppTableViewController *appVC;
@property (nonatomic, strong) TSCloudViewController *cloudVC;
@property (nonatomic, strong) UINavigationController *cloudNavController;
@property (nonatomic, strong) TSSettingsListController *settingsVC;
@property (nonatomic, strong) NSArray<UIViewController *> *tabControllers;
@property (nonatomic, assign, readwrite) TSRootTabIndex selectedTabIndex;

@end

@implementation TSRootViewController

- (void)viewDidLoad {
	[super viewDidLoad];

	self.title = @"TrollStore";
	self.view.backgroundColor = [UIColor colorWithRed:0.03 green:0.05 blue:0.09 alpha:1.0];

	_appVC = [[TSAppTableViewController alloc] init];
	_appVC.title = @"Apps";

	__weak typeof(self) weakSelf = self;
	_appVC.onStatsChanged = ^(NSUInteger appCount, int64_t totalAppsBytes) {
		[weakSelf updateStoragePillWithAppCount:appCount appsBytes:totalAppsBytes];
	};

	_cloudVC = [[TSCloudViewController alloc] init];
	_cloudVC.title = @"Cloud";
	_cloudNavController = [[UINavigationController alloc] initWithRootViewController:_cloudVC];
	[self configureCloudNavigationAppearance];

	_settingsVC = [[TSSettingsListController alloc] init];
	_settingsVC.title = @"Settings";

	_tabControllers = @[_appVC, _cloudNavController, _settingsVC];

	[self setupBackgroundAndChrome];
	[self setupChildContainer];
	[self updateStoragePillWithAppCount:[_appVC totalInstalledAppCount] appsBytes:[_appVC totalInstalledAppsBytes]];

	_selectedTabIndex = -1;
	[self selectTabIndex:TSRootTabApps];

	TSPresentationDelegate.presentationViewController = self;
}

- (void)configureCloudNavigationAppearance {
	_cloudNavController.navigationBarHidden = YES;
}

- (void)setupBackgroundAndChrome {
	_backgroundView = [[TSGlassBackgroundView alloc] initWithFrame:self.view.bounds];
	_backgroundView.translatesAutoresizingMaskIntoConstraints = NO;
	[self.view addSubview:_backgroundView];

	_topBarView = [[UIView alloc] init];
	_topBarView.translatesAutoresizingMaskIntoConstraints = NO;
	[self.view addSubview:_topBarView];

	// Left brand lockup
	UIView *brandContainer = [[UIView alloc] init];
	brandContainer.translatesAutoresizingMaskIntoConstraints = NO;
	[_topBarView addSubview:brandContainer];

	UIImage *logoImage = [UIImage imageNamed:@"logo"];
	if (!logoImage) {
		logoImage = [UIImage imageNamed:@"App Icon"];
	}
	if (!logoImage) {
		logoImage = TSGlassSymbolImage(@"shippingbox.fill", 26.0, UIImageSymbolWeightBold);
	}

	_brandIconView = [[UIImageView alloc] initWithImage:logoImage];
	_brandIconView.translatesAutoresizingMaskIntoConstraints = NO;
	_brandIconView.contentMode = UIViewContentModeScaleAspectFit;
	_brandIconView.tintColor = [UIColor whiteColor];
	_brandIconView.layer.cornerRadius = 10.0;
	_brandIconView.clipsToBounds = YES;
	[brandContainer addSubview:_brandIconView];

	_brandTitleLabel = [[UILabel alloc] init];
	_brandTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_brandTitleLabel.text = @"TrollStore";
	_brandTitleLabel.font = [UIFont systemFontOfSize:26.0 weight:UIFontWeightBold];
	_brandTitleLabel.textColor = [UIColor whiteColor];
	[brandContainer addSubview:_brandTitleLabel];

	_brandSubtitleLabel = [[UILabel alloc] init];
	_brandSubtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_brandSubtitleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
	_brandSubtitleLabel.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
	[brandContainer addSubview:_brandSubtitleLabel];

	// Center glass tab switcher
	_tabBarContainerView = [[UIView alloc] init];
	_tabBarContainerView.translatesAutoresizingMaskIntoConstraints = NO;
	_tabBarContainerView.backgroundColor = TSGlassSurfaceColor(YES);
	_tabBarContainerView.layer.cornerRadius = 28.0;
	_tabBarContainerView.layer.borderWidth = 1.0;
	_tabBarContainerView.layer.borderColor = TSGlassHairlineColor(YES).CGColor;
	[_topBarView addSubview:_tabBarContainerView];

	UIBlurEffect *tabBlur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleDark];
	UIVisualEffectView *tabBlurView = [[UIVisualEffectView alloc] initWithEffect:tabBlur];
	tabBlurView.translatesAutoresizingMaskIntoConstraints = NO;
	tabBlurView.layer.cornerRadius = 28.0;
	tabBlurView.clipsToBounds = YES;
	[_tabBarContainerView addSubview:tabBlurView];

	UIStackView *tabStack = [[UIStackView alloc] init];
	tabStack.translatesAutoresizingMaskIntoConstraints = NO;
	tabStack.axis = UILayoutConstraintAxisHorizontal;
	tabStack.spacing = 6.0;
	tabStack.alignment = UIStackViewAlignmentCenter;
	[_tabBarContainerView addSubview:tabStack];

	_appsTabButton = [[TSGlassPillButton alloc] initWithTitle:@"Apps" symbolName:@"square.stack.3d.up.fill" style:TSGlassPillStyleSecondary];
	_appsTabButton.borderlessWhenUnfocused = YES;
	_appsTabButton.cornerRadius = 22.0;
	_appsTabButton.fontSize = 18.0;
	_appsTabButton.contentInsets = UIEdgeInsetsMake(9.0, 22.0, 9.0, 22.0);
	[_appsTabButton addTarget:self action:@selector(appsTabPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_cloudTabButton = [[TSGlassPillButton alloc] initWithTitle:@"Cloud" symbolName:@"cloud.fill" style:TSGlassPillStyleSecondary];
	_cloudTabButton.borderlessWhenUnfocused = YES;
	_cloudTabButton.cornerRadius = 22.0;
	_cloudTabButton.fontSize = 18.0;
	_cloudTabButton.contentInsets = UIEdgeInsetsMake(9.0, 22.0, 9.0, 22.0);
	[_cloudTabButton addTarget:self action:@selector(cloudTabPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_settingsTabButton = [[TSGlassPillButton alloc] initWithTitle:@"Settings" symbolName:@"gearshape.fill" style:TSGlassPillStyleSecondary];
	_settingsTabButton.borderlessWhenUnfocused = YES;
	_settingsTabButton.cornerRadius = 22.0;
	_settingsTabButton.fontSize = 18.0;
	_settingsTabButton.contentInsets = UIEdgeInsetsMake(9.0, 22.0, 9.0, 22.0);
	[_settingsTabButton addTarget:self action:@selector(settingsTabPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	[tabStack addArrangedSubview:_appsTabButton];
	[tabStack addArrangedSubview:_cloudTabButton];
	[tabStack addArrangedSubview:_settingsTabButton];

	// Top-right contextual controls for Apps tab
	_appsRightControlsView = [[UIView alloc] init];
	_appsRightControlsView.translatesAutoresizingMaskIntoConstraints = NO;
	[_topBarView addSubview:_appsRightControlsView];

	_searchButton = [[TSGlassPillButton alloc] initWithTitle:nil symbolName:@"magnifyingglass" style:TSGlassPillStyleSecondary];
	_searchButton.cornerRadius = 22.0;
	_searchButton.fontSize = 18.0;
	_searchButton.contentInsets = UIEdgeInsetsMake(10.0, 14.0, 10.0, 14.0);
	[_searchButton addTarget:self action:@selector(searchPressed) forControlEvents:UIControlEventPrimaryActionTriggered];
	[_appsRightControlsView addSubview:_searchButton];

	_installIPAButton = [[TSGlassPillButton alloc] initWithTitle:@"Install IPA" symbolName:@"plus" style:TSGlassPillStyleSecondary];
	_installIPAButton.cornerRadius = 22.0;
	_installIPAButton.fontSize = 18.0;
	_installIPAButton.contentInsets = UIEdgeInsetsMake(10.0, 20.0, 10.0, 20.0);
	[_installIPAButton addTarget:self action:@selector(installIPAPressed) forControlEvents:UIControlEventPrimaryActionTriggered];
	[_appsRightControlsView addSubview:_installIPAButton];

	_storagePillView = [[UIView alloc] init];
	_storagePillView.translatesAutoresizingMaskIntoConstraints = NO;
	_storagePillView.backgroundColor = TSGlassSurfaceColor(YES);
	_storagePillView.layer.cornerRadius = 13.0;
	_storagePillView.layer.borderWidth = 0.0;
	[_appsRightControlsView addSubview:_storagePillView];

	_storageIconView = [[UIImageView alloc] initWithImage:TSGlassSymbolImage(@"internaldrive", 13.0, UIImageSymbolWeightMedium)];
	_storageIconView.translatesAutoresizingMaskIntoConstraints = NO;
	_storageIconView.tintColor = [UIColor colorWithWhite:0.74 alpha:1.0];
	[_storagePillView addSubview:_storageIconView];

	_storageSummaryLabel = [[UILabel alloc] init];
	_storageSummaryLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_storageSummaryLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightMedium];
	_storageSummaryLabel.textColor = [UIColor colorWithWhite:0.80 alpha:1.0];
	[_storagePillView addSubview:_storageSummaryLabel];

	// Top-right contextual controls for Settings tab
	_settingsRightControlsView = [[UIView alloc] init];
	_settingsRightControlsView.translatesAutoresizingMaskIntoConstraints = NO;
	[_topBarView addSubview:_settingsRightControlsView];

	_systemStatusPillView = [[UIView alloc] init];
	_systemStatusPillView.translatesAutoresizingMaskIntoConstraints = NO;
	_systemStatusPillView.backgroundColor = TSGlassSurfaceColor(YES);
	_systemStatusPillView.layer.cornerRadius = 19.0;
	_systemStatusPillView.layer.borderWidth = 1.0;
	_systemStatusPillView.layer.borderColor = TSGlassHairlineColor(YES).CGColor;
	[_settingsRightControlsView addSubview:_systemStatusPillView];

	_systemStatusLabel = [[UILabel alloc] init];
	_systemStatusLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_systemStatusLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
	_systemStatusLabel.textColor = [UIColor colorWithWhite:0.90 alpha:1.0];
#ifdef TROLLSTORE_LITE
	NSString *modeLabel = @"TrollStore Lite";
#else
	NSString *modeLabel = @"CoreTrust";
#endif
	_systemStatusLabel.text = [NSString stringWithFormat:@"tvOS %@ • %@", [[UIDevice currentDevice] systemVersion], modeLabel];
	[_systemStatusPillView addSubview:_systemStatusLabel];

	_checkUpdatesButton = [[TSGlassPillButton alloc] initWithTitle:@"Check for Updates" symbolName:nil style:TSGlassPillStyleSecondary];
	_checkUpdatesButton.cornerRadius = 19.0;
	_checkUpdatesButton.fontSize = 15.0;
	_checkUpdatesButton.contentInsets = UIEdgeInsetsMake(9.0, 18.0, 9.0, 18.0);
	[_checkUpdatesButton addTarget:self action:@selector(checkUpdatesPressed) forControlEvents:UIControlEventPrimaryActionTriggered];
	[_settingsRightControlsView addSubview:_checkUpdatesButton];

	// Content container below top bar
	_contentContainerView = [[UIView alloc] init];
	_contentContainerView.translatesAutoresizingMaskIntoConstraints = NO;
	[self.view addSubview:_contentContainerView];

	[NSLayoutConstraint activateConstraints:@[
		[_backgroundView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
		[_backgroundView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
		[_backgroundView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
		[_backgroundView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

		[_topBarView.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:38.0],
		[_topBarView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:80.0],
		[_topBarView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-80.0],
		[_topBarView.heightAnchor constraintEqualToConstant:92.0],

		[brandContainer.leadingAnchor constraintEqualToAnchor:_topBarView.leadingAnchor],
		[brandContainer.centerYAnchor constraintEqualToAnchor:_tabBarContainerView.centerYAnchor],

		[_brandIconView.leadingAnchor constraintEqualToAnchor:brandContainer.leadingAnchor],
		[_brandIconView.centerYAnchor constraintEqualToAnchor:brandContainer.centerYAnchor],
		[_brandIconView.widthAnchor constraintEqualToConstant:44.0],
		[_brandIconView.heightAnchor constraintEqualToConstant:44.0],

		[_brandTitleLabel.topAnchor constraintEqualToAnchor:brandContainer.topAnchor],
		[_brandTitleLabel.leadingAnchor constraintEqualToAnchor:_brandIconView.trailingAnchor constant:12.0],
		[_brandTitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:brandContainer.trailingAnchor],

		[_brandSubtitleLabel.topAnchor constraintEqualToAnchor:_brandTitleLabel.bottomAnchor constant:1.0],
		[_brandSubtitleLabel.leadingAnchor constraintEqualToAnchor:_brandTitleLabel.leadingAnchor],
		[_brandSubtitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:brandContainer.trailingAnchor],
		[_brandSubtitleLabel.bottomAnchor constraintEqualToAnchor:brandContainer.bottomAnchor],

		[_tabBarContainerView.topAnchor constraintEqualToAnchor:_topBarView.topAnchor],
		[_tabBarContainerView.centerXAnchor constraintEqualToAnchor:_topBarView.centerXAnchor],
		[_tabBarContainerView.heightAnchor constraintEqualToConstant:56.0],

		[tabBlurView.topAnchor constraintEqualToAnchor:_tabBarContainerView.topAnchor],
		[tabBlurView.leadingAnchor constraintEqualToAnchor:_tabBarContainerView.leadingAnchor],
		[tabBlurView.trailingAnchor constraintEqualToAnchor:_tabBarContainerView.trailingAnchor],
		[tabBlurView.bottomAnchor constraintEqualToAnchor:_tabBarContainerView.bottomAnchor],

		[tabStack.topAnchor constraintEqualToAnchor:_tabBarContainerView.topAnchor constant:6.0],
		[tabStack.leadingAnchor constraintEqualToAnchor:_tabBarContainerView.leadingAnchor constant:6.0],
		[tabStack.trailingAnchor constraintEqualToAnchor:_tabBarContainerView.trailingAnchor constant:-6.0],
		[tabStack.bottomAnchor constraintEqualToAnchor:_tabBarContainerView.bottomAnchor constant:-6.0],

		// Apps top-right cluster
		[_appsRightControlsView.topAnchor constraintEqualToAnchor:_topBarView.topAnchor],
		[_appsRightControlsView.trailingAnchor constraintEqualToAnchor:_topBarView.trailingAnchor],

		[_searchButton.topAnchor constraintEqualToAnchor:_appsRightControlsView.topAnchor constant:2.0],
		[_searchButton.leadingAnchor constraintEqualToAnchor:_appsRightControlsView.leadingAnchor],
		[_searchButton.heightAnchor constraintEqualToConstant:46.0],

		[_installIPAButton.centerYAnchor constraintEqualToAnchor:_searchButton.centerYAnchor],
		[_installIPAButton.leadingAnchor constraintEqualToAnchor:_searchButton.trailingAnchor constant:12.0],
		[_installIPAButton.trailingAnchor constraintEqualToAnchor:_appsRightControlsView.trailingAnchor],
		[_installIPAButton.heightAnchor constraintEqualToConstant:46.0],

		[_storagePillView.topAnchor constraintEqualToAnchor:_installIPAButton.bottomAnchor constant:10.0],
		[_storagePillView.trailingAnchor constraintEqualToAnchor:_appsRightControlsView.trailingAnchor],
		[_storagePillView.heightAnchor constraintEqualToConstant:26.0],
		[_storagePillView.bottomAnchor constraintEqualToAnchor:_appsRightControlsView.bottomAnchor],

		[_storageIconView.leadingAnchor constraintEqualToAnchor:_storagePillView.leadingAnchor constant:12.0],
		[_storageIconView.centerYAnchor constraintEqualToAnchor:_storagePillView.centerYAnchor],
		[_storageIconView.widthAnchor constraintEqualToConstant:14.0],
		[_storageIconView.heightAnchor constraintEqualToConstant:14.0],

		[_storageSummaryLabel.leadingAnchor constraintEqualToAnchor:_storageIconView.trailingAnchor constant:7.0],
		[_storageSummaryLabel.trailingAnchor constraintEqualToAnchor:_storagePillView.trailingAnchor constant:-12.0],
		[_storageSummaryLabel.centerYAnchor constraintEqualToAnchor:_storagePillView.centerYAnchor],

		// Settings top-right cluster
		[_settingsRightControlsView.centerYAnchor constraintEqualToAnchor:_tabBarContainerView.centerYAnchor],
		[_settingsRightControlsView.trailingAnchor constraintEqualToAnchor:_topBarView.trailingAnchor],

		[_systemStatusPillView.topAnchor constraintEqualToAnchor:_settingsRightControlsView.topAnchor],
		[_systemStatusPillView.bottomAnchor constraintEqualToAnchor:_settingsRightControlsView.bottomAnchor],
		[_systemStatusPillView.leadingAnchor constraintEqualToAnchor:_settingsRightControlsView.leadingAnchor],
		[_systemStatusPillView.heightAnchor constraintEqualToConstant:38.0],

		[_systemStatusLabel.leadingAnchor constraintEqualToAnchor:_systemStatusPillView.leadingAnchor constant:16.0],
		[_systemStatusLabel.trailingAnchor constraintEqualToAnchor:_systemStatusPillView.trailingAnchor constant:-16.0],
		[_systemStatusLabel.centerYAnchor constraintEqualToAnchor:_systemStatusPillView.centerYAnchor],

		[_checkUpdatesButton.centerYAnchor constraintEqualToAnchor:_systemStatusPillView.centerYAnchor],
		[_checkUpdatesButton.leadingAnchor constraintEqualToAnchor:_systemStatusPillView.trailingAnchor constant:12.0],
		[_checkUpdatesButton.trailingAnchor constraintEqualToAnchor:_settingsRightControlsView.trailingAnchor],
		[_checkUpdatesButton.heightAnchor constraintEqualToConstant:38.0],

		// Content container
		[_contentContainerView.topAnchor constraintEqualToAnchor:_topBarView.bottomAnchor constant:10.0],
		[_contentContainerView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
		[_contentContainerView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
		[_contentContainerView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
	]];
}

- (void)setupChildContainer {
	for (UIViewController *vc in _tabControllers) {
		[self addChildViewController:vc];
		vc.view.translatesAutoresizingMaskIntoConstraints = NO;
		vc.view.hidden = YES;
		[_contentContainerView addSubview:vc.view];
		[NSLayoutConstraint activateConstraints:@[
			[vc.view.topAnchor constraintEqualToAnchor:_contentContainerView.topAnchor],
			[vc.view.leadingAnchor constraintEqualToAnchor:_contentContainerView.leadingAnchor],
			[vc.view.trailingAnchor constraintEqualToAnchor:_contentContainerView.trailingAnchor],
			[vc.view.bottomAnchor constraintEqualToAnchor:_contentContainerView.bottomAnchor]
		]];
		[vc didMoveToParentViewController:self];
	}
}

- (void)selectTabIndex:(TSRootTabIndex)index {
	if (index < 0 || index >= (NSInteger)_tabControllers.count) return;
	if (_selectedTabIndex == index) return;

	_selectedTabIndex = index;

	for (NSInteger i = 0; i < (NSInteger)_tabControllers.count; i++) {
		_tabControllers[i].view.hidden = (i != index);
	}

	_appsTabButton.selectedTab = (index == TSRootTabApps);
	_cloudTabButton.selectedTab = (index == TSRootTabCloud);
	_settingsTabButton.selectedTab = (index == TSRootTabSettings);

	_appsRightControlsView.hidden = (index != TSRootTabApps);
	_settingsRightControlsView.hidden = (index != TSRootTabSettings);

	NSString *ver = TSBundleVersionString();
	NSString *model = TSDeviceModelDisplayName();
	if (index == TSRootTabSettings) {
		_brandSubtitleLabel.text = [NSString stringWithFormat:@"Settings • v%@ • %@", ver, model];
		[_settingsVC reloadSettings];
	} else if (index == TSRootTabCloud) {
		_brandSubtitleLabel.text = [NSString stringWithFormat:@"Cloud • v%@ • %@", ver, model];
	} else {
		_brandSubtitleLabel.text = [NSString stringWithFormat:@"v%@ • %@", ver, model];
		[self updateStoragePillWithAppCount:[_appVC totalInstalledAppCount] appsBytes:[_appVC totalInstalledAppsBytes]];
	}

	[self setNeedsFocusUpdate];
}

- (void)updateStoragePillWithAppCount:(NSUInteger)appCount appsBytes:(int64_t)totalAppsBytes {
	int64_t usedBytes = 0;
	int64_t totalBytes = 0;
	TSGetDeviceStorageBytes(&usedBytes, &totalBytes);

	NSByteCountFormatter *formatter = [[NSByteCountFormatter alloc] init];
	formatter.allowedUnits = NSByteCountFormatterUseGB | NSByteCountFormatterUseMB;
	formatter.countStyle = NSByteCountFormatterCountStyleFile;

	NSString *appWord = (appCount == 1) ? @"App" : @"Apps";
	if (totalBytes > 0) {
		NSString *usedStr = [formatter stringFromByteCount:usedBytes];
		NSString *totalStr = [formatter stringFromByteCount:totalBytes];
		_storageSummaryLabel.text = [NSString stringWithFormat:@"%@ / %@ • %lu %@", usedStr, totalStr, (unsigned long)appCount, appWord];
	} else {
		NSString *appsSizeStr = [formatter stringFromByteCount:totalAppsBytes];
		_storageSummaryLabel.text = [NSString stringWithFormat:@"%@ • %lu %@", appsSizeStr, (unsigned long)appCount, appWord];
	}
}

- (void)appsTabPressed {
	[self selectTabIndex:TSRootTabApps];
}

- (void)cloudTabPressed {
	[self selectTabIndex:TSRootTabCloud];
}

- (void)settingsTabPressed {
	[self selectTabIndex:TSRootTabSettings];
}

- (void)searchPressed {
	[_appVC presentSearchPrompt];
}

- (void)installIPAPressed {
	[_appVC installFromURLTapped];
}

- (void)checkUpdatesPressed {
	[_settingsVC checkForUpdatesPressed];
}

@end
