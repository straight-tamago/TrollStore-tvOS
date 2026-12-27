#import "TSAppTableViewController.h"
#import "TSApplicationsManager.h"
#import "TSGlassUI.h"
#import <TSPresentationDelegate.h>
#import "TSInstallationController.h"
#import "TSUtil.h"

#define ICON_FORMAT_IPAD 8
#define ICON_FORMAT_IPHONE 10

NSInteger iconFormatToUse(void)
{
	if(UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad)
	{
		return ICON_FORMAT_IPAD;
	}
	return ICON_FORMAT_IPHONE;
}

UIImage *imageWithSize(UIImage *image, CGSize size)
{
	if(!image || CGSizeEqualToSize(image.size, size)) return image;
	UIGraphicsBeginImageContextWithOptions(size, NO, UIScreen.mainScreen.scale);
	[image drawInRect:CGRectMake(0.0, 0.0, size.width, size.height)];
	UIImage *outImage = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return outImage;
}

@interface UIImage ()
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)id format:(NSInteger)format scale:(double)scale;
@end

@interface TSAppGridCardCell : UICollectionViewCell
- (void)configureWithAppInfo:(TSAppInfo *)appInfo
                        icon:(UIImage *)icon
                   sizeBytes:(NSNumber *)sizeBytes;
@end

@implementation TSAppGridCardCell
{
	UIView *_cardContainer;
	UIImageView *_backdropImageView;
	UIVisualEffectView *_backdropBlurView;
	CAGradientLayer *_scrimLayer;
	UIImageView *_iconImageView;
	UILabel *_nameLabel;
	UILabel *_metaLabel;
	UIView *_sizeBadgeView;
	UILabel *_sizeBadgeLabel;
	UIView *_regBadgeView;
	UILabel *_regBadgeLabel;
	UIView *_authorityBadgeView;
	UILabel *_authorityBadgeLabel;
	UIView *_jitBadgeView;
	UILabel *_jitBadgeLabel;
}

