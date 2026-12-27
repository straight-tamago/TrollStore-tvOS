#import "TSCloudViewController.h"
#import "TSCloudAccount.h"
#import "TSCloudDownloadViewController.h"
#import "TSWebDAVClient.h"
#import "TSInstallationController.h"
#import "TSGlassUI.h"

static NSString *const TSCloudSetupGuideText =
@"1. On a computer, sign in at infini-cloud.net and open My Page.\n"
@"2. Turn on Apps Connection to generate your WebDAV URL, User ID, and one-time Apps Password.\n"
@"3. Upload .ipa or .tipa archives from your computer, then enter your credentials on the right.\n\n"
@"Any standard HTTPS WebDAV server with Basic authentication is supported.";

static NSString *TSCloudByteString(long long bytes)
{
	if(bytes < 0) return @"Size unknown";
	return [NSByteCountFormatter stringFromByteCount:bytes countStyle:NSByteCountFormatterCountStyleFile];
}

#pragma mark - File Browser Row Cell

@interface TSCloudBrowserRowCell : UITableViewCell
- (void)configureWithName:(NSString *)name
               detailText:(NSString *)detailText
              isDirectory:(BOOL)isDirectory
               isLastRow:(BOOL)isLastRow;
@end

@implementation TSCloudBrowserRowCell
{
	UIView *_rowHighlightView;
	UIImageView *_iconView;
	UILabel *_nameLabel;
	UILabel *_detailLabel;
	UIImageView *_chevronView;
	UIView *_dividerView;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
	self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
	if(self)
	{
		self.backgroundColor = UIColor.clearColor;
		self.contentView.backgroundColor = UIColor.clearColor;
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		self.focusStyle = UITableViewCellFocusStyleCustom;

		_rowHighlightView = [UIView new];
		_rowHighlightView.translatesAutoresizingMaskIntoConstraints = NO;
		_rowHighlightView.layer.cornerRadius = 12;
		_rowHighlightView.layer.borderWidth = 0;
		[self.contentView addSubview:_rowHighlightView];

		_iconView = [UIImageView new];
		_iconView.translatesAutoresizingMaskIntoConstraints = NO;
		_iconView.contentMode = UIViewContentModeScaleAspectFit;
		[self.contentView addSubview:_iconView];

		_nameLabel = [UILabel new];
		_nameLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_nameLabel.font = [UIFont systemFontOfSize:21 weight:UIFontWeightMedium];
		_nameLabel.textColor = UIColor.whiteColor;
		_nameLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
		[_nameLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
		[self.contentView addSubview:_nameLabel];

		_detailLabel = [UILabel new];
		_detailLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_detailLabel.font = [UIFont monospacedDigitSystemFontOfSize:18 weight:UIFontWeightMedium];
		_detailLabel.textAlignment = NSTextAlignmentRight;
		[_detailLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
		[_detailLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
		[self.contentView addSubview:_detailLabel];

		_chevronView = [[UIImageView alloc] initWithImage:TSGlassSymbolImage(@"chevron.right", 16, UIImageSymbolWeightSemibold)];
		_chevronView.translatesAutoresizingMaskIntoConstraints = NO;
		_chevronView.contentMode = UIViewContentModeScaleAspectFit;
		[self.contentView addSubview:_chevronView];

		_dividerView = [UIView new];
		_dividerView.translatesAutoresizingMaskIntoConstraints = NO;
		[self.contentView addSubview:_dividerView];

		[NSLayoutConstraint activateConstraints:@[
			[_rowHighlightView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:3],
			[_rowHighlightView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-3],
			[_rowHighlightView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:8],
			[_rowHighlightView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],

			[_iconView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:24],
			[_iconView.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
			[_iconView.widthAnchor constraintEqualToConstant:26],
			[_iconView.heightAnchor constraintEqualToConstant:26],

			[_nameLabel.leadingAnchor constraintEqualToAnchor:_iconView.trailingAnchor constant:16],
			[_nameLabel.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
			[_nameLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_detailLabel.leadingAnchor constant:-20],

			[_chevronView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-24],
			[_chevronView.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
			[_chevronView.widthAnchor constraintEqualToConstant:14],
			[_chevronView.heightAnchor constraintEqualToConstant:16],

			[_detailLabel.trailingAnchor constraintEqualToAnchor:_chevronView.leadingAnchor constant:-10],
			[_detailLabel.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],

			[_dividerView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:24],
			[_dividerView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-24],
			[_dividerView.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor],
			[_dividerView.heightAnchor constraintEqualToConstant:1.0]
		]];
	}
	return self;
}

- (void)configureWithName:(NSString *)name detailText:(NSString *)detailText isDirectory:(BOOL)isDirectory isLastRow:(BOOL)isLastRow
{
	_nameLabel.text = name;
	_detailLabel.text = detailText;
	_chevronView.hidden = !isDirectory;
	_dividerView.hidden = isLastRow;

	NSString *sym = isDirectory ? @"folder.fill" : @"doc.zipper";
	_iconView.image = TSGlassSymbolImage(sym, 22, UIImageSymbolWeightMedium) ?: TSGlassSymbolImage(@"doc.fill", 22, UIImageSymbolWeightMedium);
	_iconView.tintColor = isDirectory ? TSGlassAccentColor() : [UIColor colorWithWhite:0.78 alpha:1.0];

	[self applyFocusAppearance:self.isFocused];
}

- (void)didUpdateFocusInContext:(UIFocusUpdateContext *)context withAnimationCoordinator:(UIFocusAnimationCoordinator *)coordinator
{
	[super didUpdateFocusInContext:context withAnimationCoordinator:coordinator];
	BOOL focused = (context.nextFocusedView == self);
	[coordinator addCoordinatedAnimations:^{
		[self applyFocusAppearance:focused];
	} completion:nil];
}

- (void)applyFocusAppearance:(BOOL)focused
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	_dividerView.backgroundColor = TSGlassDividerColor(dark);

	if(focused)
	{
		_rowHighlightView.backgroundColor = [UIColor colorWithRed:0.14 green:0.32 blue:0.52 alpha:0.42];
		_rowHighlightView.layer.borderWidth = 2.0;
		_rowHighlightView.layer.borderColor = TSGlassFocusRingColor().CGColor;
		_nameLabel.textColor = UIColor.whiteColor;
		_detailLabel.textColor = [UIColor colorWithWhite:0.94 alpha:1.0];
		_chevronView.tintColor = UIColor.whiteColor;
	}
	else
	{
		_rowHighlightView.backgroundColor = UIColor.clearColor;
		_rowHighlightView.layer.borderWidth = 0.0;
		_nameLabel.textColor = dark ? [UIColor colorWithWhite:0.93 alpha:1.0] : UIColor.labelColor;
		_detailLabel.textColor = dark ? [UIColor colorWithWhite:0.68 alpha:1.0] : UIColor.secondaryLabelColor;
		_chevronView.tintColor = dark ? [UIColor colorWithWhite:0.52 alpha:1.0] : UIColor.tertiaryLabelColor;
	}
}

@end

#pragma mark - Setup Field Row Button

@interface TSCloudSetupFieldControl : UIControl
- (void)setTitle:(NSString *)title valueText:(NSString *)valueText isFilled:(BOOL)filled;
@end

@implementation TSCloudSetupFieldControl
{
	UIView *_bgView;
	UILabel *_titleLabel;
	UILabel *_valueLabel;
	UIImageView *_chevronView;
}

- (instancetype)initWithTitle:(NSString *)title
{
	self = [super initWithFrame:CGRectZero];
	if(self)
	{
		self.translatesAutoresizingMaskIntoConstraints = NO;

		_bgView = [UIView new];
		_bgView.translatesAutoresizingMaskIntoConstraints = NO;
		_bgView.userInteractionEnabled = NO;
		_bgView.layer.cornerRadius = 14;
		_bgView.layer.borderWidth = 1.0;
		[self addSubview:_bgView];

		_titleLabel = [UILabel new];
		_titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightSemibold];
		_titleLabel.text = title;
		[self addSubview:_titleLabel];

		_valueLabel = [UILabel new];
		_valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_valueLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightRegular];
		_valueLabel.textAlignment = NSTextAlignmentRight;
		_valueLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
		[_valueLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
		[self addSubview:_valueLabel];

		_chevronView = [[UIImageView alloc] initWithImage:TSGlassSymbolImage(@"chevron.right", 15, UIImageSymbolWeightSemibold)];
		_chevronView.translatesAutoresizingMaskIntoConstraints = NO;
		[self addSubview:_chevronView];

		[NSLayoutConstraint activateConstraints:@[
			[self.heightAnchor constraintEqualToConstant:66],
			[_bgView.topAnchor constraintEqualToAnchor:self.topAnchor],
			[_bgView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
			[_bgView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
			[_bgView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],

			[_titleLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:22],
			[_titleLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
			[_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_valueLabel.leadingAnchor constant:-16],

			[_chevronView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-20],
			[_chevronView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],

			[_valueLabel.trailingAnchor constraintEqualToAnchor:_chevronView.leadingAnchor constant:-10],
			[_valueLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor]
		]];

		UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTrigger)];
		tap.allowedPressTypes = @[@(UIPressTypeSelect)];
		[self addGestureRecognizer:tap];

		[self applyAppearanceFocused:NO];
	}
	return self;
}

- (BOOL)canBecomeFocused
{
	return !self.hidden && self.userInteractionEnabled;
}

- (void)handleTrigger
{
	[self sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];
}

- (void)setTitle:(NSString *)title valueText:(NSString *)valueText isFilled:(BOOL)filled
{
	_titleLabel.text = title;
	_valueLabel.text = valueText;
	_valueLabel.alpha = filled ? 0.92 : 0.55;
	[self applyAppearanceFocused:self.isFocused];
}

- (void)didUpdateFocusInContext:(UIFocusUpdateContext *)context withAnimationCoordinator:(UIFocusAnimationCoordinator *)coordinator
{
	[super didUpdateFocusInContext:context withAnimationCoordinator:coordinator];
	BOOL focused = (context.nextFocusedView == self);
	[coordinator addCoordinatedAnimations:^{
		self.transform = focused ? CGAffineTransformMakeScale(1.018, 1.018) : CGAffineTransformIdentity;
		[self applyAppearanceFocused:focused];
	} completion:nil];
}

- (void)applyAppearanceFocused:(BOOL)focused
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	if(focused)
	{
		_bgView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.93];
		_bgView.layer.borderColor = TSGlassFocusRingColor().CGColor;
		_titleLabel.textColor = [UIColor colorWithRed:0.06 green:0.09 blue:0.15 alpha:1.0];
		_valueLabel.textColor = [UIColor colorWithRed:0.16 green:0.20 blue:0.28 alpha:1.0];
		_chevronView.tintColor = [UIColor colorWithRed:0.16 green:0.20 blue:0.28 alpha:1.0];
	}
	else
	{
		_bgView.backgroundColor = TSGlassSurfaceColor(dark);
		_bgView.layer.borderColor = TSGlassHairlineColor(dark).CGColor;
		_titleLabel.textColor = UIColor.labelColor;
		_valueLabel.textColor = UIColor.secondaryLabelColor;
		_chevronView.tintColor = UIColor.tertiaryLabelColor;
	}
}

@end

#pragma mark - TSCloudViewController

@interface TSCloudViewController () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation TSCloudViewController
{
	BOOL _isRoot;
	BOOL _browsing;
	BOOL _loading;
	BOOL _connecting;
	BOOL _downloadInProgress;
	BOOL _installInProgress;
	NSInteger _listGeneration;

	TSWebDAVClient *_client;
	NSURL *_directoryURL;
	NSArray<TSWebDAVItem *> *_items;
	NSString *_listingError;
	NSString *_draftURL;
	NSString *_draftUser;
	NSString *_draftPassword;
	NSString *_activeTempPath;
	TSCloudDownloadViewController *_downloadPanel;

	// Header & breadcrumb
	UIView *_headerRowView;
	TSGlassPillButton *_backButton;
	UILabel *_titleLabel;
	UILabel *_breadcrumbLabel;

	// Browsing mode views
	UIView *_browseContainer;
	UIView *_providerCard;
	UIView *_providerBadgeView;
	UIView *_statusDotView;
	UILabel *_providerTitleLabel;
	UILabel *_providerStatusLabel;
	TSGlassPillButton *_refreshButton;
	TSGlassPillButton *_signOutButton;

	UIView *_browserCard;
	UIView *_tableHeaderBar;
	UILabel *_pathSummaryLabel;
	UITableView *_browserTableView;

	UIView *_stateOverlayView;
	UIActivityIndicatorView *_loadingSpinner;
	UIImageView *_stateIconView;
	UILabel *_stateTitleLabel;
	UILabel *_stateSubtitleLabel;
	TSGlassPillButton *_stateRetryButton;
	TSGlassPillButton *_stateReauthButton;
	UILabel *_footerCaptionLabel;

	// Setup mode views
	UIView *_setupContainer;
	TSCloudSetupFieldControl *_urlFieldControl;
	TSCloudSetupFieldControl *_userFieldControl;
	TSCloudSetupFieldControl *_passwordFieldControl;
	TSGlassPillButton *_connectButton;
	UIActivityIndicatorView *_connectSpinner;
}

- (instancetype)init
{
	self = [super initWithNibName:nil bundle:nil];
	if(self)
	{
		_isRoot = YES;
		_items = @[];
		self.title = @"Cloud";
		self.navigationItem.title = @"Cloud";
	}
	return self;
}

- (instancetype)initWithDirectoryURL:(NSURL *)directoryURL client:(TSWebDAVClient *)client
{
	self = [super initWithNibName:nil bundle:nil];
	if(self)
	{
		_isRoot = NO;
		_browsing = YES;
		_directoryURL = directoryURL;
		_client = client;
		_items = @[];
		NSString *name = directoryURL.lastPathComponent;
		self.title = name.length ? name : @"Folder";
		self.navigationItem.title = self.title;
	}
	return self;
}

- (void)dealloc
{
	if(_isRoot) [_client invalidate];
}

- (void)viewDidLoad
{
	[super viewDidLoad];
	self.view.backgroundColor = UIColor.clearColor;

	if(_isRoot)
	{
		[self removeOrphanedArchives];
		TSCloudAccount *account = [TSCloudAccount savedAccount];
		if(account.connected)
		{
			[self installClientForAccount:account];
			_browsing = YES;
			_directoryURL = [TSWebDAVClient directoryURLFromURL:account.baseURL];
		}
		else
		{
			_draftURL = account.baseURLString;
			_draftUser = account.username;
			_browsing = NO;
		}
	}

	[self buildUI];
	[self syncUIState];
}

- (void)viewWillAppear:(BOOL)animated
{
	[super viewWillAppear:animated];
	[self syncHeaderBreadcrumbs];
	if(_browsing && !_downloadInProgress)
	{
		[self reloadListingForced:NO];
	}
}

- (void)buildUI
{
	// 1. Header / Breadcrumb row
	_headerRowView = [UIView new];
	_headerRowView.translatesAutoresizingMaskIntoConstraints = NO;
	[self.view addSubview:_headerRowView];

	_backButton = [[TSGlassPillButton alloc] initWithTitle:@"Back" symbolName:@"chevron.left" style:TSGlassPillStyleSecondary];
	_backButton.fontSize = 17;
	_backButton.cornerRadius = 18;
	_backButton.contentInsets = UIEdgeInsetsMake(8, 16, 8, 18);
	_backButton.hidden = _isRoot;
	[_backButton addTarget:self action:@selector(backTapped) forControlEvents:UIControlEventPrimaryActionTriggered];

	_titleLabel = [UILabel new];
	_titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_titleLabel.font = [UIFont systemFontOfSize:26 weight:UIFontWeightBold];
	_titleLabel.textColor = UIColor.whiteColor;
	_titleLabel.text = _isRoot ? @"Cloud" : (self.navigationItem.title ?: @"Folder");

	_breadcrumbLabel = [UILabel new];
	_breadcrumbLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_breadcrumbLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightMedium];
	_breadcrumbLabel.textColor = [UIColor colorWithWhite:0.65 alpha:1.0];
	_breadcrumbLabel.lineBreakMode = NSLineBreakByTruncatingHead;
	_breadcrumbLabel.hidden = _isRoot;

	UIStackView *headerStack = [[UIStackView alloc] initWithArrangedSubviews:@[_backButton, _titleLabel, _breadcrumbLabel]];
	headerStack.translatesAutoresizingMaskIntoConstraints = NO;
	headerStack.axis = UILayoutConstraintAxisHorizontal;
	headerStack.alignment = UIStackViewAlignmentCenter;
	headerStack.spacing = 16;
	[_headerRowView addSubview:headerStack];

	// 2. Browsing container
	_browseContainer = [UIView new];
	_browseContainer.translatesAutoresizingMaskIntoConstraints = NO;
	[self.view addSubview:_browseContainer];

	// Provider connection status bar
	_providerCard = [UIView new];
	_providerCard.translatesAutoresizingMaskIntoConstraints = NO;
	_providerCard.layer.cornerRadius = 16;
	_providerCard.layer.borderWidth = 1.0;
	[_browseContainer addSubview:_providerCard];

	_providerBadgeView = [UIView new];
	_providerBadgeView.translatesAutoresizingMaskIntoConstraints = NO;
	_providerBadgeView.layer.cornerRadius = 13;
	_providerBadgeView.backgroundColor = [UIColor colorWithRed:0.12 green:0.42 blue:0.74 alpha:0.28];
	_providerBadgeView.layer.borderWidth = 1.0;
	_providerBadgeView.layer.borderColor = [UIColor colorWithRed:0.28 green:0.68 blue:1.0 alpha:0.30].CGColor;
	[_providerCard addSubview:_providerBadgeView];

	UIImageView *providerIcon = [[UIImageView alloc] initWithImage:TSGlassSymbolImage(@"icloud.fill", 22, UIImageSymbolWeightSemibold)];
	providerIcon.translatesAutoresizingMaskIntoConstraints = NO;
	providerIcon.tintColor = [UIColor colorWithRed:0.45 green:0.82 blue:1.0 alpha:1.0];
	providerIcon.contentMode = UIViewContentModeScaleAspectFit;
	[_providerBadgeView addSubview:providerIcon];

	_providerTitleLabel = [UILabel new];
	_providerTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_providerTitleLabel.font = [UIFont systemFontOfSize:21 weight:UIFontWeightSemibold];
	_providerTitleLabel.textColor = UIColor.whiteColor;
	[_providerCard addSubview:_providerTitleLabel];

	_statusDotView = [UIView new];
	_statusDotView.translatesAutoresizingMaskIntoConstraints = NO;
	_statusDotView.layer.cornerRadius = 4.5;
	[_providerCard addSubview:_statusDotView];

	_providerStatusLabel = [UILabel new];
	_providerStatusLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_providerStatusLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightRegular];
	_providerStatusLabel.textColor = [UIColor colorWithWhite:0.76 alpha:1.0];
	_providerStatusLabel.lineBreakMode = NSLineBreakByTruncatingTail;
	[_providerCard addSubview:_providerStatusLabel];

	_refreshButton = [[TSGlassPillButton alloc] initWithTitle:nil symbolName:@"arrow.clockwise" style:TSGlassPillStyleSecondary];
	_refreshButton.fontSize = 18;
	_refreshButton.cornerRadius = 18;
	_refreshButton.contentInsets = UIEdgeInsetsMake(9, 14, 9, 14);
	[_refreshButton addTarget:self action:@selector(refreshTapped) forControlEvents:UIControlEventPrimaryActionTriggered];
	[_providerCard addSubview:_refreshButton];

	_signOutButton = [[TSGlassPillButton alloc] initWithTitle:@"Sign Out" symbolName:nil style:TSGlassPillStyleSecondary];
	_signOutButton.fontSize = 17;
	_signOutButton.cornerRadius = 18;
	_signOutButton.contentInsets = UIEdgeInsetsMake(9, 18, 9, 18);
	[_signOutButton addTarget:self action:@selector(signOutTapped) forControlEvents:UIControlEventPrimaryActionTriggered];
	[_providerCard addSubview:_signOutButton];

	// Structured File Browser Card
	_browserCard = [UIView new];
	_browserCard.translatesAutoresizingMaskIntoConstraints = NO;
	_browserCard.layer.cornerRadius = 18;
	_browserCard.layer.borderWidth = 1.0;
	_browserCard.clipsToBounds = YES;
	[_browseContainer addSubview:_browserCard];

	_tableHeaderBar = [UIView new];
	_tableHeaderBar.translatesAutoresizingMaskIntoConstraints = NO;
	[_browserCard addSubview:_tableHeaderBar];

	UILabel *nameColLabel = [UILabel new];
	nameColLabel.translatesAutoresizingMaskIntoConstraints = NO;
	nameColLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
	nameColLabel.textColor = [UIColor colorWithWhite:0.62 alpha:1.0];
	nameColLabel.text = @"Name";
	[_tableHeaderBar addSubview:nameColLabel];

	_pathSummaryLabel = [UILabel new];
	_pathSummaryLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_pathSummaryLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
	_pathSummaryLabel.textColor = [UIColor colorWithWhite:0.50 alpha:1.0];
	_pathSummaryLabel.lineBreakMode = NSLineBreakByTruncatingHead;
	[_tableHeaderBar addSubview:_pathSummaryLabel];

	UILabel *sizeColLabel = [UILabel new];
	sizeColLabel.translatesAutoresizingMaskIntoConstraints = NO;
	sizeColLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
	sizeColLabel.textColor = [UIColor colorWithWhite:0.62 alpha:1.0];
	sizeColLabel.textAlignment = NSTextAlignmentRight;
	sizeColLabel.text = @"Size";
	[_tableHeaderBar addSubview:sizeColLabel];

	UIView *headerDivider = TSGlassSeparatorView(YES);
	headerDivider.tag = 9301;
	[_tableHeaderBar addSubview:headerDivider];

	_browserTableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
	_browserTableView.translatesAutoresizingMaskIntoConstraints = NO;
	_browserTableView.backgroundColor = UIColor.clearColor;
	_browserTableView.rowHeight = 62.0;
	_browserTableView.remembersLastFocusedIndexPath = YES;
	_browserTableView.clipsToBounds = YES;
	_browserTableView.contentInset = UIEdgeInsetsMake(6, 0, 12, 0);
	_browserTableView.dataSource = self;
	_browserTableView.delegate = self;
	[_browserTableView registerClass:[TSCloudBrowserRowCell class] forCellReuseIdentifier:@"CloudRow"];
	[_browserCard addSubview:_browserTableView];

	// Browser Empty / Loading / Error Overlay
	_stateOverlayView = [UIView new];
	_stateOverlayView.translatesAutoresizingMaskIntoConstraints = NO;
	_stateOverlayView.hidden = YES;
	[_browserCard addSubview:_stateOverlayView];

	_loadingSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
	_loadingSpinner.translatesAutoresizingMaskIntoConstraints = NO;
	_loadingSpinner.color = TSGlassAccentColor();
	_loadingSpinner.hidesWhenStopped = YES;
	[_stateOverlayView addSubview:_loadingSpinner];

	_stateIconView = [UIImageView new];
	_stateIconView.translatesAutoresizingMaskIntoConstraints = NO;
	_stateIconView.contentMode = UIViewContentModeScaleAspectFit;
	[_stateOverlayView addSubview:_stateIconView];

	_stateTitleLabel = [UILabel new];
	_stateTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_stateTitleLabel.font = [UIFont systemFontOfSize:24 weight:UIFontWeightBold];
	_stateTitleLabel.textColor = UIColor.labelColor;
	_stateTitleLabel.textAlignment = NSTextAlignmentCenter;
	[_stateOverlayView addSubview:_stateTitleLabel];

	_stateSubtitleLabel = [UILabel new];
	_stateSubtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_stateSubtitleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightRegular];
	_stateSubtitleLabel.textColor = UIColor.secondaryLabelColor;
	_stateSubtitleLabel.textAlignment = NSTextAlignmentCenter;
	_stateSubtitleLabel.numberOfLines = 3;
	[_stateOverlayView addSubview:_stateSubtitleLabel];

	_stateRetryButton = [[TSGlassPillButton alloc] initWithTitle:@"Retry" symbolName:@"arrow.clockwise" style:TSGlassPillStyleAccent];
	_stateRetryButton.fontSize = 18;
	_stateRetryButton.cornerRadius = 18;
	[_stateRetryButton addTarget:self action:@selector(refreshTapped) forControlEvents:UIControlEventPrimaryActionTriggered];

	_stateReauthButton = [[TSGlassPillButton alloc] initWithTitle:@"Sign In Again" symbolName:@"person.crop.circle.badge.xmark" style:TSGlassPillStyleSecondary];
	_stateReauthButton.fontSize = 18;
	_stateReauthButton.cornerRadius = 18;
	[_stateReauthButton addTarget:self action:@selector(signOut) forControlEvents:UIControlEventPrimaryActionTriggered];

	UIStackView *stateButtons = [[UIStackView alloc] initWithArrangedSubviews:@[_stateRetryButton, _stateReauthButton]];
	stateButtons.translatesAutoresizingMaskIntoConstraints = NO;
	stateButtons.axis = UILayoutConstraintAxisHorizontal;
	stateButtons.spacing = 14;
	[_stateOverlayView addSubview:stateButtons];

	_footerCaptionLabel = [UILabel new];
	_footerCaptionLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_footerCaptionLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
	_footerCaptionLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
	_footerCaptionLabel.textAlignment = NSTextAlignmentCenter;
	[_browseContainer addSubview:_footerCaptionLabel];

	// 3. Setup / Sign-In Container (matches Settings split layout)
	_setupContainer = [UIView new];
	_setupContainer.translatesAutoresizingMaskIntoConstraints = NO;
	[self.view addSubview:_setupContainer];

	UIView *guideCard = [UIView new];
	guideCard.translatesAutoresizingMaskIntoConstraints = NO;
	guideCard.layer.cornerRadius = 18;
	guideCard.layer.borderWidth = 1.0;
	guideCard.tag = 9302;
	[_setupContainer addSubview:guideCard];

	UIImageView *guideIcon = [[UIImageView alloc] initWithImage:TSGlassSymbolImage(@"icloud.and.arrow.down", 38, UIImageSymbolWeightMedium)];
	guideIcon.translatesAutoresizingMaskIntoConstraints = NO;
	guideIcon.tintColor = TSGlassAccentColor();
	[guideCard addSubview:guideIcon];

	UILabel *guideTitle = [UILabel new];
	guideTitle.translatesAutoresizingMaskIntoConstraints = NO;
	guideTitle.font = [UIFont systemFontOfSize:24 weight:UIFontWeightBold];
	guideTitle.textColor = UIColor.labelColor;
	guideTitle.text = @"Connect WebDAV";
	[guideCard addSubview:guideTitle];

	UILabel *guideBody = [UILabel new];
	guideBody.translatesAutoresizingMaskIntoConstraints = NO;
	guideBody.font = [UIFont systemFontOfSize:18 weight:UIFontWeightRegular];
	guideBody.textColor = UIColor.secondaryLabelColor;
	guideBody.numberOfLines = 0;
	guideBody.text = TSCloudSetupGuideText;
	[guideCard addSubview:guideBody];

	UIView *formCard = [UIView new];
	formCard.translatesAutoresizingMaskIntoConstraints = NO;
	formCard.layer.cornerRadius = 18;
	formCard.layer.borderWidth = 1.0;
	formCard.tag = 9303;
	[_setupContainer addSubview:formCard];

	UILabel *formHeader = [UILabel new];
	formHeader.translatesAutoresizingMaskIntoConstraints = NO;
	formHeader.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
	formHeader.textColor = UIColor.secondaryLabelColor;
	formHeader.text = @"ACCOUNT CREDENTIALS";
	[formCard addSubview:formHeader];

	_urlFieldControl = [[TSCloudSetupFieldControl alloc] initWithTitle:@"WebDAV URL"];
	[_urlFieldControl addTarget:self action:@selector(editURL) forControlEvents:UIControlEventPrimaryActionTriggered];

	_userFieldControl = [[TSCloudSetupFieldControl alloc] initWithTitle:@"User ID"];
	[_userFieldControl addTarget:self action:@selector(editUser) forControlEvents:UIControlEventPrimaryActionTriggered];

	_passwordFieldControl = [[TSCloudSetupFieldControl alloc] initWithTitle:@"Apps Password"];
	[_passwordFieldControl addTarget:self action:@selector(editPassword) forControlEvents:UIControlEventPrimaryActionTriggered];

	_connectButton = [[TSGlassPillButton alloc] initWithTitle:@"Test and Connect" symbolName:@"checkmark.icloud.fill" style:TSGlassPillStyleAccent];
	_connectButton.fontSize = 20;
	_connectButton.cornerRadius = 16;
	_connectButton.contentInsets = UIEdgeInsetsMake(14, 26, 14, 26);
	[_connectButton addTarget:self action:@selector(connectTapped) forControlEvents:UIControlEventPrimaryActionTriggered];

	_connectSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
	_connectSpinner.translatesAutoresizingMaskIntoConstraints = NO;
	_connectSpinner.hidesWhenStopped = YES;
	_connectSpinner.color = TSGlassAccentColor();

	UIStackView *formStack = [[UIStackView alloc] initWithArrangedSubviews:@[_urlFieldControl, _userFieldControl, _passwordFieldControl, _connectButton]];
	formStack.translatesAutoresizingMaskIntoConstraints = NO;
	formStack.axis = UILayoutConstraintAxisVertical;
	formStack.spacing = 14;
	[formStack setCustomSpacing:24 afterView:_passwordFieldControl];
	[formCard addSubview:formStack];
	[formCard addSubview:_connectSpinner];

	[NSLayoutConstraint activateConstraints:@[
		[_headerRowView.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:8],
		[_headerRowView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:80],
		[_headerRowView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-80],
		[_headerRowView.heightAnchor constraintEqualToConstant:44],

		[headerStack.topAnchor constraintEqualToAnchor:_headerRowView.topAnchor],
		[headerStack.bottomAnchor constraintEqualToAnchor:_headerRowView.bottomAnchor],
		[headerStack.leadingAnchor constraintEqualToAnchor:_headerRowView.leadingAnchor],
		[headerStack.trailingAnchor constraintLessThanOrEqualToAnchor:_headerRowView.trailingAnchor],

		// Browse container
		[_browseContainer.topAnchor constraintEqualToAnchor:_headerRowView.bottomAnchor constant:12],
		[_browseContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:80],
		[_browseContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-80],
		[_browseContainer.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-22],

		[_providerCard.topAnchor constraintEqualToAnchor:_browseContainer.topAnchor],
		[_providerCard.leadingAnchor constraintEqualToAnchor:_browseContainer.leadingAnchor],
		[_providerCard.trailingAnchor constraintEqualToAnchor:_browseContainer.trailingAnchor],
		[_providerCard.heightAnchor constraintEqualToConstant:82],

		[_providerBadgeView.leadingAnchor constraintEqualToAnchor:_providerCard.leadingAnchor constant:20],
		[_providerBadgeView.centerYAnchor constraintEqualToAnchor:_providerCard.centerYAnchor],
		[_providerBadgeView.widthAnchor constraintEqualToConstant:46],
		[_providerBadgeView.heightAnchor constraintEqualToConstant:46],

		[providerIcon.centerXAnchor constraintEqualToAnchor:_providerBadgeView.centerXAnchor],
		[providerIcon.centerYAnchor constraintEqualToAnchor:_providerBadgeView.centerYAnchor],

		[_providerTitleLabel.topAnchor constraintEqualToAnchor:_providerBadgeView.topAnchor constant:1],
		[_providerTitleLabel.leadingAnchor constraintEqualToAnchor:_providerBadgeView.trailingAnchor constant:16],
		[_providerTitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_refreshButton.leadingAnchor constant:-16],

		[_statusDotView.leadingAnchor constraintEqualToAnchor:_providerTitleLabel.leadingAnchor],
		[_statusDotView.centerYAnchor constraintEqualToAnchor:_providerStatusLabel.centerYAnchor],
		[_statusDotView.widthAnchor constraintEqualToConstant:9],
		[_statusDotView.heightAnchor constraintEqualToConstant:9],

		[_providerStatusLabel.topAnchor constraintEqualToAnchor:_providerTitleLabel.bottomAnchor constant:4],
		[_providerStatusLabel.leadingAnchor constraintEqualToAnchor:_statusDotView.trailingAnchor constant:8],
		[_providerStatusLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_refreshButton.leadingAnchor constant:-16],

		[_signOutButton.trailingAnchor constraintEqualToAnchor:_providerCard.trailingAnchor constant:-20],
		[_signOutButton.centerYAnchor constraintEqualToAnchor:_providerCard.centerYAnchor],
		[_signOutButton.heightAnchor constraintEqualToConstant:42],

		[_refreshButton.trailingAnchor constraintEqualToAnchor:_signOutButton.leadingAnchor constant:-10],
		[_refreshButton.centerYAnchor constraintEqualToAnchor:_providerCard.centerYAnchor],
		[_refreshButton.heightAnchor constraintEqualToConstant:42],

		[_browserCard.topAnchor constraintEqualToAnchor:_providerCard.bottomAnchor constant:16],
		[_browserCard.leadingAnchor constraintEqualToAnchor:_browseContainer.leadingAnchor],
		[_browserCard.trailingAnchor constraintEqualToAnchor:_browseContainer.trailingAnchor],
		[_browserCard.bottomAnchor constraintEqualToAnchor:_footerCaptionLabel.topAnchor constant:-12],

		[_tableHeaderBar.topAnchor constraintEqualToAnchor:_browserCard.topAnchor],
		[_tableHeaderBar.leadingAnchor constraintEqualToAnchor:_browserCard.leadingAnchor],
		[_tableHeaderBar.trailingAnchor constraintEqualToAnchor:_browserCard.trailingAnchor],
		[_tableHeaderBar.heightAnchor constraintEqualToConstant:46],

		[nameColLabel.leadingAnchor constraintEqualToAnchor:_tableHeaderBar.leadingAnchor constant:24],
		[nameColLabel.centerYAnchor constraintEqualToAnchor:_tableHeaderBar.centerYAnchor],

		[_pathSummaryLabel.leadingAnchor constraintEqualToAnchor:nameColLabel.trailingAnchor constant:16],
		[_pathSummaryLabel.centerYAnchor constraintEqualToAnchor:_tableHeaderBar.centerYAnchor],
		[_pathSummaryLabel.trailingAnchor constraintLessThanOrEqualToAnchor:sizeColLabel.leadingAnchor constant:-20],

		[sizeColLabel.trailingAnchor constraintEqualToAnchor:_tableHeaderBar.trailingAnchor constant:-28],
		[sizeColLabel.centerYAnchor constraintEqualToAnchor:_tableHeaderBar.centerYAnchor],

		[headerDivider.leadingAnchor constraintEqualToAnchor:_tableHeaderBar.leadingAnchor],
		[headerDivider.trailingAnchor constraintEqualToAnchor:_tableHeaderBar.trailingAnchor],
		[headerDivider.bottomAnchor constraintEqualToAnchor:_tableHeaderBar.bottomAnchor],

		[_browserTableView.topAnchor constraintEqualToAnchor:_tableHeaderBar.bottomAnchor],
		[_browserTableView.leadingAnchor constraintEqualToAnchor:_browserCard.leadingAnchor],
		[_browserTableView.trailingAnchor constraintEqualToAnchor:_browserCard.trailingAnchor],
		[_browserTableView.bottomAnchor constraintEqualToAnchor:_browserCard.bottomAnchor],

		[_stateOverlayView.centerXAnchor constraintEqualToAnchor:_browserTableView.centerXAnchor],
		[_stateOverlayView.centerYAnchor constraintEqualToAnchor:_browserTableView.centerYAnchor constant:-8],
		[_stateOverlayView.widthAnchor constraintLessThanOrEqualToAnchor:_browserCard.widthAnchor constant:-120],

		[_loadingSpinner.topAnchor constraintEqualToAnchor:_stateOverlayView.topAnchor],
		[_loadingSpinner.centerXAnchor constraintEqualToAnchor:_stateOverlayView.centerXAnchor],

		[_stateIconView.centerXAnchor constraintEqualToAnchor:_stateOverlayView.centerXAnchor],
		[_stateIconView.centerYAnchor constraintEqualToAnchor:_loadingSpinner.centerYAnchor],
		[_stateIconView.widthAnchor constraintEqualToConstant:44],
		[_stateIconView.heightAnchor constraintEqualToConstant:44],

		[_stateTitleLabel.topAnchor constraintEqualToAnchor:_stateIconView.bottomAnchor constant:16],
		[_stateTitleLabel.leadingAnchor constraintEqualToAnchor:_stateOverlayView.leadingAnchor],
		[_stateTitleLabel.trailingAnchor constraintEqualToAnchor:_stateOverlayView.trailingAnchor],

		[_stateSubtitleLabel.topAnchor constraintEqualToAnchor:_stateTitleLabel.bottomAnchor constant:8],
		[_stateSubtitleLabel.leadingAnchor constraintEqualToAnchor:_stateOverlayView.leadingAnchor],
		[_stateSubtitleLabel.trailingAnchor constraintEqualToAnchor:_stateOverlayView.trailingAnchor],

		[stateButtons.topAnchor constraintEqualToAnchor:_stateSubtitleLabel.bottomAnchor constant:20],
		[stateButtons.centerXAnchor constraintEqualToAnchor:_stateOverlayView.centerXAnchor],
		[stateButtons.bottomAnchor constraintEqualToAnchor:_stateOverlayView.bottomAnchor],

		[_footerCaptionLabel.leadingAnchor constraintEqualToAnchor:_browseContainer.leadingAnchor],
		[_footerCaptionLabel.trailingAnchor constraintEqualToAnchor:_browseContainer.trailingAnchor],
		[_footerCaptionLabel.bottomAnchor constraintEqualToAnchor:_browseContainer.bottomAnchor],

		// Setup container
		[_setupContainer.topAnchor constraintEqualToAnchor:_headerRowView.bottomAnchor constant:16],
		[_setupContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:80],
		[_setupContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-80],
		[_setupContainer.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-42],

		[guideCard.topAnchor constraintEqualToAnchor:_setupContainer.topAnchor],
		[guideCard.leadingAnchor constraintEqualToAnchor:_setupContainer.leadingAnchor],
		[guideCard.widthAnchor constraintEqualToConstant:520],

		[guideIcon.topAnchor constraintEqualToAnchor:guideCard.topAnchor constant:28],
		[guideIcon.leadingAnchor constraintEqualToAnchor:guideCard.leadingAnchor constant:28],
		[guideIcon.widthAnchor constraintEqualToConstant:42],
		[guideIcon.heightAnchor constraintEqualToConstant:42],

		[guideTitle.centerYAnchor constraintEqualToAnchor:guideIcon.centerYAnchor],
		[guideTitle.leadingAnchor constraintEqualToAnchor:guideIcon.trailingAnchor constant:14],
		[guideTitle.trailingAnchor constraintEqualToAnchor:guideCard.trailingAnchor constant:-28],

		[guideBody.topAnchor constraintEqualToAnchor:guideIcon.bottomAnchor constant:20],
		[guideBody.leadingAnchor constraintEqualToAnchor:guideCard.leadingAnchor constant:28],
		[guideBody.trailingAnchor constraintEqualToAnchor:guideCard.trailingAnchor constant:-28],
		[guideBody.bottomAnchor constraintEqualToAnchor:guideCard.bottomAnchor constant:-28],

		[formCard.topAnchor constraintEqualToAnchor:_setupContainer.topAnchor],
		[formCard.leadingAnchor constraintEqualToAnchor:guideCard.trailingAnchor constant:36],
		[formCard.trailingAnchor constraintEqualToAnchor:_setupContainer.trailingAnchor],

		[formHeader.topAnchor constraintEqualToAnchor:formCard.topAnchor constant:26],
		[formHeader.leadingAnchor constraintEqualToAnchor:formCard.leadingAnchor constant:28],

		[formStack.topAnchor constraintEqualToAnchor:formHeader.bottomAnchor constant:18],
		[formStack.leadingAnchor constraintEqualToAnchor:formCard.leadingAnchor constant:28],
		[formStack.trailingAnchor constraintEqualToAnchor:formCard.trailingAnchor constant:-28],
		[formStack.bottomAnchor constraintEqualToAnchor:formCard.bottomAnchor constant:-28],

		[_connectSpinner.centerYAnchor constraintEqualToAnchor:_connectButton.centerYAnchor],
		[_connectSpinner.trailingAnchor constraintEqualToAnchor:_connectButton.trailingAnchor constant:-20]
	]];

	[self applyAppearance];
}

