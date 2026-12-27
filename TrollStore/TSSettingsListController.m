#import "TSSettingsListController.h"
#import "TSGlassUI.h"
#import <TSUtil.h>
#import <TSPresentationDelegate.h>
#import "TSInstallationController.h"

extern NSUserDefaults *trollStoreUserDefaults(void);

#pragma mark - Sidebar Category Button

@interface TSSettingsSidebarButton : UIControl
@property (nonatomic, assign) BOOL activeCategory;
- (instancetype)initWithTitle:(NSString *)title subtitle:(NSString *)subtitle symbolName:(NSString *)symbolName;
- (void)setSubtitle:(NSString *)subtitle;
- (void)refreshAppearance;
@end

@implementation TSSettingsSidebarButton
{
	UIView *_bgView;
	UIView *_activeBar;
	UIImageView *_iconView;
	UILabel *_titleLabel;
	UILabel *_subtitleLabel;
}

- (instancetype)initWithTitle:(NSString *)title subtitle:(NSString *)subtitle symbolName:(NSString *)symbolName
{
	self = [super initWithFrame:CGRectZero];
	if(self)
	{
		self.translatesAutoresizingMaskIntoConstraints = NO;

		_bgView = [UIView new];
		_bgView.translatesAutoresizingMaskIntoConstraints = NO;
		_bgView.userInteractionEnabled = NO;
		_bgView.layer.cornerRadius = 16;
		_bgView.layer.borderWidth = 1.0;
		[self addSubview:_bgView];

		_activeBar = [UIView new];
		_activeBar.translatesAutoresizingMaskIntoConstraints = NO;
		_activeBar.userInteractionEnabled = NO;
		_activeBar.layer.cornerRadius = 2.0;
		_activeBar.backgroundColor = TSGlassAccentColor();
		[self addSubview:_activeBar];

		_iconView = [[UIImageView alloc] initWithImage:TSGlassSymbolImage(symbolName, 22, UIImageSymbolWeightMedium)];
		_iconView.translatesAutoresizingMaskIntoConstraints = NO;
		_iconView.contentMode = UIViewContentModeScaleAspectFit;

		_titleLabel = [UILabel new];
		_titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightSemibold];
		_titleLabel.text = title;

		_subtitleLabel = [UILabel new];
		_subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_subtitleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightRegular];
		_subtitleLabel.text = subtitle;

		[self addSubview:_iconView];
		[self addSubview:_titleLabel];
		[self addSubview:_subtitleLabel];

		[NSLayoutConstraint activateConstraints:@[
			[_bgView.topAnchor constraintEqualToAnchor:self.topAnchor],
			[_bgView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
			[_bgView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
			[_bgView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],

			[_activeBar.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
			[_activeBar.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
			[_activeBar.widthAnchor constraintEqualToConstant:4],
			[_activeBar.heightAnchor constraintEqualToConstant:28],

			[_iconView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:22],
			[_iconView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
			[_iconView.widthAnchor constraintEqualToConstant:28],
			[_iconView.heightAnchor constraintEqualToConstant:28],

			[_titleLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:14],
			[_titleLabel.leadingAnchor constraintEqualToAnchor:_iconView.trailingAnchor constant:16],
			[_titleLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-18],

			[_subtitleLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:2],
			[_subtitleLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
			[_subtitleLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-18],
			[_subtitleLabel.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-14]
		]];

		UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTrigger)];
		tap.allowedPressTypes = @[@(UIPressTypeSelect)];
		[self addGestureRecognizer:tap];

		[self refreshAppearance];
	}
	return self;
}

- (void)setSubtitle:(NSString *)subtitle
{
	_subtitleLabel.text = subtitle;
}

- (void)setActiveCategory:(BOOL)activeCategory
{
	_activeCategory = activeCategory;
	[self refreshAppearance];
}

- (BOOL)canBecomeFocused
{
	return !self.hidden && self.userInteractionEnabled;
}

- (void)handleTrigger
{
	[self sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self refreshAppearance];
}

- (void)refreshAppearance
{
	BOOL focused = self.isFocused;
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;

	_activeBar.hidden = !_activeCategory || focused;

	if(focused)
	{
		_bgView.backgroundColor = dark ? [UIColor colorWithRed:0.12 green:0.25 blue:0.42 alpha:0.92] : [UIColor colorWithWhite:1.0 alpha:0.96];
		_bgView.layer.borderColor = TSGlassFocusRingColor().CGColor;
		_bgView.layer.borderWidth = 2.0;
		_titleLabel.textColor = UIColor.labelColor;
		_subtitleLabel.textColor = UIColor.secondaryLabelColor;
		_iconView.tintColor = TSGlassAccentColor();
		self.layer.shadowColor = UIColor.blackColor.CGColor;
		self.layer.shadowOpacity = 0.32f;
		self.layer.shadowRadius = 14.0f;
		self.layer.shadowOffset = CGSizeMake(0, 6);
	}
	else if(_activeCategory)
	{
		_bgView.backgroundColor = dark ? [UIColor colorWithRed:0.09 green:0.17 blue:0.28 alpha:0.62] : [UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:0.12];
		_bgView.layer.borderColor = [TSGlassAccentColor() colorWithAlphaComponent:0.42].CGColor;
		_bgView.layer.borderWidth = 1.0;
		_titleLabel.textColor = UIColor.labelColor;
		_subtitleLabel.textColor = UIColor.secondaryLabelColor;
		_iconView.tintColor = TSGlassAccentColor();
		self.layer.shadowOpacity = 0.0f;
	}
	else
	{
		_bgView.backgroundColor = TSGlassSurfaceColor(dark);
		_bgView.layer.borderColor = TSGlassHairlineColor(dark).CGColor;
		_bgView.layer.borderWidth = 1.0;
		_titleLabel.textColor = UIColor.labelColor;
		_subtitleLabel.textColor = UIColor.secondaryLabelColor;
		_iconView.tintColor = UIColor.secondaryLabelColor;
		self.layer.shadowOpacity = 0.0f;
	}
}

- (void)didUpdateFocusInContext:(UIFocusUpdateContext *)context withAnimationCoordinator:(UIFocusAnimationCoordinator *)coordinator
{
	[super didUpdateFocusInContext:context withAnimationCoordinator:coordinator];
	BOOL focused = (context.nextFocusedView == self);
	[coordinator addCoordinatedAnimations:^{
		self.transform = focused ? CGAffineTransformMakeScale(1.025, 1.025) : CGAffineTransformIdentity;
		[self refreshAppearance];
	} completion:nil];
}

@end

#pragma mark - Grouped Settings Row

@interface TSSettingsActionCard : UIControl
@property (nonatomic, assign) BOOL destructiveStyle;
@property (nonatomic, assign) BOOL showsSeparator;
- (instancetype)initWithTitle:(NSString *)title
                     subtitle:(NSString *)subtitle
                   symbolName:(NSString *)symbolName
                    badgeText:(NSString *)badgeText
                   badgeColor:(UIColor *)badgeColor
                  actionTitle:(NSString *)actionTitle;
- (void)setTitle:(NSString *)title
        subtitle:(NSString *)subtitle
       badgeText:(NSString *)badgeText
      badgeColor:(UIColor *)badgeColor
     actionTitle:(NSString *)actionTitle;
- (void)refreshAppearance;
@end

@implementation TSSettingsActionCard
{
	UIView *_focusHighlightView;
	UIImageView *_iconView;
	UILabel *_titleLabel;
	UILabel *_subtitleLabel;
	UIView *_badgeView;
	UILabel *_badgeLabel;
	UIView *_actionPill;
	UILabel *_actionLabel;
	UIView *_separatorView;
}

- (instancetype)initWithTitle:(NSString *)title
                     subtitle:(NSString *)subtitle
                   symbolName:(NSString *)symbolName
                    badgeText:(NSString *)badgeText
                   badgeColor:(UIColor *)badgeColor
                  actionTitle:(NSString *)actionTitle
{
	self = [super initWithFrame:CGRectZero];
	if(self)
	{
		self.translatesAutoresizingMaskIntoConstraints = NO;
		_showsSeparator = YES;

		_focusHighlightView = [UIView new];
		_focusHighlightView.translatesAutoresizingMaskIntoConstraints = NO;
		_focusHighlightView.userInteractionEnabled = NO;
		_focusHighlightView.layer.cornerRadius = 12;
		_focusHighlightView.layer.borderWidth = 0;
		[self addSubview:_focusHighlightView];

		_iconView = [[UIImageView alloc] initWithImage:TSGlassSymbolImage(symbolName, 24, UIImageSymbolWeightMedium)];
		_iconView.translatesAutoresizingMaskIntoConstraints = NO;
		_iconView.contentMode = UIViewContentModeScaleAspectFit;

		_titleLabel = [UILabel new];
		_titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_titleLabel.font = [UIFont systemFontOfSize:21 weight:UIFontWeightSemibold];

		_badgeView = [UIView new];
		_badgeView.translatesAutoresizingMaskIntoConstraints = NO;
		_badgeView.layer.cornerRadius = 7;
		_badgeView.layer.borderWidth = 0.8;

		_badgeLabel = [UILabel new];
		_badgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_badgeLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
		[_badgeView addSubview:_badgeLabel];

		UIStackView *titleRow = [[UIStackView alloc] initWithArrangedSubviews:@[_titleLabel, _badgeView]];
		titleRow.translatesAutoresizingMaskIntoConstraints = NO;
		titleRow.axis = UILayoutConstraintAxisHorizontal;
		titleRow.alignment = UIStackViewAlignmentCenter;
		titleRow.spacing = 12;

		_subtitleLabel = [UILabel new];
		_subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_subtitleLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightRegular];
		_subtitleLabel.numberOfLines = 2;

		_actionPill = [UIView new];
		_actionPill.translatesAutoresizingMaskIntoConstraints = NO;
		_actionPill.layer.cornerRadius = 15;
		_actionPill.layer.borderWidth = 0.8;

		_actionLabel = [UILabel new];
		_actionLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_actionLabel.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightSemibold];
		[_actionPill addSubview:_actionLabel];
		[_actionPill setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
		[_actionLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

		_separatorView = [UIView new];
		_separatorView.translatesAutoresizingMaskIntoConstraints = NO;
		_separatorView.userInteractionEnabled = NO;

		[self addSubview:_iconView];
		[self addSubview:titleRow];
		[self addSubview:_subtitleLabel];
		[self addSubview:_actionPill];
		[self addSubview:_separatorView];

		[NSLayoutConstraint activateConstraints:@[
			[_focusHighlightView.topAnchor constraintEqualToAnchor:self.topAnchor constant:4],
			[_focusHighlightView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-4],
			[_focusHighlightView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:6],
			[_focusHighlightView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-6],

			[_iconView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:24],
			[_iconView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
			[_iconView.widthAnchor constraintEqualToConstant:30],
			[_iconView.heightAnchor constraintEqualToConstant:30],

			[_badgeLabel.topAnchor constraintEqualToAnchor:_badgeView.topAnchor constant:3.5],
			[_badgeLabel.bottomAnchor constraintEqualToAnchor:_badgeView.bottomAnchor constant:-3.5],
			[_badgeLabel.leadingAnchor constraintEqualToAnchor:_badgeView.leadingAnchor constant:9],
			[_badgeLabel.trailingAnchor constraintEqualToAnchor:_badgeView.trailingAnchor constant:-9],

			[titleRow.topAnchor constraintEqualToAnchor:self.topAnchor constant:16],
			[titleRow.leadingAnchor constraintEqualToAnchor:_iconView.trailingAnchor constant:18],
			[titleRow.trailingAnchor constraintLessThanOrEqualToAnchor:_actionPill.leadingAnchor constant:-18],

			[_subtitleLabel.topAnchor constraintEqualToAnchor:titleRow.bottomAnchor constant:4],
			[_subtitleLabel.leadingAnchor constraintEqualToAnchor:titleRow.leadingAnchor],
			[_subtitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_actionPill.leadingAnchor constant:-18],
			[_subtitleLabel.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-16],

			[_actionPill.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
			[_actionPill.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-22],
			[_actionLabel.topAnchor constraintEqualToAnchor:_actionPill.topAnchor constant:9],
			[_actionLabel.bottomAnchor constraintEqualToAnchor:_actionPill.bottomAnchor constant:-9],
			[_actionLabel.leadingAnchor constraintEqualToAnchor:_actionPill.leadingAnchor constant:18],
			[_actionLabel.trailingAnchor constraintEqualToAnchor:_actionPill.trailingAnchor constant:-18],

			[_separatorView.leadingAnchor constraintEqualToAnchor:titleRow.leadingAnchor],
			[_separatorView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-22],
			[_separatorView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
			[_separatorView.heightAnchor constraintEqualToConstant:1.0]
		]];

		[self setTitle:title subtitle:subtitle badgeText:badgeText badgeColor:badgeColor actionTitle:actionTitle];

		UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTrigger)];
		tap.allowedPressTypes = @[@(UIPressTypeSelect)];
		[self addGestureRecognizer:tap];
	}
	return self;
}

- (void)setShowsSeparator:(BOOL)showsSeparator
{
	_showsSeparator = showsSeparator;
	_separatorView.hidden = !showsSeparator || self.isFocused;
}

- (void)setTitle:(NSString *)title
        subtitle:(NSString *)subtitle
       badgeText:(NSString *)badgeText
      badgeColor:(UIColor *)badgeColor
     actionTitle:(NSString *)actionTitle
{
	_titleLabel.text = title;
	_subtitleLabel.text = subtitle;
	_subtitleLabel.hidden = (subtitle.length == 0);
	_badgeLabel.text = badgeText;
	_badgeView.hidden = (badgeText.length == 0);
	if(badgeColor)
	{
		_badgeView.backgroundColor = [badgeColor colorWithAlphaComponent:0.18];
		_badgeView.layer.borderColor = [badgeColor colorWithAlphaComponent:0.40].CGColor;
		_badgeLabel.textColor = badgeColor;
	}
	else
	{
		_badgeView.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.16];
		_badgeView.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.26].CGColor;
		_badgeLabel.textColor = UIColor.secondaryLabelColor;
	}
	_actionLabel.text = actionTitle;
	_actionPill.hidden = (actionTitle.length == 0);
	[self refreshAppearance];
}

- (BOOL)canBecomeFocused
{
	return !self.hidden && self.userInteractionEnabled;
}

- (void)handleTrigger
{
	[self sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self refreshAppearance];
}

- (void)refreshAppearance
{
	BOOL focused = self.isFocused;
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;

	_separatorView.backgroundColor = TSGlassDividerColor(dark);
	_separatorView.hidden = !_showsSeparator || focused;

	if(focused)
	{
		_focusHighlightView.backgroundColor = _destructiveStyle
			? [UIColor systemRedColor]
			: [UIColor colorWithWhite:1.0 alpha:0.95];
		_focusHighlightView.layer.borderWidth = 2.0;
		_focusHighlightView.layer.borderColor = _destructiveStyle ? [UIColor colorWithWhite:1.0 alpha:0.7].CGColor : TSGlassFocusRingColor().CGColor;
		_titleLabel.textColor = _destructiveStyle ? UIColor.whiteColor : [UIColor colorWithRed:0.06 green:0.09 blue:0.15 alpha:1.0];
		_subtitleLabel.textColor = _destructiveStyle ? [UIColor colorWithWhite:1.0 alpha:0.86] : [UIColor colorWithRed:0.20 green:0.25 blue:0.32 alpha:1.0];
		_iconView.tintColor = _destructiveStyle ? UIColor.whiteColor : TSGlassAccentColor();
		_actionPill.backgroundColor = _destructiveStyle ? [UIColor colorWithWhite:1.0 alpha:0.22] : [UIColor colorWithRed:0.06 green:0.10 blue:0.16 alpha:0.10];
		_actionPill.layer.borderColor = _destructiveStyle ? [UIColor colorWithWhite:1.0 alpha:0.4].CGColor : [UIColor colorWithWhite:0.0 alpha:0.14].CGColor;
		_actionLabel.textColor = _destructiveStyle ? UIColor.whiteColor : [UIColor colorWithRed:0.06 green:0.09 blue:0.15 alpha:1.0];
	}
	else
	{
		_focusHighlightView.backgroundColor = _destructiveStyle
			? [UIColor colorWithRed:0.92 green:0.22 blue:0.22 alpha:0.12]
			: UIColor.clearColor;
		_focusHighlightView.layer.borderWidth = 0.0;
		_titleLabel.textColor = _destructiveStyle ? [UIColor colorWithRed:1.0 green:0.45 blue:0.42 alpha:1.0] : UIColor.labelColor;
		_subtitleLabel.textColor = UIColor.secondaryLabelColor;
		_iconView.tintColor = _destructiveStyle ? [UIColor colorWithRed:1.0 green:0.45 blue:0.42 alpha:1.0] : TSGlassAccentColor();
		_actionPill.backgroundColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.08] : [UIColor colorWithWhite:0.0 alpha:0.06];
		_actionPill.layer.borderColor = TSGlassHairlineColor(dark).CGColor;
		_actionLabel.textColor = UIColor.labelColor;
	}
}