- (instancetype)initWithFrame:(CGRect)frame
{
	self = [super initWithFrame:frame];
	if(self)
	{
		self.contentView.clipsToBounds = NO;

		_cardContainer = [UIView new];
		_cardContainer.translatesAutoresizingMaskIntoConstraints = NO;
		_cardContainer.layer.cornerRadius = 20;
		_cardContainer.layer.borderWidth = 1.0;
		_cardContainer.layer.borderColor = TSGlassHairlineColor(YES).CGColor;
		_cardContainer.clipsToBounds = YES;
		_cardContainer.backgroundColor = [UIColor colorWithRed:0.068 green:0.095 blue:0.145 alpha:1.0];
		[self.contentView addSubview:_cardContainer];

		_backdropImageView = [UIImageView new];
		_backdropImageView.translatesAutoresizingMaskIntoConstraints = NO;
		_backdropImageView.contentMode = UIViewContentModeScaleAspectFill;
		[_cardContainer addSubview:_backdropImageView];

		_backdropBlurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
		_backdropBlurView.translatesAutoresizingMaskIntoConstraints = NO;
		_backdropBlurView.hidden = YES;
		[_cardContainer addSubview:_backdropBlurView];

		_scrimLayer = [CAGradientLayer layer];
		_scrimLayer.colors = @[
			(id)[UIColor colorWithRed:0.04 green:0.06 blue:0.10 alpha:0.05].CGColor,
			(id)[UIColor colorWithRed:0.04 green:0.06 blue:0.10 alpha:0.58].CGColor,
			(id)[UIColor colorWithRed:0.03 green:0.04 blue:0.07 alpha:0.92].CGColor
		];
		_scrimLayer.locations = @[@0.0, @0.48, @1.0];
		[_cardContainer.layer addSublayer:_scrimLayer];

		_iconImageView = [UIImageView new];
		_iconImageView.translatesAutoresizingMaskIntoConstraints = NO;
		_iconImageView.contentMode = UIViewContentModeScaleAspectFit;
		_iconImageView.layer.cornerRadius = 20;
		_iconImageView.layer.masksToBounds = YES;
		[_cardContainer addSubview:_iconImageView];

		_nameLabel = [UILabel new];
		_nameLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_nameLabel.font = [UIFont systemFontOfSize:23 weight:UIFontWeightBold];
		_nameLabel.textColor = UIColor.whiteColor;
		_nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
		[_cardContainer addSubview:_nameLabel];

		_metaLabel = [UILabel new];
		_metaLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_metaLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
		_metaLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.74];
		_metaLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
		[_cardContainer addSubview:_metaLabel];

		_sizeBadgeView = [self makeBadgeWithLabel:&_sizeBadgeLabel bg:[UIColor colorWithWhite:0.0 alpha:0.46] border:[UIColor colorWithWhite:1.0 alpha:0.14]];
		_regBadgeView = [self makeBadgeWithLabel:&_regBadgeLabel bg:[UIColor colorWithWhite:1.0 alpha:0.13] border:[UIColor colorWithWhite:1.0 alpha:0.16]];
		_authorityBadgeView = [self makeBadgeWithLabel:&_authorityBadgeLabel bg:[UIColor colorWithWhite:1.0 alpha:0.10] border:[UIColor colorWithWhite:1.0 alpha:0.14]];
		_jitBadgeView = [self makeBadgeWithLabel:&_jitBadgeLabel bg:[UIColor colorWithRed:0.08 green:0.44 blue:0.86 alpha:0.55] border:[UIColor colorWithRed:0.28 green:0.72 blue:1.0 alpha:0.45]];

		UIStackView *badgeStack = [[UIStackView alloc] initWithArrangedSubviews:@[_sizeBadgeView, _regBadgeView, _authorityBadgeView, _jitBadgeView]];
		badgeStack.translatesAutoresizingMaskIntoConstraints = NO;
		badgeStack.axis = UILayoutConstraintAxisHorizontal;
		badgeStack.spacing = 7;
		badgeStack.alignment = UIStackViewAlignmentCenter;
		[_cardContainer addSubview:badgeStack];

		[NSLayoutConstraint activateConstraints:@[
			[_cardContainer.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
			[_cardContainer.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor],
			[_cardContainer.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
			[_cardContainer.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],

			[_backdropImageView.topAnchor constraintEqualToAnchor:_cardContainer.topAnchor],
			[_backdropImageView.bottomAnchor constraintEqualToAnchor:_cardContainer.bottomAnchor],
			[_backdropImageView.leadingAnchor constraintEqualToAnchor:_cardContainer.leadingAnchor],
			[_backdropImageView.trailingAnchor constraintEqualToAnchor:_cardContainer.trailingAnchor],

			[_backdropBlurView.topAnchor constraintEqualToAnchor:_cardContainer.topAnchor],
			[_backdropBlurView.bottomAnchor constraintEqualToAnchor:_cardContainer.bottomAnchor],
			[_backdropBlurView.leadingAnchor constraintEqualToAnchor:_cardContainer.leadingAnchor],
			[_backdropBlurView.trailingAnchor constraintEqualToAnchor:_cardContainer.trailingAnchor],

			[_iconImageView.leadingAnchor constraintEqualToAnchor:_cardContainer.leadingAnchor constant:20],
			[_iconImageView.topAnchor constraintEqualToAnchor:_cardContainer.topAnchor constant:22],
			[_iconImageView.widthAnchor constraintEqualToConstant:88],
			[_iconImageView.heightAnchor constraintEqualToConstant:88],

			[_nameLabel.leadingAnchor constraintEqualToAnchor:_cardContainer.leadingAnchor constant:20],
			[_nameLabel.trailingAnchor constraintEqualToAnchor:_cardContainer.trailingAnchor constant:-20],
			[_nameLabel.bottomAnchor constraintEqualToAnchor:_metaLabel.topAnchor constant:-3],

			[_metaLabel.leadingAnchor constraintEqualToAnchor:_cardContainer.leadingAnchor constant:20],
			[_metaLabel.trailingAnchor constraintEqualToAnchor:_cardContainer.trailingAnchor constant:-20],
			[_metaLabel.bottomAnchor constraintEqualToAnchor:badgeStack.topAnchor constant:-10],

			[badgeStack.leadingAnchor constraintEqualToAnchor:_cardContainer.leadingAnchor constant:20],
			[badgeStack.trailingAnchor constraintLessThanOrEqualToAnchor:_cardContainer.trailingAnchor constant:-20],
			[badgeStack.bottomAnchor constraintEqualToAnchor:_cardContainer.bottomAnchor constant:-18]
		]];
	}
	return self;
}

- (UIView *)makeBadgeWithLabel:(UILabel * __strong *)outLabel bg:(UIColor *)bg border:(UIColor *)border
{
	UIView *pill = [UIView new];
	pill.translatesAutoresizingMaskIntoConstraints = NO;
	pill.backgroundColor = bg;
	pill.layer.cornerRadius = 6;
	pill.layer.borderWidth = 0.8;
	pill.layer.borderColor = border.CGColor;

	UILabel *lbl = [UILabel new];
	lbl.translatesAutoresizingMaskIntoConstraints = NO;
	lbl.font = [UIFont monospacedDigitSystemFontOfSize:12.5 weight:UIFontWeightSemibold];
	lbl.textColor = UIColor.whiteColor;
	[pill addSubview:lbl];

	[NSLayoutConstraint activateConstraints:@[
		[lbl.topAnchor constraintEqualToAnchor:pill.topAnchor constant:4],
		[lbl.bottomAnchor constraintEqualToAnchor:pill.bottomAnchor constant:-4],
		[lbl.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:9],
		[lbl.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-9]
	]];

	if(outLabel) *outLabel = lbl;
	return pill;
}

- (void)layoutSubviews
{
	[super layoutSubviews];
	_scrimLayer.frame = _cardContainer.bounds;
}

- (BOOL)canBecomeFocused
{
	return YES;
}

- (void)didUpdateFocusInContext:(UIFocusUpdateContext *)context withAnimationCoordinator:(UIFocusAnimationCoordinator *)coordinator
{
	[super didUpdateFocusInContext:context withAnimationCoordinator:coordinator];
	BOOL focused = (context.nextFocusedView == self);
	[coordinator addCoordinatedAnimations:^{
		self.transform = focused ? CGAffineTransformMakeScale(1.035, 1.035) : CGAffineTransformIdentity;
		self->_cardContainer.layer.borderWidth = focused ? 2.5f : 1.0f;
		self->_cardContainer.layer.borderColor = focused
			? TSGlassFocusRingColor().CGColor
			: TSGlassHairlineColor(YES).CGColor;
		self.layer.shadowColor = focused ? TSGlassAccentColor().CGColor : UIColor.blackColor.CGColor;
		self.layer.shadowOpacity = focused ? 0.36f : 0.0f;
		self.layer.shadowRadius = 20.0f;
		self.layer.shadowOffset = CGSizeMake(0, 10);
	} completion:nil];
}

- (void)configureWithAppInfo:(TSAppInfo *)appInfo icon:(UIImage *)icon sizeBytes:(NSNumber *)sizeBytes
{
	BOOL widescreenArt = (icon != nil && icon.size.width > icon.size.height * 1.15);
	if(widescreenArt)
	{
		_backdropImageView.image = icon;
		_backdropImageView.hidden = NO;
		_backdropImageView.alpha = 1.0;
		_backdropBlurView.hidden = YES;
		_iconImageView.hidden = YES;
		_iconImageView.image = nil;
	}
	else
	{
		_backdropImageView.image = nil;
		_backdropImageView.hidden = YES;
		_backdropBlurView.hidden = YES;
		_iconImageView.hidden = (icon == nil);
		_iconImageView.image = icon;
	}
	_nameLabel.text = [appInfo displayName] ?: @"Unknown App";

	NSString *ver = [appInfo versionString] ?: @"";
	NSString *bid = [appInfo bundleIdentifier] ?: @"";
	_metaLabel.text = ver.length ? [NSString stringWithFormat:@"v%@ • %@", ver, bid] : bid;

	if(sizeBytes && sizeBytes.longLongValue > 0)
	{
		_sizeBadgeLabel.text = [NSByteCountFormatter stringFromByteCount:sizeBytes.longLongValue countStyle:NSByteCountFormatterCountStyleFile];
		_sizeBadgeView.hidden = NO;
	}
	else
	{
		_sizeBadgeLabel.text = @"Calculating…";
		_sizeBadgeView.hidden = NO;
	}

	_regBadgeLabel.text = [appInfo registrationState] ?: @"System";
	_authorityBadgeLabel.text = APP_NAME;

	BOOL debuggable = [appInfo isDebuggable];
	_jitBadgeView.hidden = !debuggable;
	_jitBadgeLabel.text = @"JIT";
}

@end

@interface TSAppTableViewController () <UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout>
@end

@implementation TSAppTableViewController
{
	NSArray<TSAppInfo *> *_allAppInfos;
	TSAppsFilterMode _filterMode;
	NSInteger _loadGeneration;

	UILabel *_summaryLabel;
	UIView *_summaryTrackView;
	UIView *_summaryFillView;
	NSLayoutConstraint *_summaryFillWidthConstraint;

	UIStackView *_filterStack;
	TSGlassPillButton *_allFilterButton;
	TSGlassPillButton *_systemFilterButton;
	TSGlassPillButton *_userFilterButton;
	TSGlassPillButton *_jitFilterButton;
	TSGlassPillButton *_searchClearButton;

	UICollectionView *_collectionView;
	UIView *_emptyContainer;
	UILabel *_emptyTitleLabel;
	UILabel *_emptySubtitleLabel;
	TSGlassPillButton *_emptyInstallButton;
	TSGlassPillButton *_emptyClearButton;

	UILabel *_footerHintLabel;
	NSString *_focusedHintSuffix;
}

- (instancetype)init
{
	self = [super initWithNibName:nil bundle:nil];
	if(self)
	{
		_placeholderIcon = [UIImage _applicationIconImageForBundleIdentifier:@"com.apple.WebSheet" format:iconFormatToUse() scale:[UIScreen mainScreen].scale];
		_cachedIcons = [NSMutableDictionary new];
		_cachedSizes = [NSMutableDictionary new];
		_filterMode = TSAppsFilterAll;
		[self loadAppInfos];
		[[LSApplicationWorkspace defaultWorkspace] addObserver:self];
	}
	return self;
}

- (void)dealloc
{
	[[LSApplicationWorkspace defaultWorkspace] removeObserver:self];
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad
{
	[super viewDidLoad];
	self.view.backgroundColor = UIColor.clearColor;
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadTable) name:@"ApplicationsChanged" object:nil];

	[self buildUI];
	[self applyFilteredInfosAndRefresh];
}