- (void)applyAppearance
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	UIColor *surface = TSGlassSurfaceColor(dark);
	UIColor *border = TSGlassHairlineColor(dark);

	_providerCard.backgroundColor = surface;
	_providerCard.layer.borderColor = border.CGColor;

	_browserCard.backgroundColor = surface;
	_browserCard.layer.borderColor = border.CGColor;

	UIView *guideCard = [_setupContainer viewWithTag:9302];
	guideCard.backgroundColor = surface;
	guideCard.layer.borderColor = border.CGColor;

	UIView *formCard = [_setupContainer viewWithTag:9303];
	formCard.backgroundColor = surface;
	formCard.layer.borderColor = border.CGColor;

	UIView *divider = [_tableHeaderBar viewWithTag:9301];
	divider.backgroundColor = TSGlassDividerColor(dark);
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self applyAppearance];
	[_browserTableView reloadData];
}

- (void)syncHeaderBreadcrumbs
{
	NSArray<UIViewController *> *vcs = self.navigationController.viewControllers;
	if(_isRoot || vcs.count <= 1)
	{
		_backButton.hidden = YES;
		_titleLabel.text = @"Cloud";
		_breadcrumbLabel.hidden = YES;
	}
	else
	{
		_backButton.hidden = NO;
		_titleLabel.text = self.navigationItem.title ?: @"Folder";
		NSMutableArray<NSString *> *parts = [NSMutableArray array];
		for(UIViewController *vc in vcs)
		{
			NSString *t = vc.navigationItem.title ?: vc.title;
			if(t.length) [parts addObject:t];
		}
		_breadcrumbLabel.text = [parts componentsJoinedByString:@"  ›  "];
		_breadcrumbLabel.hidden = NO;
	}
}