- (void)didUpdateFocusInContext:(UIFocusUpdateContext *)context withAnimationCoordinator:(UIFocusAnimationCoordinator *)coordinator
{
	[super didUpdateFocusInContext:context withAnimationCoordinator:coordinator];
	BOOL focused = (context.nextFocusedView == self);
	[coordinator addCoordinatedAnimations:^{
		self.transform = focused ? CGAffineTransformMakeScale(1.014, 1.014) : CGAffineTransformIdentity;
		[self refreshAppearance];
	} completion:nil];
}

@end

#pragma mark - Grouped Section Container

@interface TSSettingsGroupBox : UIView
@property (nonatomic, strong, readonly) UIStackView *stackView;
@property (nonatomic, strong) NSArray<TSSettingsActionCard *> *rows;
- (void)syncRowSeparatorsAndVisibility;
@end

@implementation TSSettingsGroupBox

- (instancetype)initWithRows:(NSArray<TSSettingsActionCard *> *)rows
{
	self = [super initWithFrame:CGRectZero];
	if(self)
	{
		self.translatesAutoresizingMaskIntoConstraints = NO;
		self.layer.cornerRadius = 16;
		self.layer.borderWidth = 1.0;
		self.clipsToBounds = NO;
		_rows = [rows copy] ?: @[];

		_stackView = [UIStackView new];
		_stackView.translatesAutoresizingMaskIntoConstraints = NO;
		_stackView.axis = UILayoutConstraintAxisVertical;
		_stackView.spacing = 0;
		for(UIView *row in _rows)
		{
			[_stackView addArrangedSubview:row];
		}
		[self addSubview:_stackView];

		[NSLayoutConstraint activateConstraints:@[
			[_stackView.topAnchor constraintEqualToAnchor:self.topAnchor constant:4],
			[_stackView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-4],
			[_stackView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
			[_stackView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor]
		]];

		[self applyAppearance];
		[self syncRowSeparatorsAndVisibility];
	}
	return self;
}

- (void)applyAppearance
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	self.backgroundColor = TSGlassSurfaceColor(dark);
	self.layer.borderColor = TSGlassHairlineColor(dark).CGColor;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self applyAppearance];
}