- (void)viewWillAppear:(BOOL)animated
{
	[super viewWillAppear:animated];
	[self updatePersistenceHint];
}

- (void)buildUI
{
	_summaryLabel = [UILabel new];
	_summaryLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_summaryLabel.font = [UIFont systemFontOfSize:22 weight:UIFontWeightSemibold];
	_summaryLabel.textColor = UIColor.labelColor;
	[self.view addSubview:_summaryLabel];

	_summaryTrackView = [UIView new];
	_summaryTrackView.translatesAutoresizingMaskIntoConstraints = NO;
	_summaryTrackView.layer.cornerRadius = 3;
	_summaryTrackView.clipsToBounds = YES;
	[self.view addSubview:_summaryTrackView];

	_summaryFillView = [UIView new];
	_summaryFillView.translatesAutoresizingMaskIntoConstraints = NO;
	_summaryFillView.layer.cornerRadius = 3;
	_summaryFillView.backgroundColor = TSGlassAccentColor();
	[_summaryTrackView addSubview:_summaryFillView];
	_summaryFillWidthConstraint = [_summaryFillView.widthAnchor constraintEqualToConstant:0];

	// Filter pill bar
	UIView *filterContainer = [UIView new];
	filterContainer.translatesAutoresizingMaskIntoConstraints = NO;
	filterContainer.layer.cornerRadius = 22;
	filterContainer.layer.borderWidth = 1.0;
	filterContainer.tag = 9001;
	[self.view addSubview:filterContainer];

	_allFilterButton = [self makeFilterButtonWithTitle:@"All (0)" mode:TSAppsFilterAll];
	_systemFilterButton = [self makeFilterButtonWithTitle:@"System (0)" mode:TSAppsFilterSystem];
	_userFilterButton = [self makeFilterButtonWithTitle:@"User (0)" mode:TSAppsFilterUser];
	_jitFilterButton = [self makeFilterButtonWithTitle:@"JIT (0)" mode:TSAppsFilterJIT];

	_filterStack = [[UIStackView alloc] initWithArrangedSubviews:@[_allFilterButton, _systemFilterButton, _userFilterButton, _jitFilterButton]];
	_filterStack.translatesAutoresizingMaskIntoConstraints = NO;
	_filterStack.axis = UILayoutConstraintAxisHorizontal;
	_filterStack.spacing = 6;
	[filterContainer addSubview:_filterStack];

	_searchClearButton = [[TSGlassPillButton alloc] initWithTitle:@"Clear Search" symbolName:@"xmark.circle" style:TSGlassPillStyleAccent];
	_searchClearButton.fontSize = 17;
	_searchClearButton.cornerRadius = 18;
	_searchClearButton.hidden = YES;
	[_searchClearButton addTarget:self action:@selector(clearSearchTapped) forControlEvents:UIControlEventPrimaryActionTriggered];
	[self.view addSubview:_searchClearButton];

	UICollectionViewFlowLayout *layout = [UICollectionViewFlowLayout new];
	layout.minimumInteritemSpacing = 28;
	layout.minimumLineSpacing = 28;
	layout.sectionInset = UIEdgeInsetsMake(12, 80, 28, 80);

	_collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
	_collectionView.translatesAutoresizingMaskIntoConstraints = NO;
	_collectionView.backgroundColor = UIColor.clearColor;
	_collectionView.clipsToBounds = YES;
	_collectionView.remembersLastFocusedIndexPath = YES;
	_collectionView.dataSource = self;
	_collectionView.delegate = self;
	[_collectionView registerClass:[TSAppGridCardCell class] forCellWithReuseIdentifier:@"AppCardCell"];
	[self.view addSubview:_collectionView];

	// Empty state view
	_emptyContainer = [UIView new];
	_emptyContainer.translatesAutoresizingMaskIntoConstraints = NO;
	_emptyContainer.layer.cornerRadius = 24;
	_emptyContainer.layer.borderWidth = 1.0;
	_emptyContainer.hidden = YES;
	[self.view addSubview:_emptyContainer];

	UIImageView *emptyIcon = [[UIImageView alloc] initWithImage:TSGlassSymbolImage(@"square.stack.3d.up", 46, UIImageSymbolWeightMedium)];
	emptyIcon.translatesAutoresizingMaskIntoConstraints = NO;
	emptyIcon.tintColor = [UIColor colorWithRed:0.25 green:0.68 blue:1.0 alpha:1.0];
	[_emptyContainer addSubview:emptyIcon];

	_emptyTitleLabel = [UILabel new];
	_emptyTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_emptyTitleLabel.font = [UIFont systemFontOfSize:28 weight:UIFontWeightBold];
	_emptyTitleLabel.textColor = UIColor.labelColor;
	_emptyTitleLabel.textAlignment = NSTextAlignmentCenter;
	[_emptyContainer addSubview:_emptyTitleLabel];

	_emptySubtitleLabel = [UILabel new];
	_emptySubtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_emptySubtitleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightRegular];
	_emptySubtitleLabel.textColor = UIColor.secondaryLabelColor;
	_emptySubtitleLabel.textAlignment = NSTextAlignmentCenter;
	_emptySubtitleLabel.numberOfLines = 0;
	[_emptyContainer addSubview:_emptySubtitleLabel];

	_emptyInstallButton = [[TSGlassPillButton alloc] initWithTitle:@"Install IPA from URL" symbolName:@"plus" style:TSGlassPillStyleAccent];
	[_emptyInstallButton addTarget:self action:@selector(installFromURLTapped) forControlEvents:UIControlEventPrimaryActionTriggered];

	_emptyClearButton = [[TSGlassPillButton alloc] initWithTitle:@"Show All Apps" symbolName:@"arrow.uturn.backward" style:TSGlassPillStyleSecondary];
	[_emptyClearButton addTarget:self action:@selector(clearFiltersTapped) forControlEvents:UIControlEventPrimaryActionTriggered];

	UIStackView *emptyButtons = [[UIStackView alloc] initWithArrangedSubviews:@[_emptyInstallButton, _emptyClearButton]];
	emptyButtons.translatesAutoresizingMaskIntoConstraints = NO;
	emptyButtons.axis = UILayoutConstraintAxisHorizontal;
	emptyButtons.spacing = 16;
	[_emptyContainer addSubview:emptyButtons];

	// Footer hint bar
	UIView *footerPill = [UIView new];
	footerPill.translatesAutoresizingMaskIntoConstraints = NO;
	footerPill.layer.cornerRadius = 14;
	footerPill.layer.borderWidth = 1.0;
	footerPill.tag = 9002;
	[self.view addSubview:footerPill];

	_footerHintLabel = [UILabel new];
	_footerHintLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_footerHintLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightMedium];
	_footerHintLabel.textColor = UIColor.secondaryLabelColor;
	_footerHintLabel.textAlignment = NSTextAlignmentCenter;
	[footerPill addSubview:_footerHintLabel];

	[NSLayoutConstraint activateConstraints:@[
		[_summaryLabel.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:8],
		[_summaryLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:80],

		[_summaryTrackView.topAnchor constraintEqualToAnchor:_summaryLabel.bottomAnchor constant:8],
		[_summaryTrackView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:80],
		[_summaryTrackView.widthAnchor constraintEqualToConstant:340],
		[_summaryTrackView.heightAnchor constraintEqualToConstant:6],

		[_summaryFillView.topAnchor constraintEqualToAnchor:_summaryTrackView.topAnchor],
		[_summaryFillView.bottomAnchor constraintEqualToAnchor:_summaryTrackView.bottomAnchor],
		[_summaryFillView.leadingAnchor constraintEqualToAnchor:_summaryTrackView.leadingAnchor],
		_summaryFillWidthConstraint,

		[filterContainer.centerYAnchor constraintEqualToAnchor:_summaryLabel.bottomAnchor constant:-2],
		[filterContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-80],

		[_filterStack.topAnchor constraintEqualToAnchor:filterContainer.topAnchor constant:4],
		[_filterStack.bottomAnchor constraintEqualToAnchor:filterContainer.bottomAnchor constant:-4],
		[_filterStack.leadingAnchor constraintEqualToAnchor:filterContainer.leadingAnchor constant:4],
		[_filterStack.trailingAnchor constraintEqualToAnchor:filterContainer.trailingAnchor constant:-4],

		[_searchClearButton.centerYAnchor constraintEqualToAnchor:filterContainer.centerYAnchor],
		[_searchClearButton.trailingAnchor constraintEqualToAnchor:filterContainer.leadingAnchor constant:-14],

		[_collectionView.topAnchor constraintEqualToAnchor:_summaryTrackView.bottomAnchor constant:16],
		[_collectionView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
		[_collectionView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
		[_collectionView.bottomAnchor constraintEqualToAnchor:footerPill.topAnchor constant:-12],

		[_emptyContainer.centerXAnchor constraintEqualToAnchor:_collectionView.centerXAnchor],
		[_emptyContainer.centerYAnchor constraintEqualToAnchor:_collectionView.centerYAnchor constant:-12],
		[_emptyContainer.widthAnchor constraintEqualToConstant:780],

		[emptyIcon.topAnchor constraintEqualToAnchor:_emptyContainer.topAnchor constant:36],
		[emptyIcon.centerXAnchor constraintEqualToAnchor:_emptyContainer.centerXAnchor],

		[_emptyTitleLabel.topAnchor constraintEqualToAnchor:emptyIcon.bottomAnchor constant:16],
		[_emptyTitleLabel.leadingAnchor constraintEqualToAnchor:_emptyContainer.leadingAnchor constant:36],
		[_emptyTitleLabel.trailingAnchor constraintEqualToAnchor:_emptyContainer.trailingAnchor constant:-36],

		[_emptySubtitleLabel.topAnchor constraintEqualToAnchor:_emptyTitleLabel.bottomAnchor constant:8],
		[_emptySubtitleLabel.leadingAnchor constraintEqualToAnchor:_emptyContainer.leadingAnchor constant:36],
		[_emptySubtitleLabel.trailingAnchor constraintEqualToAnchor:_emptyContainer.trailingAnchor constant:-36],

		[emptyButtons.topAnchor constraintEqualToAnchor:_emptySubtitleLabel.bottomAnchor constant:24],
		[emptyButtons.centerXAnchor constraintEqualToAnchor:_emptyContainer.centerXAnchor],
		[emptyButtons.bottomAnchor constraintEqualToAnchor:_emptyContainer.bottomAnchor constant:-34],

		[footerPill.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-22],
		[footerPill.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
		[_footerHintLabel.topAnchor constraintEqualToAnchor:footerPill.topAnchor constant:8],
		[_footerHintLabel.bottomAnchor constraintEqualToAnchor:footerPill.bottomAnchor constant:-8],
		[_footerHintLabel.leadingAnchor constraintEqualToAnchor:footerPill.leadingAnchor constant:22],
		[_footerHintLabel.trailingAnchor constraintEqualToAnchor:footerPill.trailingAnchor constant:-22]
	]];

	[self applyAppearance];
	[self updatePersistenceHint];
}

- (TSGlassPillButton *)makeFilterButtonWithTitle:(NSString *)title mode:(TSAppsFilterMode)mode
{
	TSGlassPillButton *btn = [[TSGlassPillButton alloc] initWithTitle:title symbolName:nil style:TSGlassPillStyleSecondary];
	btn.tag = mode;
	btn.borderlessWhenUnfocused = YES;
	btn.fontSize = 17;
	btn.cornerRadius = 18;
	[btn addTarget:self action:@selector(filterButtonTapped:) forControlEvents:UIControlEventPrimaryActionTriggered];
	return btn;
}

- (void)applyAppearance
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	_summaryTrackView.backgroundColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.12] : [UIColor colorWithWhite:0.0 alpha:0.10];

	UIView *filterContainer = [self.view viewWithTag:9001];
	filterContainer.backgroundColor = TSGlassSurfaceColor(dark);
	filterContainer.layer.borderColor = TSGlassHairlineColor(dark).CGColor;

	UIView *footerPill = [self.view viewWithTag:9002];
	footerPill.backgroundColor = UIColor.clearColor;
	footerPill.layer.borderWidth = 0.0;
	footerPill.layer.borderColor = UIColor.clearColor.CGColor;

	_emptyContainer.backgroundColor = TSGlassSurfaceColor(dark);
	_emptyContainer.layer.borderColor = TSGlassHairlineColor(dark).CGColor;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self applyAppearance];
	[_collectionView reloadData];
}

