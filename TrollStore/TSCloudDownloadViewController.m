#import "TSCloudDownloadViewController.h"
#import "TSGlassUI.h"

static UIImage *TSCloudSymbolImage(NSString *name, CGFloat pointSize, UIImageSymbolWeight weight)
{
	Class cfgClass = NSClassFromString(@"UIImageSymbolConfiguration");
	if(cfgClass)
	{
		id cfg = [cfgClass configurationWithPointSize:pointSize weight:weight];
		UIImage *img = [UIImage systemImageNamed:name withConfiguration:cfg];
		if(img) return img;
	}
	return [UIImage systemImageNamed:name];
}

@interface TSCloudFocusButton : UIControl
@property (nonatomic, strong, readonly) UILabel *titleLabel;
@property (nonatomic, assign) BOOL primaryStyle;
- (void)setTitle:(NSString *)title;
@end

@implementation TSCloudFocusButton
{
	UIView *_backgroundView;
}

- (instancetype)initWithTitle:(NSString *)title primary:(BOOL)primary
{
	self = [super initWithFrame:CGRectZero];
	if(self)
	{
		_primaryStyle = primary;
		self.translatesAutoresizingMaskIntoConstraints = NO;

		_backgroundView = [UIView new];
		_backgroundView.translatesAutoresizingMaskIntoConstraints = NO;
		_backgroundView.userInteractionEnabled = NO;
		_backgroundView.layer.cornerRadius = 16;
		_backgroundView.layer.borderWidth = 1.0;
		[self addSubview:_backgroundView];

		_titleLabel = [UILabel new];
		_titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_titleLabel.text = title;
		_titleLabel.textAlignment = NSTextAlignmentCenter;
		_titleLabel.font = [UIFont systemFontOfSize:24 weight:UIFontWeightSemibold];
		[self addSubview:_titleLabel];

		[NSLayoutConstraint activateConstraints:@[
			[_backgroundView.topAnchor constraintEqualToAnchor:self.topAnchor],
			[_backgroundView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
			[_backgroundView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
			[_backgroundView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
			[_titleLabel.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
			[_titleLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
			[_titleLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:24],
			[_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-24],
			[self.heightAnchor constraintEqualToConstant:66]
		]];

		UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handlePrimaryTrigger)];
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

- (void)handlePrimaryTrigger
{
	[self sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];
}

- (void)setTitle:(NSString *)title
{
	_titleLabel.text = title;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self applyAppearanceFocused:self.isFocused];
}

- (void)applyAppearanceFocused:(BOOL)focused
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	if(focused)
	{
		if(_primaryStyle)
		{
			_backgroundView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.94];
			_backgroundView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:1.0].CGColor;
			_titleLabel.textColor = [UIColor colorWithRed:0.08 green:0.11 blue:0.18 alpha:1.0];
		}
		else
		{
			_backgroundView.backgroundColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.24] : [UIColor colorWithWhite:0.0 alpha:0.14];
			_backgroundView.layer.borderColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.4].CGColor : [UIColor colorWithWhite:0.0 alpha:0.25].CGColor;
			_titleLabel.textColor = UIColor.labelColor;
		}
		self.layer.shadowColor = UIColor.blackColor.CGColor;
		self.layer.shadowOpacity = dark ? 0.42f : 0.20f;
		self.layer.shadowRadius = 18.0f;
		self.layer.shadowOffset = CGSizeMake(0, 10);
	}
	else
	{
		if(_primaryStyle)
		{
			_backgroundView.backgroundColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.14] : [UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:0.95];
			_backgroundView.layer.borderColor = dark ? TSGlassHairlineColor(YES).CGColor : [UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:1.0].CGColor;
			_titleLabel.textColor = UIColor.whiteColor;
		}
		else
		{
			_backgroundView.backgroundColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.10] : [UIColor colorWithWhite:0.0 alpha:0.07];
			_backgroundView.layer.borderColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.16].CGColor : [UIColor colorWithWhite:0.0 alpha:0.12].CGColor;
			_titleLabel.textColor = UIColor.labelColor;
		}
		self.layer.shadowOpacity = 0.0f;
	}
}