- (void)syncRowSeparatorsAndVisibility
{
	NSMutableArray<TSSettingsActionCard *> *visibleRows = [NSMutableArray array];
	for(TSSettingsActionCard *row in _rows)
	{
		if(!row.hidden) [visibleRows addObject:row];
	}
	self.hidden = (visibleRows.count == 0);
	for(NSUInteger i = 0; i < visibleRows.count; i++)
	{
		visibleRows[i].showsSeparator = (i + 1 < visibleRows.count);
	}
}

@end

#pragma mark - TSSettingsListController

@implementation TSSettingsListController
{
	NSString *_newerVersion;
	NSString *_newerLdidVersion;
	BOOL _devModeEnabled;
	NSInteger _selectedSidebarIndex;

	NSArray<TSSettingsSidebarButton *> *_sidebarButtons;
	TSSettingsSidebarButton *_utilitiesSidebar;
	TSSettingsSidebarButton *_signingSidebar;
	TSSettingsSidebarButton *_persistenceSidebar;
	TSSettingsSidebarButton *_advancedSidebar;
	TSSettingsSidebarButton *_aboutSidebar;

	UIView *_deviceSummaryCard;
	UILabel *_deviceModelLabel;
	UILabel *_deviceStorageLabel;
	UILabel *_deviceStatusLabel;

	UIScrollView *_detailScrollView;
	UIStackView *_detailStack;
	NSArray<TSSettingsGroupBox *> *_groupBoxes;
	TSSettingsGroupBox *_alertsGroupBox;
	TSSettingsGroupBox *_utilitiesGroupBox;
	TSSettingsGroupBox *_signingGroupBox;
	TSSettingsGroupBox *_persistenceGroupBox;
	TSSettingsGroupBox *_advancedGroupBox;

	UIView *_utilitiesSectionAnchor;
	UIView *_signingSectionAnchor;
	UIView *_persistenceSectionAnchor;
	UIView *_advancedSectionAnchor;
	UIView *_aboutSectionAnchor;

	TSSettingsActionCard *_updateCard;
	TSSettingsActionCard *_devModeCard;
	TSSettingsActionCard *_respringCard;
	TSSettingsActionCard *_refreshCard;
	TSSettingsActionCard *_uicacheCard;
	TSSettingsActionCard *_transferCard;
	TSSettingsActionCard *_ldidCard;
	TSSettingsActionCard *_persistenceCard;
	TSSettingsActionCard *_installMethodCard;
	TSSettingsActionCard *_uninstallMethodCard;
	TSSettingsActionCard *_uninstallTrollStoreCard;

	UILabel *_aboutCreditsLabel;
	UILabel *_footerHintLabel;
}

- (void)viewDidLoad
{
	[super viewDidLoad];
	self.view.backgroundColor = UIColor.clearColor;

	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadSettings) name:UIApplicationWillEnterForegroundNotification object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadSettings) name:@"TrollStoreReloadSettingsNotification" object:nil];

	[self buildUI];
	[self refreshDynamicStates];
	[self fetchRemoteVersionsWithAlert:NO];
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated
{
	[super viewWillAppear:animated];
	[self refreshDynamicStates];
}