#pragma mark - Data Loading & Filtering

- (void)loadAppInfos
{
	NSArray *appPaths = [[TSApplicationsManager sharedInstance] installedAppPaths];
	NSMutableArray<TSAppInfo *> *appInfos = [NSMutableArray new];

	for(NSString *appPath in appPaths)
	{
		TSAppInfo *appInfo = [[TSAppInfo alloc] initWithAppBundlePath:appPath];
		[appInfo sync_loadBasicInfo];
		[appInfos addObject:appInfo];
	}

	[appInfos sortUsingComparator:^(TSAppInfo *a, TSAppInfo *b) {
		return [[a displayName] localizedStandardCompare:[b displayName]];
	}];

	_allAppInfos = [appInfos copy];
	[self startAsyncSizeCalculationForApps:_allAppInfos];
}

- (void)startAsyncSizeCalculationForApps:(NSArray<TSAppInfo *> *)apps
{
	_loadGeneration += 1;
	NSInteger generation = _loadGeneration;
	__weak typeof(self) weakSelf = self;

	dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
		for(TSAppInfo *info in apps)
		{
			TSAppTableViewController *strongSelf = weakSelf;
			if(!strongSelf || strongSelf->_loadGeneration != generation) return;
			NSString *path = [info bundlePath];
			if(!path.length) continue;

			@synchronized(strongSelf->_cachedSizes)
			{
				if(strongSelf->_cachedSizes[path]) continue;
			}

			int64_t bytes = [self computeDirectorySizeAtPath:path];
			dispatch_async(dispatch_get_main_queue(), ^{
				TSAppTableViewController *mainSelf = weakSelf;
				if(!mainSelf || mainSelf->_loadGeneration != generation) return;
				@synchronized(mainSelf->_cachedSizes)
				{
					mainSelf->_cachedSizes[path] = @(bytes);
				}
				[mainSelf updateSummaryStats];
				NSUInteger idx = [mainSelf->_cachedAppInfos indexOfObject:info];
				if(idx != NSNotFound && idx < (NSUInteger)[mainSelf->_collectionView numberOfItemsInSection:0])
				{
					NSIndexPath *ip = [NSIndexPath indexPathForItem:(NSInteger)idx inSection:0];
					[mainSelf->_collectionView reloadItemsAtIndexPaths:@[ip]];
				}
			});
		}
	});
}