- (void)syncUIState
{
	[self syncHeaderBreadcrumbs];

	_browseContainer.hidden = !_browsing;
	_setupContainer.hidden = _browsing;

	if(_browsing)
	{
		_providerTitleLabel.text = [self providerDisplaySubtitle];
		_signOutButton.hidden = !_isRoot;

		NSString *path = _directoryURL.path.length ? _directoryURL.path : @"/";
		_pathSummaryLabel.text = [NSString stringWithFormat:@"%@", path];
		_footerCaptionLabel.text = [NSString stringWithFormat:@"Connected to %@ as %@ • Showing folders, .ipa, and .tipa files (read-only)", _client.baseURL.host ?: @"", _client.username ?: @""];

		if(_listingError.length > 0)
		{
			_statusDotView.backgroundColor = [UIColor systemRedColor];
			_providerStatusLabel.text = [NSString stringWithFormat:@"Connection error • %@", _listingError];
		}
		else if(_loading)
		{
			_statusDotView.backgroundColor = TSGlassAccentColor();
			_providerStatusLabel.text = [NSString stringWithFormat:@"Refreshing %@…", _client.baseURL.host ?: @"WebDAV"];
		}
		else
		{
			_statusDotView.backgroundColor = [UIColor colorWithRed:0.22 green:0.82 blue:0.48 alpha:1.0];
			_providerStatusLabel.text = [NSString stringWithFormat:@"Connected as %@", _client.username ?: @"user"];
		}

		[self updateEmptyState];
	}
	else
	{
		[_urlFieldControl setTitle:@"WebDAV URL" valueText:(_draftURL.length ? _draftURL : @"Required") isFilled:(_draftURL.length > 0)];
		[_userFieldControl setTitle:@"User ID" valueText:(_draftUser.length ? _draftUser : @"Required") isFilled:(_draftUser.length > 0)];
		[_passwordFieldControl setTitle:@"Apps Password" valueText:(_draftPassword.length ? @"Entered" : @"Required") isFilled:(_draftPassword.length > 0)];
		[_connectButton setTitle:(_connecting ? @"Testing Connection…" : @"Test and Connect") symbolName:@"checkmark.icloud.fill"];
		_connectButton.enabled = !_connecting;
		if(_connecting) [_connectSpinner startAnimating];
		else [_connectSpinner stopAnimating];
	}
}