- (void)didUpdateFocusInContext:(UIFocusUpdateContext *)context withAnimationCoordinator:(UIFocusAnimationCoordinator *)coordinator
{
	[super didUpdateFocusInContext:context withAnimationCoordinator:coordinator];
	BOOL focused = (context.nextFocusedView == self);
	[coordinator addCoordinatedAnimations:^{
		self.transform = focused ? CGAffineTransformMakeScale(1.022, 1.022) : CGAffineTransformIdentity;
		[self applyAppearanceFocused:focused];
	} completion:nil];
}

@end

@interface TSCloudStatCard : UIView
@property (nonatomic, strong, readonly) UIImageView *iconView;
@property (nonatomic, strong, readonly) UILabel *valueLabel;
@property (nonatomic, strong, readonly) UILabel *captionLabel;
@end

@implementation TSCloudStatCard

- (instancetype)initWithSymbolName:(NSString *)symbolName caption:(NSString *)caption
{
	self = [super initWithFrame:CGRectZero];
	if(self)
	{
		self.translatesAutoresizingMaskIntoConstraints = NO;
		self.layer.cornerRadius = 16;
		self.layer.borderWidth = 1.0;

		_iconView = [[UIImageView alloc] initWithImage:TSCloudSymbolImage(symbolName, 20, UIImageSymbolWeightMedium)];
		_iconView.translatesAutoresizingMaskIntoConstraints = NO;
		_iconView.contentMode = UIViewContentModeScaleAspectFit;

		_valueLabel = [UILabel new];
		_valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:26 weight:UIFontWeightBold];
		_valueLabel.text = @"—";
		_valueLabel.adjustsFontSizeToFitWidth = YES;
		_valueLabel.minimumScaleFactor = 0.75;

		_captionLabel = [UILabel new];
		_captionLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_captionLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightRegular];
		_captionLabel.text = caption;

		[self addSubview:_iconView];
		[self addSubview:_valueLabel];
		[self addSubview:_captionLabel];

		[NSLayoutConstraint activateConstraints:@[
			[_iconView.topAnchor constraintEqualToAnchor:self.topAnchor constant:16],
			[_iconView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:20],
			[_iconView.widthAnchor constraintEqualToConstant:24],
			[_iconView.heightAnchor constraintEqualToConstant:24],

			[_valueLabel.topAnchor constraintEqualToAnchor:_iconView.bottomAnchor constant:10],
			[_valueLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:20],
			[_valueLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-20],

			[_captionLabel.topAnchor constraintEqualToAnchor:_valueLabel.bottomAnchor constant:4],
			[_captionLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:20],
			[_captionLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-20],
			[_captionLabel.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-16]
		]];

		[self applyAppearance];
	}
	return self;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self applyAppearance];
}

- (void)applyAppearance
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	self.backgroundColor = TSGlassSurfaceColor(dark);
	self.layer.borderColor = TSGlassHairlineColor(dark).CGColor;
	_iconView.tintColor = TSGlassAccentColor();
	_valueLabel.textColor = UIColor.labelColor;
	_captionLabel.textColor = UIColor.secondaryLabelColor;
}

@end

@implementation TSCloudDownloadViewController
{
	NSString *_fileName;
	NSString *_subtitle;
	int64_t _expectedSize;

	UIView *_backdropView;
	UIView *_shadowContainer;
	UIVisualEffectView *_cardBlurView;
	UIView *_cardTintView;

	UIView *_badgeView;
	UIImageView *_badgeIconView;
	UILabel *_titleLabel;
	UILabel *_subtitleLabel;
	UIView *_dividerView;

	UIImageView *_fileIconView;
	UILabel *_fileNameLabel;
	UILabel *_percentLabel;

	UIView *_progressTrackView;
	UIView *_progressFillView;
	NSLayoutConstraint *_progressWidthConstraint;
	NSLayoutConstraint *_indeterminateLeadingConstraint;
	NSLayoutConstraint *_indeterminateWidthConstraint;
	BOOL _indeterminateActive;
	BOOL _indeterminateAnimating;

	UILabel *_bytesLabel;
	UILabel *_statusLabel;

	TSCloudStatCard *_speedCard;
	TSCloudStatCard *_etaCard;
	TSCloudStatCard *_streamsCard;

	UIStackView *_buttonStack;
	TSCloudFocusButton *_cancelButton;
	TSCloudFocusButton *_retryButton;
	TSCloudFocusButton *_closeButton;

	TSSegmentedDownloadState _currentState;
	double _displayedFraction;
	double _smoothedDisplayBps;
	NSTimeInterval _lastUIUpdateTime;
}