- (int64_t)computeDirectorySizeAtPath:(NSString *)path
{
	int64_t total = 0;
	NSDirectoryEnumerator *enumerator = [NSFileManager.defaultManager enumeratorAtURL:[NSURL fileURLWithPath:path]
	                                                       includingPropertiesForKeys:@[NSURLIsRegularFileKey, NSURLTotalFileAllocatedSizeKey, NSURLFileAllocatedSizeKey]
	                                                                          options:0
	                                                                     errorHandler:nil];
	for(NSURL *itemURL in enumerator)
	{
		NSNumber *isReg = nil;
		[itemURL getResourceValue:&isReg forKey:NSURLIsRegularFileKey error:nil];
		if(!isReg.boolValue) continue;
		NSNumber *alloc = nil;
		[itemURL getResourceValue:&alloc forKey:NSURLTotalFileAllocatedSizeKey error:nil];
		if(!alloc) [itemURL getResourceValue:&alloc forKey:NSURLFileAllocatedSizeKey error:nil];
		total += alloc.longLongValue;
	}
	return total;
}

- (void)applyFilteredInfosAndRefresh
{
	NSUInteger systemCount = 0;
	NSUInteger userCount = 0;
	NSUInteger jitCount = 0;

	NSMutableArray<TSAppInfo *> *filtered = [NSMutableArray array];
	for(TSAppInfo *info in _allAppInfos)
	{
		NSString *reg = [info registrationState];
		BOOL isSys = [reg isEqualToString:@"System"];
		BOOL isUsr = [reg isEqualToString:@"User"];
		BOOL isJit = [info isDebuggable];
		if(isSys) systemCount++;
		if(isUsr) userCount++;
		if(isJit) jitCount++;

		if(_filterMode == TSAppsFilterSystem && !isSys) continue;
		if(_filterMode == TSAppsFilterUser && !isUsr) continue;
		if(_filterMode == TSAppsFilterJIT && !isJit) continue;

		if(_searchKey.length > 0)
		{
			NSString *name = [info displayName] ?: @"";
			NSString *bid = [info bundleIdentifier] ?: @"";
			BOOL match = ([name rangeOfString:_searchKey options:NSCaseInsensitiveSearch].location != NSNotFound) ||
			             ([bid rangeOfString:_searchKey options:NSCaseInsensitiveSearch].location != NSNotFound);
			if(!match) continue;
		}
		[filtered addObject:info];
	}

	_cachedAppInfos = [filtered copy];

	[_allFilterButton setTitle:[NSString stringWithFormat:@"All (%lu)", (unsigned long)_allAppInfos.count] symbolName:nil];
	[_systemFilterButton setTitle:[NSString stringWithFormat:@"System (%lu)", (unsigned long)systemCount] symbolName:nil];
	[_userFilterButton setTitle:[NSString stringWithFormat:@"User (%lu)", (unsigned long)userCount] symbolName:nil];
	[_jitFilterButton setTitle:[NSString stringWithFormat:@"JIT (%lu)", (unsigned long)jitCount] symbolName:nil];

	_allFilterButton.selectedTab = (_filterMode == TSAppsFilterAll);
	_systemFilterButton.selectedTab = (_filterMode == TSAppsFilterSystem);
	_userFilterButton.selectedTab = (_filterMode == TSAppsFilterUser);
	_jitFilterButton.selectedTab = (_filterMode == TSAppsFilterJIT);

	if(_searchKey.length > 0)
	{
		_searchClearButton.hidden = NO;
		[_searchClearButton setTitle:[NSString stringWithFormat:@"\"%@\"", _searchKey] symbolName:@"xmark.circle"];
	}
	else
	{
		_searchClearButton.hidden = YES;
	}

	[self updateSummaryStats];
	[self updateEmptyState];
	[_collectionView reloadData];
}