- (void)installClientForAccount:(TSCloudAccount *)account
{
	NSURL *baseURL = account.baseURL;
	NSString *username = account.username;
	[_client invalidate];
	_client = [[TSWebDAVClient alloc] initWithBaseURL:baseURL username:username passwordProvider:^NSString *{
		return account.savedPassword;
	}];
}

- (void)updateEmptyState
{
	if(!_browsing)
	{
		_stateOverlayView.hidden = YES;
		_browserTableView.hidden = YES;
		return;
	}

	if(_items.count > 0 && !_listingError.length)
	{
		_stateOverlayView.hidden = YES;
		_browserTableView.hidden = NO;
		[_loadingSpinner stopAnimating];
		return;
	}

	_stateOverlayView.hidden = NO;
	_browserTableView.hidden = (_items.count == 0);

	if(_loading && _items.count == 0)
	{
		[_loadingSpinner startAnimating];
		_stateIconView.hidden = YES;
		_stateTitleLabel.text = @"Loading Folder";
		_stateSubtitleLabel.text = [NSString stringWithFormat:@"Reading directory contents from %@…", _client.baseURL.host ?: @"WebDAV server"];
		_stateRetryButton.hidden = YES;
		_stateReauthButton.hidden = YES;
	}
	else if(_listingError.length > 0)
	{
		[_loadingSpinner stopAnimating];
		_stateIconView.hidden = NO;
		_stateIconView.image = TSGlassSymbolImage(@"exclamationmark.triangle.fill", 38, UIImageSymbolWeightMedium);
		_stateIconView.tintColor = [UIColor systemOrangeColor];
		_stateTitleLabel.text = @"Could Not Load Directory";
		_stateSubtitleLabel.text = _listingError;
		_stateRetryButton.hidden = NO;
		_stateReauthButton.hidden = !_isRoot;
	}
	else
	{
		[_loadingSpinner stopAnimating];
		_stateIconView.hidden = NO;
		_stateIconView.image = TSGlassSymbolImage(@"folder", 38, UIImageSymbolWeightMedium);
		_stateIconView.tintColor = TSGlassAccentColor();
		_stateTitleLabel.text = @"No IPA or TIPA Files";
		_stateSubtitleLabel.text = @"This folder has no subfolders, .ipa, or .tipa files. Upload archives from your computer and press Refresh.";
		_stateRetryButton.hidden = NO;
		_stateReauthButton.hidden = YES;
	}
}