- (instancetype)initWithFileName:(NSString *)fileName subtitle:(NSString *)subtitle expectedSize:(int64_t)expectedSize
{
	self = [super initWithNibName:nil bundle:nil];
	if(self)
	{
		_fileName = [fileName copy] ?: @"Archive.ipa";
		_subtitle = [subtitle copy] ?: @"WebDAV";
		_expectedSize = expectedSize;
		_currentState = TSSegmentedDownloadStateProbing;
		self.modalPresentationStyle = UIModalPresentationOverFullScreen;
		self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
	}
	return self;
}

- (NSArray<id<UIFocusEnvironment>> *)preferredFocusEnvironments
{
	if(_retryButton && !_retryButton.hidden) return @[_retryButton];
	if(_cancelButton && !_cancelButton.hidden) return @[_cancelButton];
	return [super preferredFocusEnvironments];
}

- (void)viewDidLoad
{
	[super viewDidLoad];
	[self buildUI];
	[self applyAppearance];
	[self applyInitialState];

	UITapGestureRecognizer *menuTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleMenuPressed)];
	menuTap.allowedPressTypes = @[@(UIPressTypeMenu)];
	[self.view addGestureRecognizer:menuTap];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self applyAppearance];
}

- (void)buildUI
{
	self.view.backgroundColor = UIColor.clearColor;

	_backdropView = [UIView new];
	_backdropView.translatesAutoresizingMaskIntoConstraints = NO;
	[self.view addSubview:_backdropView];

	_shadowContainer = [UIView new];
	_shadowContainer.translatesAutoresizingMaskIntoConstraints = NO;
	_shadowContainer.layer.cornerRadius = 28;
	[self.view addSubview:_shadowContainer];

	_cardBlurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleRegular]];
	_cardBlurView.translatesAutoresizingMaskIntoConstraints = NO;
	_cardBlurView.layer.cornerRadius = 28;
	_cardBlurView.layer.borderWidth = 1.2;
	_cardBlurView.clipsToBounds = YES;
	[_shadowContainer addSubview:_cardBlurView];

	_cardTintView = [UIView new];
	_cardTintView.translatesAutoresizingMaskIntoConstraints = NO;
	[_cardBlurView.contentView addSubview:_cardTintView];

	// Header: Badge + Title + Subtitle
	_badgeView = [UIView new];
	_badgeView.translatesAutoresizingMaskIntoConstraints = NO;
	_badgeView.layer.cornerRadius = 16;

	_badgeIconView = [[UIImageView alloc] initWithImage:TSCloudSymbolImage(@"icloud.and.arrow.down", 30, UIImageSymbolWeightSemibold)];
	_badgeIconView.translatesAutoresizingMaskIntoConstraints = NO;
	_badgeIconView.tintColor = UIColor.whiteColor;
	_badgeIconView.contentMode = UIViewContentModeScaleAspectFit;
	[_badgeView addSubview:_badgeIconView];

	_titleLabel = [UILabel new];
	_titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_titleLabel.font = [UIFont systemFontOfSize:32 weight:UIFontWeightBold];
	_titleLabel.text = @"Downloading";

	_subtitleLabel = [UILabel new];
	_subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_subtitleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightRegular];
	_subtitleLabel.text = _subtitle;

	_dividerView = [UIView new];
	_dividerView.translatesAutoresizingMaskIntoConstraints = NO;

	// File + Percentage Row
	UIImage *fileImg = TSCloudSymbolImage(@"doc.zipper", 24, UIImageSymbolWeightMedium) ?: TSCloudSymbolImage(@"archivebox", 24, UIImageSymbolWeightMedium);
	_fileIconView = [[UIImageView alloc] initWithImage:fileImg];
	_fileIconView.translatesAutoresizingMaskIntoConstraints = NO;
	_fileIconView.contentMode = UIViewContentModeScaleAspectFit;

	_fileNameLabel = [UILabel new];
	_fileNameLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_fileNameLabel.font = [UIFont systemFontOfSize:26 weight:UIFontWeightSemibold];
	_fileNameLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
	_fileNameLabel.text = _fileName;

	_percentLabel = [UILabel new];
	_percentLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_percentLabel.font = [UIFont monospacedDigitSystemFontOfSize:34 weight:UIFontWeightBold];
	_percentLabel.textAlignment = NSTextAlignmentRight;
	_percentLabel.text = @"0%";
	[_percentLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
	[_percentLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

	// Progress Bar
	_progressTrackView = [UIView new];
	_progressTrackView.translatesAutoresizingMaskIntoConstraints = NO;
	_progressTrackView.layer.cornerRadius = 7;
	_progressTrackView.clipsToBounds = YES;

	_progressFillView = [UIView new];
	_progressFillView.translatesAutoresizingMaskIntoConstraints = NO;
	_progressFillView.layer.cornerRadius = 7;
	[_progressTrackView addSubview:_progressFillView];

	_progressWidthConstraint = [_progressFillView.widthAnchor constraintEqualToConstant:0];
	_indeterminateLeadingConstraint = [_progressFillView.leadingAnchor constraintEqualToAnchor:_progressTrackView.leadingAnchor];
	_indeterminateWidthConstraint = [_progressFillView.widthAnchor constraintEqualToAnchor:_progressTrackView.widthAnchor multiplier:0.28];

	// Bytes + Status Row
	_bytesLabel = [UILabel new];
	_bytesLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_bytesLabel.font = [UIFont monospacedDigitSystemFontOfSize:20 weight:UIFontWeightMedium];
	[_bytesLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

	_statusLabel = [UILabel new];
	_statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_statusLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightRegular];
	_statusLabel.textAlignment = NSTextAlignmentRight;
	_statusLabel.numberOfLines = 2;
	[_statusLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

	// Stat Cards
	_speedCard = [[TSCloudStatCard alloc] initWithSymbolName:@"speedometer" caption:@"Download speed"];
	_etaCard = [[TSCloudStatCard alloc] initWithSymbolName:@"clock" caption:@"Remaining"];
	_streamsCard = [[TSCloudStatCard alloc] initWithSymbolName:@"square.stack.3d.up" caption:@"Active streams"];

	UIStackView *statsStack = [[UIStackView alloc] initWithArrangedSubviews:@[_speedCard, _etaCard, _streamsCard]];
	statsStack.translatesAutoresizingMaskIntoConstraints = NO;
	statsStack.axis = UILayoutConstraintAxisHorizontal;
	statsStack.distribution = UIStackViewDistributionFillEqually;
	statsStack.spacing = 18;

	// Action Buttons
	_cancelButton = [[TSCloudFocusButton alloc] initWithTitle:@"Cancel Download" primary:YES];
	[_cancelButton addTarget:self action:@selector(cancelPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_retryButton = [[TSCloudFocusButton alloc] initWithTitle:@"Retry Download" primary:YES];
	_retryButton.hidden = YES;
	[_retryButton addTarget:self action:@selector(retryPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_closeButton = [[TSCloudFocusButton alloc] initWithTitle:@"Close" primary:NO];
	_closeButton.hidden = YES;
	[_closeButton addTarget:self action:@selector(closePressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_buttonStack = [[UIStackView alloc] initWithArrangedSubviews:@[_cancelButton, _retryButton, _closeButton]];
	_buttonStack.translatesAutoresizingMaskIntoConstraints = NO;
	_buttonStack.axis = UILayoutConstraintAxisHorizontal;
	_buttonStack.distribution = UIStackViewDistributionFillEqually;
	_buttonStack.spacing = 18;

	UIView *content = _cardBlurView.contentView;
	for(UIView *sub in @[_badgeView, _titleLabel, _subtitleLabel, _dividerView,
	                      _fileIconView, _fileNameLabel, _percentLabel,
	                      _progressTrackView, _bytesLabel, _statusLabel,
	                      statsStack, _buttonStack])
	{
		[content addSubview:sub];
	}

	[NSLayoutConstraint activateConstraints:@[
		[_backdropView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
		[_backdropView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
		[_backdropView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
		[_backdropView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

		[_shadowContainer.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
		[_shadowContainer.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
		[_shadowContainer.widthAnchor constraintEqualToConstant:960],

		[_cardBlurView.topAnchor constraintEqualToAnchor:_shadowContainer.topAnchor],
		[_cardBlurView.bottomAnchor constraintEqualToAnchor:_shadowContainer.bottomAnchor],
		[_cardBlurView.leadingAnchor constraintEqualToAnchor:_shadowContainer.leadingAnchor],
		[_cardBlurView.trailingAnchor constraintEqualToAnchor:_shadowContainer.trailingAnchor],

		[_cardTintView.topAnchor constraintEqualToAnchor:content.topAnchor],
		[_cardTintView.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],
		[_cardTintView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
		[_cardTintView.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],

		[_badgeView.topAnchor constraintEqualToAnchor:content.topAnchor constant:34],
		[_badgeView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:40],
		[_badgeView.widthAnchor constraintEqualToConstant:68],
		[_badgeView.heightAnchor constraintEqualToConstant:68],

		[_badgeIconView.centerXAnchor constraintEqualToAnchor:_badgeView.centerXAnchor],
		[_badgeIconView.centerYAnchor constraintEqualToAnchor:_badgeView.centerYAnchor],

		[_titleLabel.topAnchor constraintEqualToAnchor:_badgeView.topAnchor constant:2],
		[_titleLabel.leadingAnchor constraintEqualToAnchor:_badgeView.trailingAnchor constant:20],
		[_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:content.trailingAnchor constant:-40],

		[_subtitleLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:4],
		[_subtitleLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
		[_subtitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:content.trailingAnchor constant:-40],

		[_dividerView.topAnchor constraintEqualToAnchor:_badgeView.bottomAnchor constant:26],
		[_dividerView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:40],
		[_dividerView.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-40],
		[_dividerView.heightAnchor constraintEqualToConstant:1],

		[_fileIconView.topAnchor constraintEqualToAnchor:_dividerView.bottomAnchor constant:26],
		[_fileIconView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:40],
		[_fileIconView.widthAnchor constraintEqualToConstant:28],
		[_fileIconView.heightAnchor constraintEqualToConstant:28],

		[_fileNameLabel.centerYAnchor constraintEqualToAnchor:_fileIconView.centerYAnchor],
		[_fileNameLabel.leadingAnchor constraintEqualToAnchor:_fileIconView.trailingAnchor constant:12],
		[_fileNameLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_percentLabel.leadingAnchor constant:-20],

		[_percentLabel.centerYAnchor constraintEqualToAnchor:_fileIconView.centerYAnchor],
		[_percentLabel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-40],

		[_progressTrackView.topAnchor constraintEqualToAnchor:_fileIconView.bottomAnchor constant:18],
		[_progressTrackView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:40],
		[_progressTrackView.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-40],
		[_progressTrackView.heightAnchor constraintEqualToConstant:14],

		[_progressFillView.topAnchor constraintEqualToAnchor:_progressTrackView.topAnchor],
		[_progressFillView.bottomAnchor constraintEqualToAnchor:_progressTrackView.bottomAnchor],
		_indeterminateLeadingConstraint,
		_progressWidthConstraint,

		[_bytesLabel.topAnchor constraintEqualToAnchor:_progressTrackView.bottomAnchor constant:16],
		[_bytesLabel.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:40],
		[_bytesLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_statusLabel.leadingAnchor constant:-16],

		[_statusLabel.topAnchor constraintEqualToAnchor:_bytesLabel.topAnchor],
		[_statusLabel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-40],

		[statsStack.topAnchor constraintEqualToAnchor:_statusLabel.bottomAnchor constant:24],
		[statsStack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:40],
		[statsStack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-40],

		[_buttonStack.topAnchor constraintEqualToAnchor:statsStack.bottomAnchor constant:28],
		[_buttonStack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:40],
		[_buttonStack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-40],
		[_buttonStack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-36]
	]];
}

- (void)applyAppearance
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	_backdropView.backgroundColor = dark ? [UIColor colorWithWhite:0.0 alpha:0.60] : [UIColor colorWithWhite:0.0 alpha:0.30];

	_shadowContainer.layer.shadowColor = UIColor.blackColor.CGColor;
	_shadowContainer.layer.shadowOpacity = dark ? 0.55f : 0.25f;
	_shadowContainer.layer.shadowRadius = 40.0f;
	_shadowContainer.layer.shadowOffset = CGSizeMake(0, 22);

	_cardBlurView.layer.borderColor = TSGlassHairlineColor(dark).CGColor;
	_cardTintView.backgroundColor = dark ? [UIColor colorWithRed:0.045 green:0.068 blue:0.105 alpha:0.78] : [UIColor colorWithWhite:0.98 alpha:0.65];

	_titleLabel.textColor = UIColor.labelColor;
	_subtitleLabel.textColor = UIColor.secondaryLabelColor;
	_dividerView.backgroundColor = TSGlassDividerColor(dark);

	_fileIconView.tintColor = UIColor.labelColor;
	_fileNameLabel.textColor = UIColor.labelColor;
	_bytesLabel.textColor = UIColor.labelColor;
	_statusLabel.textColor = UIColor.secondaryLabelColor;

	_progressTrackView.backgroundColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.12] : [UIColor colorWithWhite:0.0 alpha:0.12];
	[self applyAccentForState:_currentState];
}

- (void)applyAccentForState:(TSSegmentedDownloadState)state
{
	UIColor *accent = [UIColor colorWithRed:0.12 green:0.38 blue:0.68 alpha:0.65];
	UIColor *brightAccent = TSGlassAccentColor();
	NSString *symbol = @"icloud.and.arrow.down";

	switch(state)
	{
		case TSSegmentedDownloadStateRetrying:
			accent = [[UIColor systemOrangeColor] colorWithAlphaComponent:0.75];
			brightAccent = [UIColor systemOrangeColor];
			symbol = @"arrow.clockwise.icloud";
			break;
		case TSSegmentedDownloadStateVerifying:
			accent = [UIColor colorWithRed:0.12 green:0.38 blue:0.68 alpha:0.65];
			brightAccent = TSGlassAccentColor();
			symbol = @"checkmark.shield";
			break;
		case TSSegmentedDownloadStateCompleted:
			accent = [[UIColor systemGreenColor] colorWithAlphaComponent:0.75];
			brightAccent = [UIColor systemGreenColor];
			symbol = @"checkmark.circle";
			break;
		case TSSegmentedDownloadStateFailed:
			accent = [[UIColor systemRedColor] colorWithAlphaComponent:0.75];
			brightAccent = [UIColor systemRedColor];
			symbol = @"exclamationmark.triangle";
			break;
		default:
			break;
	}

	_badgeView.backgroundColor = accent;
	_badgeView.layer.borderWidth = 1.0;
	_badgeView.layer.borderColor = [brightAccent colorWithAlphaComponent:0.35].CGColor;
	_progressFillView.backgroundColor = brightAccent;
	_percentLabel.textColor = brightAccent;
	_badgeIconView.image = TSCloudSymbolImage(symbol, 30, UIImageSymbolWeightSemibold);
}

- (void)applyInitialState
{
	_displayedFraction = 0;
	_smoothedDisplayBps = 0;
	_percentLabel.text = _expectedSize > 0 ? @"0%" : @"—";
	_bytesLabel.text = _expectedSize > 0
		? [NSString stringWithFormat:@"0 bytes of %@", [self formatBytes:_expectedSize]]
		: @"Preparing download";
	_statusLabel.text = @"Probing server";
	_speedCard.valueLabel.text = @"—";
	_etaCard.valueLabel.text = @"—";
	_streamsCard.valueLabel.text = @"1";
	[self setIndeterminate:(_expectedSize <= 0)];
}

- (void)resetForRetryWithExpectedSize:(int64_t)expectedSize
{
	_expectedSize = expectedSize;
	_currentState = TSSegmentedDownloadStateProbing;
	_smoothedDisplayBps = 0;
	_lastUIUpdateTime = 0;
	_titleLabel.text = @"Downloading";
	_cancelButton.hidden = NO;
	_retryButton.hidden = YES;
	_closeButton.hidden = YES;
	[self applyAccentForState:_currentState];
	[self applyInitialState];
	[self setNeedsFocusUpdate];
	[self updateFocusIfNeeded];
}

- (void)updateWithProgress:(TSSegmentedDownloadProgress *)progress
{
	if(!progress) return;
	BOOL terminalOrTransition = (progress.state != _currentState) ||
		progress.state == TSSegmentedDownloadStateVerifying ||
		progress.state == TSSegmentedDownloadStateCompleted ||
		progress.state == TSSegmentedDownloadStateFailed ||
		progress.state == TSSegmentedDownloadStateCancelled;

	NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
	if(!terminalOrTransition && (now - _lastUIUpdateTime) < 0.20) return;
	_lastUIUpdateTime = now;

	if(progress.state != _currentState)
	{
		_currentState = progress.state;
		[self applyAccentForState:progress.state];
	}

	switch(progress.state)
	{
		case TSSegmentedDownloadStateProbing:
			_titleLabel.text = @"Preparing";
			break;
		case TSSegmentedDownloadStateRetrying:
			_titleLabel.text = @"Retrying";
			break;
		case TSSegmentedDownloadStateVerifying:
			_titleLabel.text = @"Verifying Archive";
			break;
		case TSSegmentedDownloadStateCompleted:
			_titleLabel.text = @"Ready to Install";
			break;
		case TSSegmentedDownloadStateFailed:
			_titleLabel.text = @"Download Failed";
			break;
		default:
			_titleLabel.text = @"Downloading";
			break;
	}

	int64_t total = progress.totalBytes;
	int64_t received = MAX(0, progress.bytesReceived);
	if(total > 0)
	{
		[self setIndeterminate:NO];
		double rawFraction = (double)received / (double)total;
		if(rawFraction < 0.0) rawFraction = 0.0;
		// Never display 100% until all bytes are validated and complete.
		if(progress.state != TSSegmentedDownloadStateCompleted && progress.state != TSSegmentedDownloadStateVerifying && rawFraction >= 1.0)
		{
			rawFraction = 0.99;
		}
		if(progress.state == TSSegmentedDownloadStateCompleted || progress.state == TSSegmentedDownloadStateVerifying)
		{
			rawFraction = 1.0;
		}

		NSInteger pct = (NSInteger)floor(rawFraction * 100.0);
		if(progress.state != TSSegmentedDownloadStateCompleted && progress.state != TSSegmentedDownloadStateVerifying && pct >= 100 && received < total)
		{
			pct = 99;
		}
		_percentLabel.text = [NSString stringWithFormat:@"%ld%%", (long)pct];
		_bytesLabel.text = [NSString stringWithFormat:@"%@ of %@", [self formatBytes:received], [self formatBytes:total]];
		[self animateProgressToFraction:rawFraction];
	}
	else
	{
		[self setIndeterminate:(progress.state == TSSegmentedDownloadStateProbing || progress.state == TSSegmentedDownloadStateDownloading || progress.state == TSSegmentedDownloadStateRetrying)];
		_percentLabel.text = (progress.state == TSSegmentedDownloadStateCompleted) ? @"100%" : @"—";
		_bytesLabel.text = [NSString stringWithFormat:@"%@ downloaded", [self formatBytes:received]];
	}

	_statusLabel.text = progress.statusDetail.length ? progress.statusDetail : @"Downloading";

	if(progress.bytesPerSecond > 1.0)
	{
		if(_smoothedDisplayBps <= 1.0)
		{
			_smoothedDisplayBps = progress.bytesPerSecond;
		}
		else
		{
			_smoothedDisplayBps = (_smoothedDisplayBps * 0.65) + (progress.bytesPerSecond * 0.35);
		}
		_speedCard.valueLabel.text = [NSString stringWithFormat:@"%@/s", [self formatBytes:(int64_t)_smoothedDisplayBps]];
		if(total > received)
		{
			_etaCard.valueLabel.text = [self formatRemaining:(double)(total - received) / _smoothedDisplayBps];
		}
		else if(progress.state == TSSegmentedDownloadStateVerifying || progress.state == TSSegmentedDownloadStateCompleted)
		{
			_etaCard.valueLabel.text = @"0 sec";
		}
		else
		{
			_etaCard.valueLabel.text = @"—";
		}
	}
	else
	{
		_smoothedDisplayBps = 0;
		_speedCard.valueLabel.text = @"—";
		_etaCard.valueLabel.text = @"—";
	}

	_streamsCard.valueLabel.text = [NSString stringWithFormat:@"%ld", (long)MAX(1, progress.activeStreams)];
}

- (void)showFailureWithMessage:(NSString *)message
{
	_currentState = TSSegmentedDownloadStateFailed;
	[self setIndeterminate:NO];
	[self applyAccentForState:TSSegmentedDownloadStateFailed];
	_titleLabel.text = @"Download Failed";
	_statusLabel.text = message.length ? message : @"The download could not be completed.";
	_speedCard.valueLabel.text = @"—";
	_etaCard.valueLabel.text = @"—";

	_cancelButton.hidden = YES;
	_retryButton.hidden = NO;
	_closeButton.hidden = NO;
	[self setNeedsFocusUpdate];
	[self updateFocusIfNeeded];
}

- (void)setIndeterminate:(BOOL)indeterminate
{
	if(_indeterminateActive == indeterminate) return;
	_indeterminateActive = indeterminate;
	_indeterminateAnimating = NO;

	[_progressFillView.layer removeAllAnimations];
	if(indeterminate)
	{
		_progressWidthConstraint.active = NO;
		_indeterminateWidthConstraint.active = YES;
		_indeterminateLeadingConstraint.constant = 0;
		[self startIndeterminateAnimationIfNeeded];
	}
	else
	{
		_indeterminateWidthConstraint.active = NO;
		_indeterminateLeadingConstraint.constant = 0;
		_progressWidthConstraint.active = YES;
		[self animateProgressToFraction:_displayedFraction];
	}
}

- (void)startIndeterminateAnimationIfNeeded
{
	if(!_indeterminateActive || _indeterminateAnimating) return;
	CGFloat trackWidth = CGRectGetWidth(_progressTrackView.bounds);
	if(trackWidth <= 20) return;

	_indeterminateAnimating = YES;
	_indeterminateLeadingConstraint.constant = 0;
	[_progressTrackView layoutIfNeeded];

	CGFloat fillWidth = trackWidth * 0.28;
	[UIView animateWithDuration:1.1 delay:0 options:(UIViewAnimationOptionRepeat | UIViewAnimationOptionAutoreverse | UIViewAnimationOptionCurveEaseInOut) animations:^{
		self->_indeterminateLeadingConstraint.constant = trackWidth - fillWidth;
		[self->_progressTrackView layoutIfNeeded];
	} completion:nil];
}

- (void)animateProgressToFraction:(double)fraction
{
	_displayedFraction = fraction;
	CGFloat trackWidth = CGRectGetWidth(_progressTrackView.bounds);
	if(trackWidth <= 0) return;

	CGFloat targetWidth = trackWidth * (CGFloat)fraction;
	if(targetWidth > 0 && targetWidth < 14) targetWidth = 14;
	_progressWidthConstraint.constant = targetWidth;

	[UIView animateWithDuration:0.20 delay:0 options:(UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut) animations:^{
		[self->_progressTrackView layoutIfNeeded];
	} completion:nil];
}

- (void)viewDidLayoutSubviews
{
	[super viewDidLayoutSubviews];
	if(_indeterminateActive)
	{
		[self startIndeterminateAnimationIfNeeded];
	}
	else
	{
		CGFloat trackWidth = CGRectGetWidth(_progressTrackView.bounds);
		if(trackWidth > 0)
		{
			CGFloat targetWidth = trackWidth * (CGFloat)_displayedFraction;
			if(targetWidth > 0 && targetWidth < 14) targetWidth = 14;
			_progressWidthConstraint.constant = targetWidth;
		}
	}
}

- (NSString *)formatBytes:(int64_t)bytes
{
	if(bytes < 0) return @"Size unknown";
	return [NSByteCountFormatter stringFromByteCount:bytes countStyle:NSByteCountFormatterCountStyleFile];
}

- (NSString *)formatRemaining:(NSTimeInterval)seconds
{
	if(!isfinite(seconds) || seconds < 0) return @"—";
	if(seconds >= 86400) return @"> 1 day";
	long long total = llround(seconds);
	long long hours = total / 3600;
	long long minutes = (total % 3600) / 60;
	long long secs = total % 60;
	if(hours > 0) return [NSString stringWithFormat:@"%lld hr %lld min", hours, minutes];
	if(minutes > 0) return [NSString stringWithFormat:@"%lld min %lld sec", minutes, secs];
	return [NSString stringWithFormat:@"%lld sec", secs];
}

#pragma mark - Actions

- (void)handleMenuPressed
{
	if(_currentState == TSSegmentedDownloadStateFailed)
	{
		[self closePressed];
	}
	else if(_currentState != TSSegmentedDownloadStateVerifying && _currentState != TSSegmentedDownloadStateCompleted)
	{
		[self cancelPressed];
	}
}

- (void)cancelPressed
{
	if(self.onCancel) self.onCancel();
}

- (void)retryPressed
{
	if(self.onRetry) self.onRetry();
}

- (void)closePressed
{
	if(self.onClose) self.onClose();
}

@end