- (void)updateSummaryStats
{
	int64_t totalAppsBytes = [self totalInstalledAppsBytes];
	NSUInteger count = _cachedAppInfos.count;
	NSString *sizeStr = totalAppsBytes > 0
		? [NSByteCountFormatter stringFromByteCount:totalAppsBytes countStyle:NSByteCountFormatterCountStyleFile]
		: @"0 bytes";
	_summaryLabel.text = [NSString stringWithFormat:@"Installed Apps (%lu) • %@", (unsigned long)count, sizeStr];

	int64_t devUsed = 0, devTotal = 0;
	TSGetDeviceStorageBytes(&devUsed, &devTotal);
	CGFloat fraction = (devTotal > 0 && totalAppsBytes > 0) ? MIN(1.0, MAX(0.04, (CGFloat)totalAppsBytes / (CGFloat)devTotal)) : 0.0;
	_summaryFillWidthConstraint.constant = 340.0 * fraction;

	if(self.onStatsChanged)
	{
		self.onStatsChanged(_allAppInfos.count, totalAppsBytes);
	}
}

- (void)updateEmptyState
{
	BOOL empty = (_cachedAppInfos.count == 0);
	_emptyContainer.hidden = !empty;
	_collectionView.hidden = empty;
	if(!empty) return;

	if(_allAppInfos.count == 0)
	{
		_emptyTitleLabel.text = @"No TrollStore Apps Installed";
		_emptySubtitleLabel.text = @"Install an IPA or TIPA from the Cloud tab or from a direct URL.";
		_emptyInstallButton.hidden = NO;
		_emptyClearButton.hidden = YES;
	}
	else
	{
		_emptyTitleLabel.text = @"No Matching Apps";
		_emptySubtitleLabel.text = _searchKey.length > 0
			? [NSString stringWithFormat:@"No installed apps match \"%@\".", _searchKey]
			: @"No installed apps match the selected filter.";
		_emptyInstallButton.hidden = YES;
		_emptyClearButton.hidden = NO;
	}
}

- (void)updatePersistenceHint
{
#ifdef TROLLSTORE_LITE
	NSString *helperStatus = @"Jailbroken Mode";
	if(_focusedHintSuffix.length > 0)
	{
		_footerHintLabel.text = [NSString stringWithFormat:@"%@ • %@", _focusedHintSuffix, helperStatus];
	}
	else
	{
		_footerHintLabel.text = [NSString stringWithFormat:@"Press Select for App Options • %@", helperStatus];
	}
#else
	NSString *helperStatus = @"Not Installed";
	if([NSFileManager.defaultManager fileExistsAtPath:@"/Applications/TrollStorePersistenceHelper.app"])
	{
		helperStatus = @"Standalone App";
	}
	else
	{
		LSApplicationProxy *proxy = findPersistenceHelperApp(PERSISTENCE_HELPER_TYPE_ALL);
		if(proxy) helperStatus = [proxy localizedName] ?: @"Active";
	}

	if(_focusedHintSuffix.length > 0)
	{
		_footerHintLabel.text = [NSString stringWithFormat:@"%@ • Persistence Helper: %@", _focusedHintSuffix, helperStatus];
	}
	else
	{
		_footerHintLabel.text = [NSString stringWithFormat:@"Press Select for App Options • Persistence Helper: %@", helperStatus];
	}
#endif
}

- (NSUInteger)totalInstalledAppCount
{
	return _allAppInfos.count;
}

- (int64_t)totalInstalledAppsBytes
{
	int64_t total = 0;
	@synchronized(_cachedSizes)
	{
		for(TSAppInfo *info in _allAppInfos)
		{
			NSString *path = [info bundlePath];
			NSNumber *sz = path ? _cachedSizes[path] : nil;
			if(sz) total += sz.longLongValue;
		}
	}
	return total;
}

- (void)reloadTable
{
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		[self loadAppInfos];
		dispatch_async(dispatch_get_main_queue(), ^{
			[self applyFilteredInfosAndRefresh];
		});
	});
}

#pragma mark - Actions

- (void)filterButtonTapped:(TSGlassPillButton *)sender
{
	_filterMode = (TSAppsFilterMode)sender.tag;
	[self applyFilteredInfosAndRefresh];
}

- (void)clearSearchTapped
{
	_searchKey = nil;
	[self applyFilteredInfosAndRefresh];
}

- (void)clearFiltersTapped
{
	_searchKey = nil;
	_filterMode = TSAppsFilterAll;
	[self applyFilteredInfosAndRefresh];
}

- (void)presentSearchPrompt
{
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Search Installed Apps" message:@"Enter an app name or bundle identifier." preferredStyle:UIAlertControllerStyleAlert];
	[alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
		textField.placeholder = @"App name or bundle ID";
		textField.text = self->_searchKey;
		textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
		textField.autocorrectionType = UITextAutocorrectionTypeNo;
	}];
	__weak typeof(self) weakSelf = self;
	[alert addAction:[UIAlertAction actionWithTitle:@"Search" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		TSAppTableViewController *strongSelf = weakSelf;
		if(!strongSelf) return;
		strongSelf->_searchKey = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
		[strongSelf applyFilteredInfosAndRefresh];
	}]];
	if(_searchKey.length > 0)
	{
		[alert addAction:[UIAlertAction actionWithTitle:@"Clear Search" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
			[weakSelf clearSearchTapped];
		}]];
	}
	[alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[TSPresentationDelegate presentViewController:alert animated:YES completion:nil];
}