- (void)buildUI
{
	// Left sidebar column
	UIView *sidebarColumn = [UIView new];
	sidebarColumn.translatesAutoresizingMaskIntoConstraints = NO;
	[self.view addSubview:sidebarColumn];

	_utilitiesSidebar = [[TSSettingsSidebarButton alloc] initWithTitle:@"Utilities" subtitle:@"System Ready" symbolName:@"arrow.2.circlepath"];
	_signingSidebar = [[TSSettingsSidebarButton alloc] initWithTitle:@"Signing" subtitle:@"Checking ldid" symbolName:@"key.fill"];
	_persistenceSidebar = [[TSSettingsSidebarButton alloc] initWithTitle:@"Persistence Helper" subtitle:@"Checking" symbolName:@"shield.fill"];
	_advancedSidebar = [[TSSettingsSidebarButton alloc] initWithTitle:@"Advanced Tools" subtitle:@"Configure" symbolName:@"slider.horizontal.3"];
	_aboutSidebar = [[TSSettingsSidebarButton alloc] initWithTitle:@"About & Credits" subtitle:[NSString stringWithFormat:@"v%@", TSBundleVersionString()] symbolName:@"info.circle"];

#ifdef TROLLSTORE_LITE
	_signingSidebar.hidden = YES;
	_persistenceSidebar.hidden = YES;
#endif

	_sidebarButtons = @[_utilitiesSidebar, _signingSidebar, _persistenceSidebar, _advancedSidebar, _aboutSidebar];
	for(NSUInteger idx = 0; idx < _sidebarButtons.count; idx++)
	{
		TSSettingsSidebarButton *btn = _sidebarButtons[idx];
		btn.tag = (NSInteger)idx;
		[btn addTarget:self action:@selector(sidebarButtonTapped:) forControlEvents:UIControlEventPrimaryActionTriggered];
	}
	_utilitiesSidebar.activeCategory = YES;

	UIStackView *sidebarStack = [[UIStackView alloc] initWithArrangedSubviews:_sidebarButtons];
	sidebarStack.translatesAutoresizingMaskIntoConstraints = NO;
	sidebarStack.axis = UILayoutConstraintAxisVertical;
	sidebarStack.spacing = 10;
	[sidebarColumn addSubview:sidebarStack];

	// Left bottom real device summary card
	_deviceSummaryCard = [UIView new];
	_deviceSummaryCard.translatesAutoresizingMaskIntoConstraints = NO;
	_deviceSummaryCard.layer.cornerRadius = 16;
	_deviceSummaryCard.layer.borderWidth = 1.0;
	[sidebarColumn addSubview:_deviceSummaryCard];

	_deviceModelLabel = [UILabel new];
	_deviceModelLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_deviceModelLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightBold];
	_deviceModelLabel.textColor = UIColor.labelColor;

	_deviceStorageLabel = [UILabel new];
	_deviceStorageLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_deviceStorageLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightRegular];
	_deviceStorageLabel.textColor = UIColor.secondaryLabelColor;

	_deviceStatusLabel = [UILabel new];
	_deviceStatusLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_deviceStatusLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightRegular];
	_deviceStatusLabel.textColor = UIColor.secondaryLabelColor;

	UIStackView *deviceInfoStack = [[UIStackView alloc] initWithArrangedSubviews:@[_deviceModelLabel, _deviceStorageLabel, _deviceStatusLabel]];
	deviceInfoStack.translatesAutoresizingMaskIntoConstraints = NO;
	deviceInfoStack.axis = UILayoutConstraintAxisVertical;
	deviceInfoStack.spacing = 4;
	[_deviceSummaryCard addSubview:deviceInfoStack];

	// Right detail scroll view
	_detailScrollView = [UIScrollView new];
	_detailScrollView.translatesAutoresizingMaskIntoConstraints = NO;
	_detailScrollView.clipsToBounds = YES;
	_detailScrollView.showsVerticalScrollIndicator = YES;
	[self.view addSubview:_detailScrollView];

	_detailStack = [UIStackView new];
	_detailStack.translatesAutoresizingMaskIntoConstraints = NO;
	_detailStack.axis = UILayoutConstraintAxisVertical;
	_detailStack.spacing = 12;
	[_detailScrollView addSubview:_detailStack];

	// Optional Update & DevMode group
	_updateCard = [[TSSettingsActionCard alloc] initWithTitle:@"Update TrollStore" subtitle:@"A newer TrollStore release is available." symbolName:@"arrow.down.circle.fill" badgeText:@"Update" badgeColor:[UIColor systemBlueColor] actionTitle:@"Update"];
	_updateCard.hidden = YES;
	[_updateCard addTarget:self action:@selector(updateTrollStorePressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_devModeCard = [[TSSettingsActionCard alloc] initWithTitle:@"Enable Developer Mode" subtitle:@"Required for some apps to launch. Requires reboot to take effect." symbolName:@"hammer.fill" badgeText:@"Disabled" badgeColor:[UIColor systemOrangeColor] actionTitle:@"Enable"];
	_devModeCard.hidden = YES;
	[_devModeCard addTarget:self action:@selector(enableDevModePressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_alertsGroupBox = [[TSSettingsGroupBox alloc] initWithRows:@[_updateCard, _devModeCard]];
	[_detailStack addArrangedSubview:_alertsGroupBox];

	// UTILITIES SECTION
	_utilitiesSectionAnchor = [self makeSectionHeaderWithTitle:@"UTILITIES" symbolName:@"wrench.and.screwdriver"];
	[_detailStack addArrangedSubview:_utilitiesSectionAnchor];

	_respringCard = [[TSSettingsActionCard alloc] initWithTitle:@"Respring" subtitle:@"Restarts the tvOS interface (PineBoard) to apply changes and refresh app icons." symbolName:@"arrow.clockwise" badgeText:@"Restart PineBoard" badgeColor:nil actionTitle:@"Respring"];
	[_respringCard addTarget:self action:@selector(respringButtonPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_refreshCard = [[TSSettingsActionCard alloc] initWithTitle:@"Refresh App Registrations" subtitle:@"Re-registers all TrollStore apps as System so they remain launchable." symbolName:@"arrow.triangle.2.circlepath" badgeText:nil badgeColor:nil actionTitle:@"Refresh"];
	[_refreshCard addTarget:self action:@selector(refreshAppRegistrationsPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_uicacheCard = [[TSSettingsActionCard alloc] initWithTitle:@"Rebuild Icon Cache" subtitle:@"If an app does not immediately appear after installation, rebuild the cache here." symbolName:@"square.grid.3x3.fill" badgeText:nil badgeColor:nil actionTitle:@"Rebuild"];
	[_uicacheCard addTarget:self action:@selector(rebuildIconCachePressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_transferCard = [[TSSettingsActionCard alloc] initWithTitle:@"Transfer Apps" subtitle:@"Migrate inactive apps from " OTHER_APP_NAME @" into " APP_NAME @"." symbolName:@"arrow.right.doc.on.clipboard" badgeText:nil badgeColor:[UIColor systemBlueColor] actionTitle:@"Transfer"];
	_transferCard.hidden = YES;
	[_transferCard addTarget:self action:@selector(transferAppsPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_utilitiesGroupBox = [[TSSettingsGroupBox alloc] initWithRows:@[_respringCard, _refreshCard, _uicacheCard, _transferCard]];
	[_detailStack addArrangedSubview:_utilitiesGroupBox];

	// SIGNING & PERSISTENCE SECTIONS
	_signingSectionAnchor = [self makeSectionHeaderWithTitle:@"SIGNING" symbolName:@"key.fill"];
	_ldidCard = [[TSSettingsActionCard alloc] initWithTitle:@"ldid" subtitle:@"Allows TrollStore to sign and install unsigned IPA files locally on tvOS." symbolName:@"key.fill" badgeText:@"Checking" badgeColor:nil actionTitle:@"Install"];
	[_ldidCard addTarget:self action:@selector(installOrUpdateLdidPressed) forControlEvents:UIControlEventPrimaryActionTriggered];
	_signingGroupBox = [[TSSettingsGroupBox alloc] initWithRows:@[_ldidCard]];

	_persistenceSectionAnchor = [self makeSectionHeaderWithTitle:@"PERSISTENCE" symbolName:@"shield.fill"];
	_persistenceCard = [[TSSettingsActionCard alloc] initWithTitle:@"Persistence Helper" subtitle:@"Maintains TrollStore app registrations when tvOS rebuilds the icon cache." symbolName:@"shield.lefthalf.filled" badgeText:@"Checking" badgeColor:nil actionTitle:@"Manage"];
	[_persistenceCard addTarget:self action:@selector(persistenceActionPressed) forControlEvents:UIControlEventPrimaryActionTriggered];
	_persistenceGroupBox = [[TSSettingsGroupBox alloc] initWithRows:@[_persistenceCard]];

#ifndef TROLLSTORE_LITE
	[_detailStack addArrangedSubview:_signingSectionAnchor];
	[_detailStack addArrangedSubview:_signingGroupBox];
	[_detailStack addArrangedSubview:_persistenceSectionAnchor];
	[_detailStack addArrangedSubview:_persistenceGroupBox];
#endif

	// ADVANCED SECTION
	_advancedSectionAnchor = [self makeSectionHeaderWithTitle:@"ADVANCED" symbolName:@"slider.horizontal.3"];
	[_detailStack addArrangedSubview:_advancedSectionAnchor];

	_installMethodCard = [[TSSettingsActionCard alloc] initWithTitle:@"Installation Method" subtitle:@"Choose between Custom (MobileContainerManager) and installd placeholder installation." symbolName:@"shippingbox.fill" badgeText:@"Custom" badgeColor:[UIColor systemBlueColor] actionTitle:@"Switch"];
	[_installMethodCard addTarget:self action:@selector(installMethodPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_uninstallMethodCard = [[TSSettingsActionCard alloc] initWithTitle:@"Uninstallation Method" subtitle:@"Choose between installd (Recommended) and direct bundle deletion." symbolName:@"trash.slash" badgeText:@"installd" badgeColor:[UIColor systemBlueColor] actionTitle:@"Switch"];
	[_uninstallMethodCard addTarget:self action:@selector(uninstallMethodPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	NSMutableArray *advRows = [NSMutableArray arrayWithObjects:_installMethodCard, _uninstallMethodCard, nil];
#ifndef TROLLSTORE_LITE
	_uninstallTrollStoreCard = [[TSSettingsActionCard alloc] initWithTitle:@"Uninstall TrollStore" subtitle:@"Remove TrollStore from this Apple TV (choose whether to preserve or delete installed apps)." symbolName:@"trash.fill" badgeText:@"Destructive" badgeColor:[UIColor systemRedColor] actionTitle:@"Uninstall"];
	_uninstallTrollStoreCard.destructiveStyle = YES;
	[_uninstallTrollStoreCard addTarget:self action:@selector(uninstallTrollStorePressed) forControlEvents:UIControlEventPrimaryActionTriggered];
	[advRows addObject:_uninstallTrollStoreCard];
#endif
	_advancedGroupBox = [[TSSettingsGroupBox alloc] initWithRows:advRows];
	[_detailStack addArrangedSubview:_advancedGroupBox];

	// ABOUT & CREDITS SECTION
	_aboutSectionAnchor = [self makeSectionHeaderWithTitle:@"ABOUT & CREDITS" symbolName:@"info.circle"];
	[_detailStack addArrangedSubview:_aboutSectionAnchor];

	UIView *creditsCard = [UIView new];
	creditsCard.translatesAutoresizingMaskIntoConstraints = NO;
	creditsCard.layer.cornerRadius = 16;
	creditsCard.layer.borderWidth = 1.0;
	creditsCard.tag = 9101;

	_aboutCreditsLabel = [UILabel new];
	_aboutCreditsLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_aboutCreditsLabel.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightRegular];
	_aboutCreditsLabel.textColor = UIColor.secondaryLabelColor;
	_aboutCreditsLabel.numberOfLines = 0;
	_aboutCreditsLabel.text = [NSString stringWithFormat:@"%@ %@\n© 2022–2024 Lars Fröder (opa334) • Ported to tvOS by @straight-tamago\nCoreTrust Bug: Google TAG & @alfiecg_dev • Credits: @lunotech11, @SerenaKit, @tylinux, @TheRealClarity, @dhinakg, @khanhduytran0, @ProcursusTeam, @cstar_ow, @saurik\nTrollStore is NOT for piracy!", APP_NAME, TSBundleVersionString()];
	[creditsCard addSubview:_aboutCreditsLabel];
	[NSLayoutConstraint activateConstraints:@[
		[_aboutCreditsLabel.topAnchor constraintEqualToAnchor:creditsCard.topAnchor constant:18],
		[_aboutCreditsLabel.bottomAnchor constraintEqualToAnchor:creditsCard.bottomAnchor constant:-18],
		[_aboutCreditsLabel.leadingAnchor constraintEqualToAnchor:creditsCard.leadingAnchor constant:24],
		[_aboutCreditsLabel.trailingAnchor constraintEqualToAnchor:creditsCard.trailingAnchor constant:-24]
	]];
	[_detailStack addArrangedSubview:creditsCard];

	TSSettingsActionCard *donateAlfieCard = [[TSSettingsActionCard alloc] initWithTitle:@"Donate to alfiecg_dev" subtitle:@"Discovered the CVE-2023-41991 CoreTrust bug and contributed to ChOma." symbolName:@"heart.fill" badgeText:@"ko-fi.com" badgeColor:[UIColor systemPinkColor] actionTitle:@"Open"];
	[donateAlfieCard addTarget:self action:@selector(donateToAlfiePressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	TSSettingsActionCard *donateOpaCard = [[TSSettingsActionCard alloc] initWithTitle:@"Donate to opa334" subtitle:@"Developed TrollStore and the ChOma library." symbolName:@"heart.fill" badgeText:@"PayPal" badgeColor:[UIColor systemBlueColor] actionTitle:@"Open"];
	[donateOpaCard addTarget:self action:@selector(donateToOpaPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	TSSettingsGroupBox *donateGroupBox = [[TSSettingsGroupBox alloc] initWithRows:@[donateAlfieCard, donateOpaCard]];
	[_detailStack addArrangedSubview:donateGroupBox];

	_groupBoxes = @[_alertsGroupBox, _utilitiesGroupBox, _signingGroupBox, _persistenceGroupBox, _advancedGroupBox, donateGroupBox];

	// Focus guide bridging sidebar and right scroll column reliably
	UIFocusGuide *sidebarBridgeGuide = [UIFocusGuide new];
	sidebarBridgeGuide.preferredFocusEnvironments = @[_respringCard];
	[self.view addLayoutGuide:sidebarBridgeGuide];

	// Footer hint caption (quiet, no bordered box)
	_footerHintLabel = [UILabel new];
	_footerHintLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_footerHintLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
	_footerHintLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
	_footerHintLabel.textAlignment = NSTextAlignmentCenter;
	_footerHintLabel.text = [NSString stringWithFormat:@"Use Apple TV Remote to navigate • Press Select to execute • %@ v%@", APP_NAME, TSBundleVersionString()];
	[self.view addSubview:_footerHintLabel];

	[NSLayoutConstraint activateConstraints:@[
		[sidebarColumn.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:16],
		[sidebarColumn.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:80],
		[sidebarColumn.widthAnchor constraintEqualToConstant:400],
		[sidebarColumn.bottomAnchor constraintEqualToAnchor:_footerHintLabel.topAnchor constant:-16],

		[sidebarStack.topAnchor constraintEqualToAnchor:sidebarColumn.topAnchor],
		[sidebarStack.leadingAnchor constraintEqualToAnchor:sidebarColumn.leadingAnchor],
		[sidebarStack.trailingAnchor constraintEqualToAnchor:sidebarColumn.trailingAnchor],

		[_deviceSummaryCard.leadingAnchor constraintEqualToAnchor:sidebarColumn.leadingAnchor],
		[_deviceSummaryCard.trailingAnchor constraintEqualToAnchor:sidebarColumn.trailingAnchor],
		[_deviceSummaryCard.bottomAnchor constraintEqualToAnchor:sidebarColumn.bottomAnchor],
		[deviceInfoStack.topAnchor constraintEqualToAnchor:_deviceSummaryCard.topAnchor constant:16],
		[deviceInfoStack.bottomAnchor constraintEqualToAnchor:_deviceSummaryCard.bottomAnchor constant:-16],
		[deviceInfoStack.leadingAnchor constraintEqualToAnchor:_deviceSummaryCard.leadingAnchor constant:20],
		[deviceInfoStack.trailingAnchor constraintEqualToAnchor:_deviceSummaryCard.trailingAnchor constant:-20],

		[sidebarBridgeGuide.topAnchor constraintEqualToAnchor:sidebarColumn.topAnchor],
		[sidebarBridgeGuide.bottomAnchor constraintEqualToAnchor:sidebarColumn.bottomAnchor],
		[sidebarBridgeGuide.leadingAnchor constraintEqualToAnchor:sidebarColumn.trailingAnchor],
		[sidebarBridgeGuide.trailingAnchor constraintEqualToAnchor:_detailScrollView.leadingAnchor],

		[_detailScrollView.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:8],
		[_detailScrollView.leadingAnchor constraintEqualToAnchor:sidebarColumn.trailingAnchor constant:26],
		[_detailScrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-64],
		[_detailScrollView.bottomAnchor constraintEqualToAnchor:_footerHintLabel.topAnchor constant:-14],

		[_detailStack.topAnchor constraintEqualToAnchor:_detailScrollView.topAnchor constant:8],
		[_detailStack.bottomAnchor constraintEqualToAnchor:_detailScrollView.bottomAnchor constant:-20],
		[_detailStack.leadingAnchor constraintEqualToAnchor:_detailScrollView.leadingAnchor constant:16],
		[_detailStack.trailingAnchor constraintEqualToAnchor:_detailScrollView.trailingAnchor constant:-16],
		[_detailStack.widthAnchor constraintEqualToAnchor:_detailScrollView.widthAnchor constant:-32],

		[_footerHintLabel.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-22],
		[_footerHintLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:80],
		[_footerHintLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-80]
	]];

	[self applyAppearance];
}

- (UIView *)makeSectionHeaderWithTitle:(NSString *)title symbolName:(NSString *)symbolName
{
	UIView *wrapper = [UIView new];
	wrapper.translatesAutoresizingMaskIntoConstraints = NO;

	UIImageView *iv = [[UIImageView alloc] initWithImage:TSGlassSymbolImage(symbolName, 16, UIImageSymbolWeightSemibold)];
	iv.translatesAutoresizingMaskIntoConstraints = NO;
	iv.tintColor = UIColor.secondaryLabelColor;
	iv.contentMode = UIViewContentModeScaleAspectFit;

	UILabel *lbl = [UILabel new];
	lbl.translatesAutoresizingMaskIntoConstraints = NO;
	lbl.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
	lbl.textColor = UIColor.secondaryLabelColor;
	lbl.text = title;

	[wrapper addSubview:iv];
	[wrapper addSubview:lbl];
	[NSLayoutConstraint activateConstraints:@[
		[iv.topAnchor constraintEqualToAnchor:wrapper.topAnchor constant:8],
		[iv.bottomAnchor constraintEqualToAnchor:wrapper.bottomAnchor constant:-2],
		[iv.leadingAnchor constraintEqualToAnchor:wrapper.leadingAnchor constant:4],
		[iv.widthAnchor constraintEqualToConstant:20],
		[iv.heightAnchor constraintEqualToConstant:20],
		[lbl.centerYAnchor constraintEqualToAnchor:iv.centerYAnchor],
		[lbl.leadingAnchor constraintEqualToAnchor:iv.trailingAnchor constant:9],
		[lbl.trailingAnchor constraintLessThanOrEqualToAnchor:wrapper.trailingAnchor]
	]];
	return wrapper;
}

- (void)applyAppearance
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	UIColor *cardBg = TSGlassSurfaceColor(dark);
	CGColorRef cardBorder = TSGlassHairlineColor(dark).CGColor;

	_deviceSummaryCard.backgroundColor = cardBg;
	_deviceSummaryCard.layer.borderColor = cardBorder;

	UIView *creditsCard = [self.view viewWithTag:9101];
	creditsCard.backgroundColor = cardBg;
	creditsCard.layer.borderColor = cardBorder;

	for(TSSettingsGroupBox *box in _groupBoxes)
	{
		[box applyAppearance];
	}
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self applyAppearance];
}

#pragma mark - State Refresh

- (void)reloadSettings
{
	dispatch_async(dispatch_get_main_queue(), ^{
		[self refreshDynamicStates];
	});
}

- (void)refreshDynamicStates
{
#ifndef TROLLSTORE_LITE
#if TARGET_OS_SIMULATOR
	_devModeEnabled = YES;
#else
	if(@available(tvOS 16, *))
	{
		_devModeEnabled = (spawnRoot(rootHelperPath(), @[@"check-dev-mode"], nil, nil) == 0);
	}
	else
	{
		_devModeEnabled = YES;
	}
#endif
	_devModeCard.hidden = _devModeEnabled;

	if(_newerVersion.length > 0)
	{
		_updateCard.hidden = NO;
		[_updateCard setTitle:[NSString stringWithFormat:@"Update TrollStore to %@", _newerVersion]
		             subtitle:@"Download and install the latest TrollStore release."
		            badgeText:@"Update Available"
		           badgeColor:[UIColor systemBlueColor]
		          actionTitle:@"Update"];
		[_utilitiesSidebar setSubtitle:[NSString stringWithFormat:@"Update %@ Ready", _newerVersion]];
	}
	else
	{
		_updateCard.hidden = YES;
		[_utilitiesSidebar setSubtitle:@"System Ready"];
	}

	// Signing / ldid
	NSString *ldidPath = [NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"ldid"];
	NSString *ldidVersionPath = [NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"ldid.version"];
	BOOL ldidInstalled = [NSFileManager.defaultManager fileExistsAtPath:ldidPath];
	NSData *ldidVersionData = [NSData dataWithContentsOfFile:ldidVersionPath];
	NSString *ldidVersion = ldidVersionData ? [[NSString alloc] initWithData:ldidVersionData encoding:NSUTF8StringEncoding] : nil;

	if(ldidInstalled)
	{
		NSString *badge = ldidVersion.length ? [NSString stringWithFormat:@"v%@", ldidVersion] : @"Installed";
		NSString *action = (_newerLdidVersion.length && ![_newerLdidVersion isEqualToString:ldidVersion])
			? [NSString stringWithFormat:@"Update (%@)", _newerLdidVersion]
			: @"Reinstall";
		[_ldidCard setTitle:@"ldid: Installed"
		           subtitle:@"ldid is installed and allows TrollStore to sign and install unsigned IPA files locally on tvOS."
		          badgeText:badge
		         badgeColor:[UIColor systemGreenColor]
		        actionTitle:action];
		[_signingSidebar setSubtitle:@"ldid Active"];
	}
	else
	{
		[_ldidCard setTitle:@"ldid: Not Installed"
		           subtitle:@"Install ldid so TrollStore can sign and install unsigned IPA files locally on tvOS."
		          badgeText:@"Required"
		         badgeColor:[UIColor systemOrangeColor]
		        actionTitle:@"Install ldid"];
		[_signingSidebar setSubtitle:@"ldid Required"];
	}

	// Persistence Helper
	if([NSFileManager.defaultManager fileExistsAtPath:@"/Applications/TrollStorePersistenceHelper.app"])
	{
		[_persistenceCard setTitle:@"Helper Installed as Standalone App"
		                  subtitle:@"Use the TrollHelper app on your Home Screen to refresh app registrations if needed."
		                 badgeText:@"Standalone"
		                badgeColor:[UIColor systemGreenColor]
		               actionTitle:nil];
		[_persistenceSidebar setSubtitle:@"Standalone App"];
	}
	else
	{
		LSApplicationProxy *persistenceApp = findPersistenceHelperApp(PERSISTENCE_HELPER_TYPE_ALL);
		if(persistenceApp)
		{
			NSString *appName = [persistenceApp localizedName] ?: @"System App";
			[_persistenceCard setTitle:[NSString stringWithFormat:@"Helper Installed into %@", appName]
			                  subtitle:@"Maintains TrollStore app registrations when tvOS rebuilds the icon cache."
			                 badgeText:[NSString stringWithFormat:@"Active: %@", appName]
			                badgeColor:[UIColor systemGreenColor]
			               actionTitle:@"Uninstall"];
			[_persistenceSidebar setSubtitle:[NSString stringWithFormat:@"Installed (%@)", appName]];
		}
		else
		{
			NSDictionary *diag = [self collectPersistenceDiagnosticsSummary];
			NSArray *eligible = diag[@"eligibleCandidates"];
			if(eligible.count > 0)
			{
				[_persistenceCard setTitle:@"Install Persistence Helper"
				                  subtitle:@"Select an eligible app (such as Developer or TestFlight) to maintain TrollStore registrations."
				                 badgeText:[NSString stringWithFormat:@"%lu Available", (unsigned long)eligible.count]
				                badgeColor:[UIColor systemOrangeColor]
				               actionTitle:@"Install Helper"];
				[_persistenceSidebar setSubtitle:@"Not Installed"];
			}
			else
			{
				[_persistenceCard setTitle:@"Install Persistence Helper"
				                  subtitle:@"Install Apple Developer or TestFlight from the App Store to enable Persistence Helper."
				                 badgeText:@"Setup Required"
				                badgeColor:[UIColor systemOrangeColor]
				               actionTitle:@"Install Helper"];
				[_persistenceSidebar setSubtitle:@"Setup Required"];
			}
		}
	}
#endif

	// Inactive apps transfer
	NSArray *inactivePaths = trollStoreInactiveInstalledAppBundlePaths();
	if(inactivePaths.count > 0)
	{
		_transferCard.hidden = NO;
		[_transferCard setTitle:[NSString stringWithFormat:@"Transfer %zu " OTHER_APP_NAME @" %@", inactivePaths.count, inactivePaths.count > 1 ? @"Apps" : @"App"]
		               subtitle:@"Migrate inactive apps into " APP_NAME @"."
		              badgeText:[NSString stringWithFormat:@"%zu Pending", inactivePaths.count]
		             badgeColor:[UIColor systemBlueColor]
		            actionTitle:@"Transfer"];
	}
	else
	{
		_transferCard.hidden = YES;
	}

	// Advanced install/uninstall methods
	NSNumber *instNum = [trollStoreUserDefaults() objectForKey:@"installationMethod"];
	NSInteger instMethod = instNum ? instNum.integerValue : 1;
	[_installMethodCard setTitle:@"Installation Method"
	                    subtitle:@"Custom uses MobileContainerManager directly; installd uses placeholder installation."
	                   badgeText:(instMethod == 1 ? @"Custom (Recommended)" : @"installd")
	                  badgeColor:[UIColor systemBlueColor]
	                 actionTitle:@"Switch"];

	NSNumber *uninstNum = [trollStoreUserDefaults() objectForKey:@"uninstallationMethod"];
	NSInteger uninstMethod = uninstNum ? uninstNum.integerValue : 0;
	[_uninstallMethodCard setTitle:@"Uninstallation Method"
	                      subtitle:@"installd uses stock removal; Custom deletes application and data bundles directly."
	                     badgeText:(uninstMethod == 0 ? @"installd (Recommended)" : @"Custom")
	                    badgeColor:[UIColor systemBlueColor]
	                   actionTitle:@"Switch"];

	for(TSSettingsGroupBox *box in _groupBoxes)
	{
		[box syncRowSeparatorsAndVisibility];
	}

	// Real Device Card
	int64_t usedBytes = 0, totalBytes = 0;
	TSGetDeviceStorageBytes(&usedBytes, &totalBytes);
	NSString *usedStr = [NSByteCountFormatter stringFromByteCount:usedBytes countStyle:NSByteCountFormatterCountStyleFile];
	NSString *totalStr = [NSByteCountFormatter stringFromByteCount:totalBytes countStyle:NSByteCountFormatterCountStyleFile];

	_deviceModelLabel.text = TSDeviceModelDisplayName();
	_deviceStorageLabel.text = [NSString stringWithFormat:@"• Storage: %@ of %@ used", usedStr, totalStr];
#if TARGET_OS_SIMULATOR
	_deviceStatusLabel.text = [NSString stringWithFormat:@"• tvOS %@ (Simulator)", UIDevice.currentDevice.systemVersion];
#elif defined(TROLLSTORE_LITE)
	_deviceStatusLabel.text = [NSString stringWithFormat:@"• Mode: TrollStore Lite (tvOS %@)", UIDevice.currentDevice.systemVersion];
#else
	_deviceStatusLabel.text = [NSString stringWithFormat:@"• Dev Mode: %@ • tvOS %@", _devModeEnabled ? @"Enabled" : @"Disabled", UIDevice.currentDevice.systemVersion];
#endif
}

- (void)fetchRemoteVersionsWithAlert:(BOOL)showAlertIfUpToDate
{
#ifndef TROLLSTORE_LITE
	__weak typeof(self) weakSelf = self;
	fetchLatestTrollStoreVersion(^(NSString *latestVersion) {
		dispatch_async(dispatch_get_main_queue(), ^{
			TSSettingsListController *strongSelf = weakSelf;
			if(!strongSelf) return;
			NSString *currentVersion = TSBundleVersionString();
			NSComparisonResult result = latestVersion.length ? [currentVersion compare:latestVersion options:NSNumericSearch] : NSOrderedSame;
			if(result == NSOrderedAscending)
			{
				strongSelf->_newerVersion = latestVersion;
				[strongSelf refreshDynamicStates];
				if(showAlertIfUpToDate)
				{
					UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Update Available"
					                                                               message:[NSString stringWithFormat:@"TrollStore %@ is available (currently %@).", latestVersion, currentVersion]
					                                                        preferredStyle:UIAlertControllerStyleAlert];
					[alert addAction:[UIAlertAction actionWithTitle:@"Update Now" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
						[strongSelf updateTrollStorePressed];
					}]];
					[alert addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:nil]];
					[TSPresentationDelegate presentViewController:alert animated:YES completion:nil];
				}
			}
			else if(showAlertIfUpToDate)
			{
				UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Up to Date"
				                                                               message:[NSString stringWithFormat:@"TrollStore %@ is up to date.", currentVersion]
				                                                        preferredStyle:UIAlertControllerStyleAlert];
				[alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
				[TSPresentationDelegate presentViewController:alert animated:YES completion:nil];
			}
		});
	});

	fetchLatestLdidVersion(^(NSString *latestVersion) {
		dispatch_async(dispatch_get_main_queue(), ^{
			TSSettingsListController *strongSelf = weakSelf;
			if(!strongSelf || latestVersion.length == 0) return;
			strongSelf->_newerLdidVersion = latestVersion;
			[strongSelf refreshDynamicStates];
		});
	});
#else
	if(showAlertIfUpToDate)
	{
		UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"TrollStore Lite"
		                                                               message:@"Updates for TrollStore Lite are managed via your jailbreak package manager."
		                                                        preferredStyle:UIAlertControllerStyleAlert];
		[alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
		[TSPresentationDelegate presentViewController:alert animated:YES completion:nil];
	}
#endif
}

- (void)checkForUpdatesPressed
{
	[self fetchRemoteVersionsWithAlert:YES];
}

#pragma mark - Persistence Helper Enumeration & tvOS Diagnostics

- (NSDictionary *)collectPersistenceDiagnosticsSummary
{
	NSFileManager *fm = NSFileManager.defaultManager;
	BOOL appSignaturesDirExists = [fm fileExistsAtPath:@"/System/Library/AppSignatures"];

	NSMutableArray<LSApplicationProxy *> *systemCandidates = [NSMutableArray array];
	NSMutableArray<LSApplicationProxy *> *recommendedAppStoreCandidates = [NSMutableArray array];
	NSMutableArray<LSApplicationProxy *> *otherAppStoreCandidates = [NSMutableArray array];
	NSMutableArray<NSString *> *diagnosticLines = [NSMutableArray array];

	__block NSUInteger totalEnumerated = 0;
	__block NSUInteger sealedSystemVolumeCount = 0;
	__block NSUInteger restrictedOrUninstalledCount = 0;
	__block NSUInteger missingAppSignatureCount = 0;
	__block NSUInteger trollStoreMarkedCount = 0;
	__block NSUInteger sideloadedProvisionedCount = 0;
	__block NSUInteger nonWritableContainerCount = 0;

	// 1. Enumerate System applications (Type 1) for container-backed removable system apps
	[[LSApplicationWorkspace defaultWorkspace] enumerateApplicationsOfType:1 block:^(LSApplicationProxy *appProxy) {
		if(!appProxy) return;
		totalEnumerated++;

		NSString *bid = appProxy.bundleIdentifier ?: @"<unknown>";
		NSString *name = [appProxy localizedName] ?: bid;
		NSString *rawPath = appProxy.bundleURL.path ?: @"";
		NSString *resolvedPath = rawPath.stringByResolvingSymlinksInPath ?: @"";

		if(!appProxy.installed || appProxy.restricted)
		{
			restrictedOrUninstalledCount++;
			[diagnosticLines addObject:[NSString stringWithFormat:@"[System] %@ (%@) — Excluded: %@", name, bid, !appProxy.installed ? @"not installed" : @"restricted"]];
			return;
		}

		NSURL *activeMarkURL = [appProxy.bundleURL.URLByDeletingLastPathComponent URLByAppendingPathComponent:TS_ACTIVE_MARKER];
		NSURL *inactiveMarkURL = [appProxy.bundleURL.URLByDeletingLastPathComponent URLByAppendingPathComponent:TS_INACTIVE_MARKER];
		if([activeMarkURL checkResourceIsReachableAndReturnError:nil] || [inactiveMarkURL checkResourceIsReachableAndReturnError:nil])
		{
			trollStoreMarkedCount++;
			[diagnosticLines addObject:[NSString stringWithFormat:@"[System] %@ (%@) — Excluded: already TrollStore-managed", name, bid]];
			return;
		}

		BOOL inContainer = [resolvedPath hasPrefix:@"/private/var/containers"];
		if(!inContainer)
		{
			sealedSystemVolumeCount++;
			[diagnosticLines addObject:[NSString stringWithFormat:@"[System] %@ (%@) — Excluded: sealed system volume (%@)", name, bid, rawPath.length ? rawPath : @"unknown path"]];
			return;
		}

		if(appSignaturesDirExists && ![fm fileExistsAtPath:[@"/System/Library/AppSignatures" stringByAppendingPathComponent:bid]])
		{
			missingAppSignatureCount++;
			[diagnosticLines addObject:[NSString stringWithFormat:@"[System] %@ (%@) — Excluded: missing /System/Library/AppSignatures entry", name, bid]];
			return;
		}

		[systemCandidates addObject:appProxy];
		[diagnosticLines addObject:[NSString stringWithFormat:@"[System] %@ (%@) — Eligible (%@)", name, bid, resolvedPath]];
	}];

	// 2. Enumerate App Store / User applications (Type 0) for tvOS Persistence Helper hosts
	// On tvOS, Tips.app / AppSignatures system containers are absent; Developer.app and TestFlight.app
	// (plus App Store apps without expiring embedded.mobileprovision) are used instead.
	NSSet<NSString *> *preferredHostIDs = [NSSet setWithObjects:@"com.apple.developer", @"com.apple.testFlight", nil];
	[[LSApplicationWorkspace defaultWorkspace] enumerateApplicationsOfType:0 block:^(LSApplicationProxy *appProxy) {
		if(!appProxy) return;
		totalEnumerated++;

		NSString *bid = appProxy.bundleIdentifier ?: @"<unknown>";
		NSString *name = [appProxy localizedName] ?: bid;
		NSString *rawPath = appProxy.bundleURL.path ?: @"";
		NSString *resolvedPath = rawPath.stringByResolvingSymlinksInPath ?: @"";

		if(!appProxy.installed || appProxy.restricted)
		{
			restrictedOrUninstalledCount++;
			return;
		}

		if([bid isEqualToString:@"com.opa334.TrollStore"] || [bid isEqualToString:@"com.opa334.TrollStoreLite"])
		{
			trollStoreMarkedCount++;
			return;
		}

		NSURL *activeMarkURL = [appProxy.bundleURL.URLByDeletingLastPathComponent URLByAppendingPathComponent:TS_ACTIVE_MARKER];
		NSURL *inactiveMarkURL = [appProxy.bundleURL.URLByDeletingLastPathComponent URLByAppendingPathComponent:TS_INACTIVE_MARKER];
		if([activeMarkURL checkResourceIsReachableAndReturnError:nil] || [inactiveMarkURL checkResourceIsReachableAndReturnError:nil])
		{
			trollStoreMarkedCount++;
			return;
		}

		if(![resolvedPath hasPrefix:@"/private/var/containers"])
		{
			sealedSystemVolumeCount++;
			return;
		}

		NSString *provisionPath = [resolvedPath stringByAppendingPathComponent:@"embedded.mobileprovision"];
		if([fm fileExistsAtPath:provisionPath])
		{
			sideloadedProvisionedCount++;
			[diagnosticLines addObject:[NSString stringWithFormat:@"[User] %@ (%@) — Excluded: contains expiring embedded.mobileprovision", name, bid]];
			return;
		}

		if([preferredHostIDs containsObject:bid])
		{
			[recommendedAppStoreCandidates addObject:appProxy];
			[diagnosticLines addObject:[NSString stringWithFormat:@"[App Store] %@ (%@) — Eligible (Recommended tvOS host)", name, bid]];
		}
		else
		{
			[otherAppStoreCandidates addObject:appProxy];
			[diagnosticLines addObject:[NSString stringWithFormat:@"[App Store] %@ (%@) — Eligible (%@)", name, bid, resolvedPath]];
		}
	}];

	NSComparator byName = ^NSComparisonResult(LSApplicationProxy *a, LSApplicationProxy *b) {
		NSString *na = [a localizedName] ?: a.bundleIdentifier ?: @"";
		NSString *nb = [b localizedName] ?: b.bundleIdentifier ?: @"";
		return [na localizedCaseInsensitiveCompare:nb];
	};
	[systemCandidates sortUsingComparator:byName];
	[recommendedAppStoreCandidates sortUsingComparator:byName];
	[otherAppStoreCandidates sortUsingComparator:byName];

	NSMutableArray<LSApplicationProxy *> *eligibleCandidates = [NSMutableArray array];
	[eligibleCandidates addObjectsFromArray:systemCandidates];
	[eligibleCandidates addObjectsFromArray:recommendedAppStoreCandidates];
	[eligibleCandidates addObjectsFromArray:otherAppStoreCandidates];

	return @{
		@"appSignaturesDirExists": @(appSignaturesDirExists),
		@"totalEnumerated": @(totalEnumerated),
		@"sealedSystemVolumeCount": @(sealedSystemVolumeCount),
		@"restrictedOrUninstalledCount": @(restrictedOrUninstalledCount),
		@"missingAppSignatureCount": @(missingAppSignatureCount),
		@"trollStoreMarkedCount": @(trollStoreMarkedCount),
		@"sideloadedProvisionedCount": @(sideloadedProvisionedCount),
		@"nonWritableContainerCount": @(nonWritableContainerCount),
		@"recommendedAppStoreCount": @(recommendedAppStoreCandidates.count),
		@"eligibleCandidates": [eligibleCandidates copy],
		@"diagnosticLines": [diagnosticLines copy]
	};
}

#pragma mark - Sidebar Navigation

- (void)sidebarButtonTapped:(TSSettingsSidebarButton *)sender
{
	_selectedSidebarIndex = sender.tag;
	for(TSSettingsSidebarButton *btn in _sidebarButtons)
	{
		btn.activeCategory = (btn == sender);
	}

	UIView *target = _utilitiesSectionAnchor;
	switch(sender.tag)
	{
		case 1: target = _signingSectionAnchor; break;
		case 2: target = _persistenceSectionAnchor; break;
		case 3: target = _advancedSectionAnchor; break;
		case 4: target = _aboutSectionAnchor; break;
		default: target = _utilitiesSectionAnchor; break;
	}

	if(target && target.superview == _detailStack)
	{
		CGRect rect = [_detailStack convertRect:target.frame toView:_detailScrollView];
		CGFloat maxY = MAX(0.0, _detailScrollView.contentSize.height - CGRectGetHeight(_detailScrollView.bounds));
		CGFloat targetY = MIN(MAX(0.0, rect.origin.y - 8.0), maxY);
		[_detailScrollView setContentOffset:CGPointMake(0, targetY) animated:YES];
	}
}

#pragma mark - Real Utility Actions

- (void)respringButtonPressed
{
	respring();
}

- (void)refreshAppRegistrationsPressed
{
	[TSPresentationDelegate startActivity:@"Refreshing"];
	dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
		spawnRoot(rootHelperPath(), @[@"refresh"], nil, nil);
		respring();
		dispatch_async(dispatch_get_main_queue(), ^{
			[TSPresentationDelegate stopActivityWithCompletion:nil];
		});
	});
}

- (void)rebuildIconCachePressed
{
	[TSPresentationDelegate startActivity:@"Rebuilding Icon Cache"];
	dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
		spawnRoot(rootHelperPath(), @[@"refresh-all"], nil, nil);
		dispatch_async(dispatch_get_main_queue(), ^{
			[TSPresentationDelegate stopActivityWithCompletion:nil];
		});
	});
}

- (void)updateTrollStorePressed
{
	[TSPresentationDelegate startActivity:@"Updating TrollStore"];
	NSURL *trollStoreURL = [NSURL URLWithString:@"https://github.com/straight-tamago/TrollStore-tvOS/releases/latest/download/TrollStore.tar"];
	NSURLSessionDownloadTask *task = [NSURLSession.sharedSession downloadTaskWithRequest:[NSURLRequest requestWithURL:trollStoreURL] completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
		if(error || !location)
		{
			dispatch_async(dispatch_get_main_queue(), ^{
				[TSPresentationDelegate stopActivityWithCompletion:^{
					UIAlertController *errAlert = [UIAlertController alertControllerWithTitle:@"Error" message:[NSString stringWithFormat:@"Error downloading TrollStore: %@", error.localizedDescription ?: @"Unknown error"] preferredStyle:UIAlertControllerStyleAlert];
					[errAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];
					[TSPresentationDelegate presentViewController:errAlert animated:YES completion:nil];
				}];
			});
			return;
		}
		NSString *tarTmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"TrollStore.tar"];
		[NSFileManager.defaultManager removeItemAtPath:tarTmpPath error:nil];
		[NSFileManager.defaultManager copyItemAtPath:location.path toPath:tarTmpPath error:nil];
		int ret = spawnRoot(rootHelperPath(), @[@"install-trollstore", tarTmpPath], nil, nil);
		[NSFileManager.defaultManager removeItemAtPath:tarTmpPath error:nil];
		if(ret == 0)
		{
			respring();
			exit(0);
		}
		else
		{
			dispatch_async(dispatch_get_main_queue(), ^{
				[TSPresentationDelegate stopActivityWithCompletion:^{
					UIAlertController *errAlert = [UIAlertController alertControllerWithTitle:@"Error" message:[NSString stringWithFormat:@"Error installing TrollStore: trollstorehelper returned %d", ret] preferredStyle:UIAlertControllerStyleAlert];
					[errAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];
					[TSPresentationDelegate presentViewController:errAlert animated:YES completion:nil];
				}];
			});
		}
	}];
	[task resume];
}

- (void)enableDevModePressed
{
	int ret = spawnRoot(rootHelperPath(), @[@"arm-dev-mode"], nil, nil);
	if(ret == 0)
	{
		UIAlertController *rebootNotification = [UIAlertController alertControllerWithTitle:@"Reboot Required" message:@"After rebooting, select \"Turn On\" to enable developer mode." preferredStyle:UIAlertControllerStyleAlert];
		[rebootNotification addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
			[self refreshDynamicStates];
		}]];
		[rebootNotification addAction:[UIAlertAction actionWithTitle:@"Reboot Now" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			spawnRoot(rootHelperPath(), @[@"reboot"], nil, nil);
		}]];
		[TSPresentationDelegate presentViewController:rebootNotification animated:YES completion:nil];
	}
	else
	{
		UIAlertController *errorAlert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Error %d", ret] message:@"Failed to enable developer mode." preferredStyle:UIAlertControllerStyleAlert];
		[errorAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];
		[TSPresentationDelegate presentViewController:errorAlert animated:YES completion:nil];
	}
}

- (void)installOrUpdateLdidPressed
{
	[TSInstallationController installLdid];
}

- (void)persistenceActionPressed
{
	if([NSFileManager.defaultManager fileExistsAtPath:@"/Applications/TrollStorePersistenceHelper.app"]) return;
	LSApplicationProxy *persistenceApp = findPersistenceHelperApp(PERSISTENCE_HELPER_TYPE_ALL);
	if(persistenceApp)
	{
		spawnRoot(rootHelperPath(), @[@"uninstall-persistence-helper"], nil, nil);
		[self refreshDynamicStates];
		return;
	}

	NSDictionary *diag = [self collectPersistenceDiagnosticsSummary];
	NSArray<LSApplicationProxy *> *appCandidates = diag[@"eligibleCandidates"];
	if(appCandidates.count > 0)
	{
		UIAlertController *selectAppAlert = [UIAlertController alertControllerWithTitle:@"Select App" message:@"Select an app to install the TrollStore Persistence Helper into. The normal function of that app will be replaced until you uninstall the helper. On tvOS, Apple Developer or TestFlight is recommended." preferredStyle:UIAlertControllerStyleActionSheet];
		NSSet<NSString *> *preferredHostIDs = [NSSet setWithObjects:@"com.apple.developer", @"com.apple.testFlight", nil];
		for(LSApplicationProxy *appProxy in appCandidates)
		{
			NSString *baseName = [appProxy localizedName] ?: appProxy.bundleIdentifier;
			NSString *label = [preferredHostIDs containsObject:appProxy.bundleIdentifier]
				? [NSString stringWithFormat:@"%@ (Recommended)", baseName]
				: baseName;
			[selectAppAlert addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
				int ret = spawnRoot(rootHelperPath(), @[@"install-persistence-helper", appProxy.bundleIdentifier], nil, nil);
				[self refreshDynamicStates];
				LSApplicationProxy *installed = findPersistenceHelperApp(PERSISTENCE_HELPER_TYPE_ALL);
				if(ret != 0 || !installed)
				{
					UIAlertController *failAlert = [UIAlertController alertControllerWithTitle:@"Persistence Helper Failed"
					                                                                   message:[NSString stringWithFormat:@"Could not replace %@'s executable (trollstorehelper returned %d).", appProxy.bundleIdentifier, ret]
					                                                            preferredStyle:UIAlertControllerStyleAlert];
					[failAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
					[TSPresentationDelegate presentViewController:failAlert animated:YES completion:nil];
				}
			}]];
		}
		[selectAppAlert addAction:[UIAlertAction actionWithTitle:@"View Diagnostics" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			[self presentPersistenceDiagnostics:diag];
		}]];
		[selectAppAlert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
		[TSPresentationDelegate presentViewController:selectAppAlert animated:YES completion:nil];
		return;
	}

	NSUInteger totalEnumerated = [diag[@"totalEnumerated"] unsignedIntegerValue];
	NSUInteger sealedCount = [diag[@"sealedSystemVolumeCount"] unsignedIntegerValue];
	BOOL appSigExists = [diag[@"appSignaturesDirExists"] boolValue];

	NSString *summary = [NSString stringWithFormat:
		@"No eligible system or App Store helper app is currently installed on this Apple TV.\n\n"
		@"Install a free App Store app such as Apple Developer or TestFlight, then return here to select it as your Persistence Helper.\n\n"
		@"• Apps inspected: %lu\n"
		@"• /System/Library/AppSignatures: %@\n"
		@"• Sealed /Applications apps skipped: %lu",
		(unsigned long)totalEnumerated,
		appSigExists ? @"Present" : @"Not present on tvOS",
		(unsigned long)sealedCount];

	UIAlertController *unavailableAlert = [UIAlertController alertControllerWithTitle:@"No Helper Host App Found"
	                                                                          message:summary
	                                                                   preferredStyle:UIAlertControllerStyleAlert];
	[unavailableAlert addAction:[UIAlertAction actionWithTitle:@"View App Diagnostics" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		[self presentPersistenceDiagnostics:diag];
	}]];
	[unavailableAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
	[TSPresentationDelegate presentViewController:unavailableAlert animated:YES completion:nil];
}

- (void)presentPersistenceDiagnostics:(NSDictionary *)diag
{
	NSArray<NSString *> *lines = diag[@"diagnosticLines"];
	NSUInteger limit = MIN((NSUInteger)25, lines.count);
	NSString *details = limit > 0
		? [[lines subarrayWithRange:NSMakeRange(0, limit)] componentsJoinedByString:@"\n"]
		: @"No system applications returned by LSApplicationWorkspace enumerateApplicationsOfType:1.";
	if(lines.count > limit)
	{
		details = [details stringByAppendingFormat:@"\n… and %lu more system apps.", (unsigned long)(lines.count - limit)];
	}

	UIAlertController *diagAlert = [UIAlertController alertControllerWithTitle:@"System App Enumeration Diagnostics"
	                                                                   message:details
	                                                            preferredStyle:UIAlertControllerStyleAlert];
	[diagAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
	[TSPresentationDelegate presentViewController:diagAlert animated:YES completion:nil];
}

- (void)transferAppsPressed
{
	UIAlertController *confirmationAlert = [UIAlertController alertControllerWithTitle:@"Transfer Apps" message:[NSString stringWithFormat:@"This option will transfer %zu apps from " OTHER_APP_NAME @" to " APP_NAME @". Continue?", trollStoreInactiveInstalledAppBundlePaths().count] preferredStyle:UIAlertControllerStyleAlert];
	[confirmationAlert addAction:[UIAlertAction actionWithTitle:@"Transfer" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		[TSPresentationDelegate startActivity:@"Transfering"];
		dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
			NSString *log = nil;
			int transferRet = spawnRoot(rootHelperPath(), @[@"transfer-apps"], nil, &log);
			dispatch_async(dispatch_get_main_queue(), ^{
				[TSPresentationDelegate stopActivityWithCompletion:^{
					[self refreshDynamicStates];
					if(transferRet != 0)
					{
						NSArray *remaining = trollStoreInactiveInstalledAppBundlePaths();
						UIAlertController *errorAlert = [UIAlertController alertControllerWithTitle:@"Transfer Failed" message:[NSString stringWithFormat:@"Failed to transfer %zu %@", remaining.count, remaining.count > 1 ? @"apps" : @"app"] preferredStyle:UIAlertControllerStyleAlert];
						[errorAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];
						[TSPresentationDelegate presentViewController:errorAlert animated:YES completion:nil];
					}
				}];
			});
		});
	}]];
	[confirmationAlert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[TSPresentationDelegate presentViewController:confirmationAlert animated:YES completion:nil];
}

- (void)installMethodPressed
{
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Installation Method" message:@"Custom uses MobileContainerManager directly (Recommended). installd installs via placeholder registration." preferredStyle:UIAlertControllerStyleActionSheet];
	[alert addAction:[UIAlertAction actionWithTitle:@"Custom (Recommended)" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		[trollStoreUserDefaults() setObject:@1 forKey:@"installationMethod"];
		[self refreshDynamicStates];
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:@"installd" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		[trollStoreUserDefaults() setObject:@0 forKey:@"installationMethod"];
		[self refreshDynamicStates];
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[TSPresentationDelegate presentViewController:alert animated:YES completion:nil];
}

- (void)uninstallMethodPressed
{
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Uninstallation Method" message:@"installd uses stock system uninstallation (Recommended). Custom removes bundles directly." preferredStyle:UIAlertControllerStyleActionSheet];
	[alert addAction:[UIAlertAction actionWithTitle:@"installd (Recommended)" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		[trollStoreUserDefaults() setObject:@0 forKey:@"uninstallationMethod"];
		[self refreshDynamicStates];
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:@"Custom" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		[trollStoreUserDefaults() setObject:@1 forKey:@"uninstallationMethod"];
		[self refreshDynamicStates];
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[TSPresentationDelegate presentViewController:alert animated:YES completion:nil];
}

- (void)uninstallTrollStorePressed
{
	UIAlertController *uninstallAlert = [UIAlertController alertControllerWithTitle:@"Uninstall" message:@"You are about to uninstall TrollStore, do you want to preserve the apps installed by it?" preferredStyle:UIAlertControllerStyleAlert];

	[uninstallAlert addAction:[UIAlertAction actionWithTitle:@"Uninstall TrollStore, Uninstall Apps" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		NSMutableArray *args = @[@"uninstall-trollstore"].mutableCopy;
		NSNumber *methodNum = [trollStoreUserDefaults() objectForKey:@"uninstallationMethod"];
		if(methodNum && methodNum.intValue == 1) [args addObject:@"custom"];
		spawnRoot(rootHelperPath(), args, nil, nil);
		exit(0);
	}]];

	[uninstallAlert addAction:[UIAlertAction actionWithTitle:@"Uninstall TrollStore, Preserve Apps" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		NSMutableArray *args = @[@"uninstall-trollstore"].mutableCopy;
		NSNumber *methodNum = [trollStoreUserDefaults() objectForKey:@"uninstallationMethod"];
		if(methodNum && methodNum.intValue == 1) [args addObject:@"custom"];
		[args addObject:@"preserve-apps"];
		spawnRoot(rootHelperPath(), args, nil, nil);
		exit(0);
	}]];

	[uninstallAlert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[TSPresentationDelegate presentViewController:uninstallAlert animated:YES completion:nil];
}

- (void)donateToAlfiePressed
{
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://ko-fi.com/alfiecg_dev"] options:@{} completionHandler:nil];
}

- (void)donateToOpaPressed
{
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://www.paypal.com/cgi-bin/webscr?cmd=_donations&business=opa334@protonmail.com&item_name=TrollStore"] options:@{} completionHandler:nil];
}

@end