- (void)removeOrphanedArchives
{
	NSFileManager *manager = [NSFileManager defaultManager];
	NSString *temporary = NSTemporaryDirectory();
	for(NSString *name in [manager contentsOfDirectoryAtPath:temporary error:nil])
	{
		if(![name hasPrefix:@"cloud-"]) continue;
		NSString *extension = name.pathExtension.lowercaseString;
		if(![extension isEqualToString:@"ipa"] && ![extension isEqualToString:@"tipa"]) continue;
		NSString *path = [temporary stringByAppendingPathComponent:name];
		if(_activeTempPath && [path isEqualToString:_activeTempPath]) continue;
		[manager removeItemAtPath:path error:nil];
	}
}

- (void)reloadListingForced:(BOOL)forced
{
	if(!_browsing || !_client || !_directoryURL || _downloadInProgress) return;
	if(_loading && !forced) return;

	_loading = YES;
	_listingError = nil;
	_listGeneration += 1;
	NSInteger generation = _listGeneration;
	[self syncUIState];

	__weak typeof(self) weakSelf = self;
	NSURL *directory = _directoryURL;
	[_client listDirectoryAtURL:directory completion:^(NSArray<TSWebDAVItem *> *items, NSError *error) {
		dispatch_async(dispatch_get_main_queue(), ^{
			TSCloudViewController *strongSelf = weakSelf;
			if(!strongSelf || generation != strongSelf->_listGeneration) return;
			strongSelf->_loading = NO;
			BOOL cancelled = [error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorCancelled;
			if(cancelled)
			{
				[strongSelf syncUIState];
				return;
			}
			if(error)
			{
				strongSelf->_listingError = error.localizedDescription;
				strongSelf->_items = @[];
				[strongSelf syncUIState];
				[strongSelf->_browserTableView reloadData];
				return;
			}
			strongSelf->_listingError = nil;
			strongSelf->_items = items ?: @[];
			[strongSelf syncUIState];
			[strongSelf->_browserTableView reloadData];
		});
	}];
}

- (void)backTapped
{
	[self.navigationController popViewControllerAnimated:YES];
}

- (void)refreshTapped
{
	[self reloadListingForced:YES];
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
	return _browsing ? (NSInteger)_items.count : 0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
	TSCloudBrowserRowCell *cell = [tableView dequeueReusableCellWithIdentifier:@"CloudRow" forIndexPath:indexPath];
	TSWebDAVItem *item = _items[(NSUInteger)indexPath.row];
	NSString *detail = item.directory ? @"Folder" : (item.size >= 0 ? TSCloudByteString(item.size) : @"Size unknown");
	BOOL isLast = ((NSUInteger)indexPath.row + 1 == _items.count);
	[cell configureWithName:item.name detailText:detail isDirectory:item.directory isLastRow:isLast];
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	if(!_browsing || _downloadInProgress || indexPath.row >= (NSInteger)_items.count) return;

	TSWebDAVItem *item = _items[(NSUInteger)indexPath.row];
	if(item.directory)
	{
		TSCloudViewController *child = [[TSCloudViewController alloc] initWithDirectoryURL:item.url client:_client];
		child.navigationItem.title = item.name;
		[self.navigationController pushViewController:child animated:YES];
	}
	else
	{
		[self downloadItem:item];
	}
}

#pragma mark - WebDAV Setup Actions

- (void)editURL
{
	[self editTextWithTitle:@"WebDAV URL" message:@"Example: https://example.infini-cloud.net/dav/" placeholder:@"https://example.infini-cloud.net/dav/" text:_draftURL secure:NO keyboard:UIKeyboardTypeURL contentType:UITextContentTypeURL completion:^(NSString *value) {
		self->_draftURL = value;
		[self syncUIState];
	}];
}

- (void)editUser
{
	[self editTextWithTitle:@"User ID" message:@"For InfiniCLOUD this is the user ID from My Page, not an email alias unless that is the ID." placeholder:@"User ID" text:_draftUser secure:NO keyboard:UIKeyboardTypeDefault contentType:UITextContentTypeUsername completion:^(NSString *value) {
		self->_draftUser = value;
		[self syncUIState];
	}];
}

- (void)editPassword
{
	[self editTextWithTitle:@"Apps Password" message:@"Use the Apps password from My Page. It is not your login password. Leave this blank to keep a password you already entered." placeholder:@"Apps Password" text:nil secure:YES keyboard:UIKeyboardTypeDefault contentType:UITextContentTypePassword completion:^(NSString *value) {
		if(value.length > 0) self->_draftPassword = value;
		[self syncUIState];
	}];
}

- (void)editTextWithTitle:(NSString *)title message:(NSString *)message placeholder:(NSString *)placeholder text:(NSString *)text secure:(BOOL)secure keyboard:(UIKeyboardType)keyboard contentType:(UITextContentType)contentType completion:(void (^)(NSString *value))completion
{
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	__block UITextField *field = nil;
	[alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
		field = textField;
		textField.placeholder = placeholder;
		textField.secureTextEntry = secure;
		textField.keyboardType = keyboard;
		textField.textContentType = contentType;
		textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
		textField.autocorrectionType = UITextAutocorrectionTypeNo;
		textField.spellCheckingType = UITextSpellCheckingTypeNo;
		if(!secure) textField.text = text;
	}];
	[alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		NSString *value = field.text ?: @"";
		if(!secure) value = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
		if(completion) completion(value);
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)connectTapped
{
	if(_connecting) return;
	NSError *urlError = nil;
	NSURL *baseURL = [TSWebDAVClient HTTPSURLFromUserString:_draftURL error:&urlError];
	if(!baseURL)
	{
		[self presentTitle:@"WebDAV URL" message:urlError.localizedDescription retryItem:nil];
		return;
	}
	if(_draftUser.length == 0 || _draftPassword.length == 0)
	{
		[self presentTitle:@"Connection" message:@"Enter the WebDAV URL, user ID, and Apps password." retryItem:nil];
		return;
	}

	_connecting = YES;
	[self syncUIState];
	[_client invalidate];

	__weak typeof(self) weakSelf = self;
	NSString *username = [_draftUser copy];
	NSString *password = [_draftPassword copy];
	TSWebDAVClient *client = [[TSWebDAVClient alloc] initWithBaseURL:baseURL username:username passwordProvider:^NSString *{
		return password;
	}];
	_client = client;

	NSURL *directory = [TSWebDAVClient directoryURLFromURL:baseURL];
	__weak TSWebDAVClient *testedClient = client;
	[client listDirectoryAtURL:directory completion:^(NSArray<TSWebDAVItem *> *items, NSError *error) {
		dispatch_async(dispatch_get_main_queue(), ^{
			TSCloudViewController *strongSelf = weakSelf;
			if(!strongSelf || strongSelf->_client != testedClient) return;
			strongSelf->_connecting = NO;
			if(error)
			{
				[strongSelf->_client invalidate];
				strongSelf->_client = nil;
				[strongSelf syncUIState];
				[strongSelf presentTitle:@"Could Not Connect" message:error.localizedDescription retryItem:nil];
				return;
			}

			NSError *saveError = nil;
			TSCloudAccount *account = [TSCloudAccount savedAccount];
			if(![account saveWithURLString:baseURL.absoluteString username:username password:password error:&saveError])
			{
				[strongSelf->_client invalidate];
				strongSelf->_client = nil;
				[strongSelf syncUIState];
				[strongSelf presentTitle:@"Could Not Save" message:saveError.localizedDescription retryItem:nil];
				return;
			}

			strongSelf->_draftPassword = nil;
			[strongSelf installClientForAccount:account];
			[strongSelf beginBrowsingDirectory:directory items:items];
		});
	}];
}

- (void)beginBrowsingDirectory:(NSURL *)directory items:(NSArray<TSWebDAVItem *> *)items
{
	_browsing = YES;
	_directoryURL = directory;
	_items = items ?: @[];
	_listingError = nil;
	_loading = NO;
	[self syncUIState];
	[_browserTableView reloadData];
}

- (void)signOutTapped
{
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Sign Out" message:@"The Apps password will be removed from this Apple TV. The WebDAV URL and user ID stay filled in so you can connect again." preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	__weak typeof(self) weakSelf = self;
	[alert addAction:[UIAlertAction actionWithTitle:@"Sign Out" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		[weakSelf signOut];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)signOut
{
	NSError *error = nil;
	if(![TSCloudAccount logoutWithError:&error])
	{
		[self presentTitle:@"Could Not Sign Out" message:error.localizedDescription retryItem:nil];
		return;
	}

	_downloadInProgress = NO;
	_connecting = NO;
	_loading = NO;
	_listGeneration += 1;
	if(_activeTempPath && !_installInProgress)
	{
		[[NSFileManager defaultManager] removeItemAtPath:_activeTempPath error:nil];
		_activeTempPath = nil;
	}
	[_client cancelDownload];
	[_client invalidate];
	_client = nil;
	_draftPassword = nil;
	_items = @[];
	_browsing = NO;
	_listingError = nil;
	TSCloudAccount *account = [TSCloudAccount savedAccount];
	_draftURL = account.baseURLString;
	_draftUser = account.username;
	[self.navigationController popToRootViewControllerAnimated:YES];
	[self syncUIState];
	[_browserTableView reloadData];
	if(_downloadPanel.presentingViewController) [_downloadPanel dismissViewControllerAnimated:YES completion:nil];
	_downloadPanel = nil;
}

#pragma mark - Download & Install Handoff

- (NSString *)providerDisplaySubtitle
{
	NSString *host = _client.baseURL.host ?: @"";
	if([host.lowercaseString containsString:@"infini-cloud"])
	{
		return @"InfiniCLOUD · WebDAV";
	}
	return host.length ? [NSString stringWithFormat:@"%@ · WebDAV", host] : @"WebDAV";
}

- (void)downloadItem:(TSWebDAVItem *)item
{
	if(_downloadInProgress || _installInProgress) return;
	NSString *extension = item.url.pathExtension.lowercaseString;
	if(item.directory || (![extension isEqualToString:@"ipa"] && ![extension isEqualToString:@"tipa"])) return;
	if(![TSWebDAVClient isURL:item.url allowedForBaseURL:_client.baseURL])
	{
		[self presentTitle:@"Download Failed" message:@"That file is outside the connected WebDAV folder." retryItem:nil];
		return;
	}

	TSCloudDownloadViewController *panel = [[TSCloudDownloadViewController alloc] initWithFileName:item.name subtitle:[self providerDisplaySubtitle] expectedSize:item.size];
	_downloadPanel = panel;

	__weak typeof(self) weakSelf = self;
	panel.onCancel = ^{
		[weakSelf cancelActiveDownload];
	};
	panel.onRetry = ^{
		TSCloudViewController *strongSelf = weakSelf;
		if(!strongSelf || strongSelf->_downloadInProgress) return;
		[strongSelf->_downloadPanel resetForRetryWithExpectedSize:item.size];
		[strongSelf startDownloadForItem:item extension:extension];
	};
	panel.onClose = ^{
		TSCloudViewController *strongSelf = weakSelf;
		if(!strongSelf) return;
		TSCloudDownloadViewController *presented = strongSelf->_downloadPanel;
		strongSelf->_downloadPanel = nil;
		if(presented.presentingViewController)
		{
			[presented dismissViewControllerAnimated:YES completion:nil];
		}
	};

	[self presentViewController:panel animated:YES completion:^{
		[weakSelf startDownloadForItem:item extension:extension];
	}];
}

- (void)startDownloadForItem:(TSWebDAVItem *)item extension:(NSString *)extension
{
	if(_downloadInProgress || _installInProgress) return;
	NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"cloud-%@.%@", NSUUID.UUID.UUIDString, extension]];
	_downloadInProgress = YES;
	_activeTempPath = path;

	__weak typeof(self) weakSelf = self;
	[_client downloadURL:item.url toDestination:[NSURL fileURLWithPath:path] detailedProgress:^(TSSegmentedDownloadProgress *progress) {
		dispatch_async(dispatch_get_main_queue(), ^{
			TSCloudViewController *strongSelf = weakSelf;
			if(!strongSelf || !strongSelf->_downloadInProgress) return;
			[strongSelf->_downloadPanel updateWithProgress:progress];
		});
	} completion:^(NSError *error) {
		dispatch_async(dispatch_get_main_queue(), ^{
			[weakSelf finishDownloadOfItem:item path:path error:error];
		});
	}];
}

- (void)cancelActiveDownload
{
	[_client cancelDownload];
}

- (void)finishDownloadOfItem:(TSWebDAVItem *)item path:(NSString *)path error:(NSError *)error
{
	if(!_downloadInProgress) return;
	_downloadInProgress = NO;

	BOOL cancelled = [error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorCancelled;
	if(error && !cancelled)
	{
		[[NSFileManager defaultManager] removeItemAtPath:path error:nil];
		if([_activeTempPath isEqualToString:path]) _activeTempPath = nil;
		[_downloadPanel showFailureWithMessage:error.localizedDescription];
		return;
	}

	__weak typeof(self) weakSelf = self;
	void (^afterDismiss)(void) = ^{
		TSCloudViewController *strongSelf = weakSelf;
		if(!strongSelf)
		{
			[[NSFileManager defaultManager] removeItemAtPath:path error:nil];
			return;
		}
		strongSelf->_downloadPanel = nil;
		if(error)
		{
			[[NSFileManager defaultManager] removeItemAtPath:path error:nil];
			if([strongSelf->_activeTempPath isEqualToString:path]) strongSelf->_activeTempPath = nil;
			return;
		}
		[strongSelf handOffInstallAtPath:path];
	};

	TSCloudDownloadViewController *panel = _downloadPanel;
	if(panel.presentingViewController)
	{
		[panel dismissViewControllerAnimated:YES completion:afterDismiss];
	}
	else
	{
		afterDismiss();
	}
}

- (void)handOffInstallAtPath:(NSString *)path
{
	_installInProgress = YES;
	NSString *installPath = [path copy];
	__weak typeof(self) weakSelf = self;
	dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
		[TSInstallationController presentInstallationAlertIfEnabledForFile:installPath isRemoteInstall:YES completion:^(BOOL success, NSError *installError) {
			[[NSFileManager defaultManager] removeItemAtPath:installPath error:nil];
			dispatch_async(dispatch_get_main_queue(), ^{
				TSCloudViewController *strongSelf = weakSelf;
				if(strongSelf)
				{
					strongSelf->_installInProgress = NO;
					if([strongSelf->_activeTempPath isEqualToString:installPath]) strongSelf->_activeTempPath = nil;
				}
				(void)success;
				(void)installError;
			});
		}];
	});
}

- (void)presentTitle:(NSString *)title message:(NSString *)message retryItem:(TSWebDAVItem *)item
{
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	__weak typeof(self) weakSelf = self;
	if(item)
	{
		[alert addAction:[UIAlertAction actionWithTitle:@"Retry" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			[weakSelf downloadItem:item];
		}]];
	}
	[alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

@end