- (void)installFromURLTapped
{
	dispatch_async(dispatch_get_main_queue(), ^{
		UIAlertController *installURLController = [UIAlertController alertControllerWithTitle:@"Install from URL" message:@"" preferredStyle:UIAlertControllerStyleAlert];

		[installURLController addTextFieldWithConfigurationHandler:^(UITextField *textField) {
			textField.placeholder = @"https://example.com/app.ipa";
			textField.keyboardType = UIKeyboardTypeURL;
			textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
			textField.autocorrectionType = UITextAutocorrectionTypeNo;
		}];

		UIAlertAction *installAction = [UIAlertAction actionWithTitle:@"Install" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			[TSPresentationDelegate startActivity:@"Downloading"];

			dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
				NSString *URLString = installURLController.textFields.firstObject.text;
				NSURL *remoteURL = [NSURL URLWithString:URLString];

				[TSInstallationController handleAppInstallFromRemoteURL:remoteURL completion:nil];

				dispatch_async(dispatch_get_main_queue(), ^{
					[TSPresentationDelegate stopActivityWithCompletion:nil];
				});
			});
		}];
		[installURLController addAction:installAction];

		UIAlertAction *cancelAction = [UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil];
		[installURLController addAction:cancelAction];

		[TSPresentationDelegate presentViewController:installURLController animated:YES completion:nil];
	});
}

- (void)openAppPressedForIndex:(NSInteger)index enableJIT:(BOOL)enableJIT
{
	if(index < 0 || index >= (NSInteger)_cachedAppInfos.count) return;
	TSApplicationsManager *appsManager = [TSApplicationsManager sharedInstance];

	TSAppInfo *appInfo = _cachedAppInfos[(NSUInteger)index];
	NSString *appId = [appInfo bundleIdentifier];
	BOOL didOpen = [appsManager openApplicationWithBundleID:appId];

	if(!didOpen)
	{
		NSString *failMessage = @"";
		if([[appInfo registrationState] isEqualToString:@"User"])
		{
			failMessage = @"This app was not able to launch because it has a \"User\" registration state, register it as \"System\" and try again.";
		}

		NSString *failTitle = [NSString stringWithFormat:@"Failed to open %@", appId];
		UIAlertController *didFailController = [UIAlertController alertControllerWithTitle:failTitle message:failMessage preferredStyle:UIAlertControllerStyleAlert];
		[didFailController addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
		[TSPresentationDelegate presentViewController:didFailController animated:YES completion:nil];
	}
	else if(enableJIT)
	{
		int ret = [appsManager enableJITForBundleID:appId];
		if(ret != 0)
		{
			UIAlertController *errorAlert = [UIAlertController alertControllerWithTitle:@"Error" message:[NSString stringWithFormat:@"Error enabling JIT: trollstorehelper returned %d", ret] preferredStyle:UIAlertControllerStyleAlert];
			[errorAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];
			[TSPresentationDelegate presentViewController:errorAlert animated:YES completion:nil];
		}
	}
}

- (void)showDetailsPressedForIndex:(NSInteger)index
{
	if(index < 0 || index >= (NSInteger)_cachedAppInfos.count) return;
	TSAppInfo *appInfo = _cachedAppInfos[(NSUInteger)index];

	[appInfo loadInfoWithCompletion:^(NSError *error) {
		dispatch_async(dispatch_get_main_queue(), ^{
			if(!error)
			{
				UIAlertController *detailsAlert = [UIAlertController alertControllerWithTitle:@"" message:@"" preferredStyle:UIAlertControllerStyleAlert];
				detailsAlert.attributedTitle = [appInfo detailedInfoTitle];
				detailsAlert.attributedMessage = [appInfo detailedInfoDescription];
				[detailsAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];
				[TSPresentationDelegate presentViewController:detailsAlert animated:YES completion:nil];
			}
			else
			{
				UIAlertController *errorAlert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Parse Error %ld", (long)error.code] message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
				[errorAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];
				[TSPresentationDelegate presentViewController:errorAlert animated:YES completion:nil];
			}
		});
	}];
}

- (void)changeAppRegistrationForIndex:(NSInteger)index toState:(NSString *)newState
{
	if(index < 0 || index >= (NSInteger)_cachedAppInfos.count) return;
	TSAppInfo *appInfo = _cachedAppInfos[(NSUInteger)index];

	if([newState isEqualToString:@"User"])
	{
		NSString *title = [NSString stringWithFormat:@"Switching '%@' to \"User\" Registration", [appInfo displayName]];
		UIAlertController *confirmationAlert = [UIAlertController alertControllerWithTitle:title message:@"Switching this app to a \"User\" registration will make it unlaunchable after the next respring because the bugs exploited in TrollStore only affect apps registered as \"System\".\nWhen you're done making changes, switch it back to \"System\" state in TrollStore." preferredStyle:UIAlertControllerStyleAlert];

		[confirmationAlert addAction:[UIAlertAction actionWithTitle:@"Switch to \"User\"" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
			[[TSApplicationsManager sharedInstance] changeAppRegistration:[appInfo bundlePath] toState:newState];
			[appInfo sync_loadBasicInfo];
			[self applyFilteredInfosAndRefresh];
		}]];
		[confirmationAlert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
		[TSPresentationDelegate presentViewController:confirmationAlert animated:YES completion:nil];
	}
	else
	{
		[[TSApplicationsManager sharedInstance] changeAppRegistration:[appInfo bundlePath] toState:newState];
		[appInfo sync_loadBasicInfo];
		[self applyFilteredInfosAndRefresh];

		NSString *title = [NSString stringWithFormat:@"Switched '%@' to \"System\" Registration", [appInfo displayName]];
		UIAlertController *infoAlert = [UIAlertController alertControllerWithTitle:title message:@"The app has been switched to the \"System\" registration state and will become launchable again after a respring." preferredStyle:UIAlertControllerStyleAlert];
		[infoAlert addAction:[UIAlertAction actionWithTitle:@"Respring" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			respring();
		}]];
		[infoAlert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleDefault handler:nil]];
		[TSPresentationDelegate presentViewController:infoAlert animated:YES completion:nil];
	}
}

- (void)uninstallPressedForIndex:(NSInteger)index
{
	if(index < 0 || index >= (NSInteger)_cachedAppInfos.count) return;
	TSApplicationsManager *appsManager = [TSApplicationsManager sharedInstance];
	TSAppInfo *appInfo = _cachedAppInfos[(NSUInteger)index];

	NSString *appPath = [appInfo bundlePath];
	NSString *appId = [appInfo bundleIdentifier];
	NSString *appName = [appInfo displayName];

	UIAlertController *confirmAlert = [UIAlertController alertControllerWithTitle:@"Confirm Uninstallation" message:[NSString stringWithFormat:@"Uninstalling the app '%@' will delete the app and all data associated to it.", appName] preferredStyle:UIAlertControllerStyleAlert];
	[confirmAlert addAction:[UIAlertAction actionWithTitle:@"Uninstall" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		if(appId) [appsManager uninstallApp:appId];
		else [appsManager uninstallAppByPath:appPath];
	}]];
	[confirmAlert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[TSPresentationDelegate presentViewController:confirmAlert animated:YES completion:nil];
}

#pragma mark - UICollectionViewDataSource & Delegate

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section
{
	return (NSInteger)_cachedAppInfos.count;
}

- (__kindof UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath
{
	TSAppGridCardCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"AppCardCell" forIndexPath:indexPath];
	TSAppInfo *appInfo = _cachedAppInfos[(NSUInteger)indexPath.item];
	NSString *appId = [appInfo bundleIdentifier];
	UIImage *icon = nil;
	if(appId.length > 0)
	{
		icon = _cachedIcons[appId];
		if(!icon)
		{
			icon = [UIImage _applicationIconImageForBundleIdentifier:appId format:iconFormatToUse() scale:UIScreen.mainScreen.scale];
			if(!icon) icon = [appInfo iconForSize:CGSizeMake(256, 256)];
			if(icon) _cachedIcons[appId] = icon;
		}
	}
	if(!icon) icon = _placeholderIcon;

	NSNumber *sz = nil;
	NSString *path = [appInfo bundlePath];
	if(path.length)
	{
		@synchronized(_cachedSizes) { sz = _cachedSizes[path]; }
	}
	[cell configureWithAppInfo:appInfo icon:icon sizeBytes:sz];
	return cell;
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)collectionViewLayout sizeForItemAtIndexPath:(NSIndexPath *)indexPath
{
	CGFloat width = CGRectGetWidth(collectionView.bounds);
	if(width <= 0) width = 1920;
	CGFloat available = width - 160.0 - (28.0 * 2.0);
	CGFloat itemWidth = floor(available / 3.0);
	if(itemWidth < 320) itemWidth = 320;
	return CGSizeMake(itemWidth, 256);
}

- (void)collectionView:(UICollectionView *)collectionView didUpdateFocusInContext:(UICollectionViewFocusUpdateContext *)context withAnimationCoordinator:(UIFocusAnimationCoordinator *)coordinator
{
	if(context.nextFocusedIndexPath && context.nextFocusedIndexPath.item < (NSInteger)_cachedAppInfos.count)
	{
		TSAppInfo *info = _cachedAppInfos[(NSUInteger)context.nextFocusedIndexPath.item];
		_focusedHintSuffix = [NSString stringWithFormat:@"Select: Options (%@ • %@)", [info displayName] ?: @"", [info registrationState] ?: @"System"];
	}
	else
	{
		_focusedHintSuffix = nil;
	}
	[self updatePersistenceHint];
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath
{
	if(indexPath.item >= (NSInteger)_cachedAppInfos.count) return;
	TSAppInfo *appInfo = _cachedAppInfos[(NSUInteger)indexPath.item];
	NSString *appId = [appInfo bundleIdentifier];
	NSString *appName = [appInfo displayName];

	UIAlertController *appSelectAlert = [UIAlertController alertControllerWithTitle:appName ?: @"" message:appId ?: @"" preferredStyle:UIAlertControllerStyleActionSheet];

	[appSelectAlert addAction:[UIAlertAction actionWithTitle:@"Open" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		[self openAppPressedForIndex:indexPath.item enableJIT:NO];
	}]];

	if([appInfo isDebuggable])
	{
		[appSelectAlert addAction:[UIAlertAction actionWithTitle:@"Open with JIT" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			[self openAppPressedForIndex:indexPath.item enableJIT:YES];
		}]];
	}

	[appSelectAlert addAction:[UIAlertAction actionWithTitle:@"Show Details" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		[self showDetailsPressedForIndex:indexPath.item];
	}]];

	NSString *switchState = nil;
	NSString *registrationState = [appInfo registrationState];
	UIAlertActionStyle switchActionStyle = UIAlertActionStyleDefault;
	if([registrationState isEqualToString:@"System"])
	{
		switchState = @"User";
		switchActionStyle = UIAlertActionStyleDestructive;
	}
	else if([registrationState isEqualToString:@"User"])
	{
		switchState = @"System";
		switchActionStyle = UIAlertActionStyleDefault;
	}

	if(switchState)
	{
		[appSelectAlert addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Switch to \"%@\" Registration", switchState] style:switchActionStyle handler:^(UIAlertAction *action) {
			[self changeAppRegistrationForIndex:indexPath.item toState:switchState];
		}]];
	}

	[appSelectAlert addAction:[UIAlertAction actionWithTitle:@"Uninstall App" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		[self uninstallPressedForIndex:indexPath.item];
	}]];

	[appSelectAlert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[TSPresentationDelegate presentViewController:appSelectAlert animated:YES completion:nil];
}

#pragma mark - LSApplicationWorkspaceObserverProtocol

- (void)purgeCachedIconsForApps:(NSArray<LSApplicationProxy *> *)apps
{
	for(LSApplicationProxy *appProxy in apps)
	{
		NSString *appId = appProxy.bundleIdentifier;
		if(appId) [_cachedIcons removeObjectForKey:appId];
		NSString *path = appProxy.bundleURL.path;
		if(path)
		{
			@synchronized(_cachedSizes) { [_cachedSizes removeObjectForKey:path]; }
		}
	}
}

- (void)applicationsDidInstall:(NSArray<LSApplicationProxy *> *)apps
{
	[self purgeCachedIconsForApps:apps];
	[self reloadTable];
}

- (void)applicationsDidUninstall:(NSArray<LSApplicationProxy *> *)apps
{
	[self purgeCachedIconsForApps:apps];
	[self reloadTable];
}

@end
