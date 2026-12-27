#import "TSAirDropReceiveViewController.h"
#import "TSGlassUI.h"

@implementation TSAirDropReceiveSnapshot
@end

static UIImage *TSAirDropSymbol(NSString *name, CGFloat pointSize, UIImageSymbolWeight weight)
{
	return TSGlassSymbolImage(name, pointSize, weight) ?: [UIImage systemImageNamed:name];
}

static UIImage *TSAirDropBadgeIcon(TSAirDropReceiveUIState state)
{
	switch(state)
	{
		case TSAirDropReceiveUIStateValidating:
			return TSAirDropSymbol(@"checkmark.shield", 30, UIImageSymbolWeightSemibold)
				?: TSAirDropSymbol(@"shield", 30, UIImageSymbolWeightSemibold);
		case TSAirDropReceiveUIStateCompleted:
			return TSAirDropSymbol(@"checkmark.circle.fill", 30, UIImageSymbolWeightSemibold);
		case TSAirDropReceiveUIStateFailed:
		case TSAirDropReceiveUIStateCancelled:
			return TSAirDropSymbol(@"exclamationmark.triangle.fill", 30, UIImageSymbolWeightSemibold);
		default:
			return TSAirDropSymbol(@"airdrop", 30, UIImageSymbolWeightSemibold)
				?: TSAirDropSymbol(@"dot.radiowaves.left.and.right", 30, UIImageSymbolWeightSemibold)
				?: TSAirDropSymbol(@"antenna.radiowaves.left.and.right", 30, UIImageSymbolWeightSemibold);
	}
}

@interface TSAirDropStatCard : UIView
@property (nonatomic, strong, readonly) UIImageView *iconView;
@property (nonatomic, strong, readonly) UILabel *valueLabel;
@property (nonatomic, strong, readonly) UILabel *captionLabel;
@end

@implementation TSAirDropStatCard

- (instancetype)initWithSymbolName:(NSString *)symbolName caption:(NSString *)caption
{
	self = [super initWithFrame:CGRectZero];
	if(self)
	{
		self.translatesAutoresizingMaskIntoConstraints = NO;
		self.layer.cornerRadius = 16;
		self.layer.borderWidth = 1.0;

		_iconView = [[UIImageView alloc] initWithImage:TSAirDropSymbol(symbolName, 20, UIImageSymbolWeightMedium)];
		_iconView.translatesAutoresizingMaskIntoConstraints = NO;
		_iconView.contentMode = UIViewContentModeScaleAspectFit;

		_valueLabel = [UILabel new];
		_valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:26 weight:UIFontWeightBold];
		_valueLabel.text = @"—";
		_valueLabel.adjustsFontSizeToFitWidth = YES;
		_valueLabel.minimumScaleFactor = 0.72;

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

@interface TSAirDropProgressBarView : UIView
@property (nonatomic, strong) UIColor *fillColor;
@property (nonatomic, assign) CGFloat progressFraction;
@property (nonatomic, assign) BOOL indeterminate;
@end

@implementation TSAirDropProgressBarView
{
	UIView *_fillView;
	BOOL _indeterminateAnimating;
}

- (instancetype)initWithFrame:(CGRect)frame
{
	self = [super initWithFrame:frame];
	if(self)
	{
		self.clipsToBounds = YES;
		self.layer.cornerRadius = 7;

		_fillView = [UIView new];
		_fillView.layer.cornerRadius = 7;
		[self addSubview:_fillView];
	}
	return self;
}

- (void)setFillColor:(UIColor *)fillColor
{
	_fillColor = fillColor;
	_fillView.backgroundColor = fillColor;
}

- (void)setProgressFraction:(CGFloat)progressFraction
{
	CGFloat clamped = MIN(MAX(progressFraction, 0.0), 1.0);
	if(fabs(_progressFraction - clamped) < 0.0005) return;
	_progressFraction = clamped;
	if(_indeterminate) return;

	CGFloat w = CGRectGetWidth(self.bounds);
	CGFloat h = CGRectGetHeight(self.bounds);
	if(w <= 0 || h <= 0)
	{
		[self setNeedsLayout];
		return;
	}

	CGFloat fillW = w * clamped;
	if(fillW > 0 && fillW < h) fillW = MIN(h, w);
	[UIView animateWithDuration:0.20 delay:0 options:(UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut) animations:^{
		self->_fillView.frame = CGRectMake(0, 0, fillW, h);
	} completion:nil];
}

- (void)setIndeterminate:(BOOL)indeterminate
{
	if(_indeterminate == indeterminate) return;
	_indeterminate = indeterminate;
	_indeterminateAnimating = NO;
	[_fillView.layer removeAllAnimations];
	[self setNeedsLayout];
	[self layoutIfNeeded];
}

- (void)layoutSubviews
{
	[super layoutSubviews];
	CGFloat w = CGRectGetWidth(self.bounds);
	CGFloat h = CGRectGetHeight(self.bounds);
	if(w <= 0 || h <= 0) return;

	if(_indeterminate)
	{
		if(!_indeterminateAnimating && w > 20)
		{
			_indeterminateAnimating = YES;
			CGFloat fillW = w * 0.28;
			_fillView.frame = CGRectMake(0, 0, fillW, h);
			[UIView animateWithDuration:1.1 delay:0 options:(UIViewAnimationOptionRepeat | UIViewAnimationOptionAutoreverse | UIViewAnimationOptionCurveEaseInOut) animations:^{
				self->_fillView.frame = CGRectMake(w - fillW, 0, fillW, h);
			} completion:nil];
		}
	}
	else
	{
		CGFloat fillW = w * _progressFraction;
		if(fillW > 0 && fillW < h) fillW = MIN(h, w);
		_fillView.frame = CGRectMake(0, 0, fillW, h);
	}
}

@end

@interface TSAirDropDiagnosticsViewController : UIViewController
- (instancetype)initWithTitle:(NSString *)title subtitle:(nullable NSString *)subtitle report:(NSString *)report;
@end

@implementation TSAirDropDiagnosticsViewController
{
	NSString *_headerTitle;
	NSString *_headerSubtitle;
	NSString *_reportText;

	UIView *_backdropView;
	UIVisualEffectView *_cardBlurView;
	UIView *_cardTintView;
	UILabel *_titleLabel;
	UILabel *_subtitleLabel;
	UITextView *_textView;
	UILabel *_exportStatusLabel;
	TSGlassPillButton *_exportButton;
	TSGlassPillButton *_doneButton;
}

- (instancetype)initWithTitle:(NSString *)title subtitle:(nullable NSString *)subtitle report:(NSString *)report
{
	self = [super initWithNibName:nil bundle:nil];
	if(self)
	{
		_headerTitle = [title copy] ?: @"AirDrop Diagnostics";
		_headerSubtitle = [subtitle copy];
		_reportText = [report copy] ?: @"No diagnostics captured.";
		self.modalPresentationStyle = UIModalPresentationOverFullScreen;
		self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
	}
	return self;
}

- (NSArray<id<UIFocusEnvironment>> *)preferredFocusEnvironments
{
	if(_doneButton) return @[_doneButton];
	return [super preferredFocusEnvironments];
}

- (void)viewDidLoad
{
	[super viewDidLoad];
	self.view.backgroundColor = UIColor.clearColor;

	BOOL dark = (self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight);

	_backdropView = [UIView new];
	_backdropView.translatesAutoresizingMaskIntoConstraints = NO;
	_backdropView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:dark ? 0.68 : 0.44];
	[self.view addSubview:_backdropView];

	_cardBlurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleRegular]];
	_cardBlurView.translatesAutoresizingMaskIntoConstraints = NO;
	_cardBlurView.layer.cornerRadius = 26;
	_cardBlurView.layer.borderWidth = 1.2;
	_cardBlurView.layer.borderColor = TSGlassHairlineColor(dark).CGColor;
	_cardBlurView.clipsToBounds = YES;
	[self.view addSubview:_cardBlurView];

	_cardTintView = [UIView new];
	_cardTintView.translatesAutoresizingMaskIntoConstraints = NO;
	_cardTintView.backgroundColor = dark
		? [UIColor colorWithRed:0.055 green:0.075 blue:0.125 alpha:0.68]
		: [UIColor colorWithWhite:0.97 alpha:0.78];
	[_cardBlurView.contentView addSubview:_cardTintView];

	_titleLabel = [UILabel new];
	_titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_titleLabel.text = _headerTitle;
	_titleLabel.font = [UIFont systemFontOfSize:34 weight:UIFontWeightBold];
	_titleLabel.textColor = UIColor.labelColor;

	_subtitleLabel = [UILabel new];
	_subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_subtitleLabel.text = _headerSubtitle.length ? _headerSubtitle : @"Swipe up/down to scroll diagnostics · Select Export Log to save";
	_subtitleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightMedium];
	_subtitleLabel.textColor = UIColor.secondaryLabelColor;
	_subtitleLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;

	_textView = [[UITextView alloc] initWithFrame:CGRectZero];
	_textView.translatesAutoresizingMaskIntoConstraints = NO;
	_textView.text = _reportText;
	_textView.font = [UIFont monospacedSystemFontOfSize:19 weight:UIFontWeightRegular];
	_textView.textColor = UIColor.labelColor;
	_textView.backgroundColor = dark ? [UIColor colorWithWhite:0.06 alpha:0.68] : [UIColor colorWithWhite:1.0 alpha:0.68];
	_textView.layer.cornerRadius = 14;
	_textView.layer.borderWidth = 1.0;
	_textView.layer.borderColor = TSGlassDividerColor(dark).CGColor;
	_textView.textContainerInset = UIEdgeInsetsMake(18, 20, 18, 20);
	_textView.selectable = YES;
	_textView.userInteractionEnabled = YES;

	_exportStatusLabel = [UILabel new];
	_exportStatusLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_exportStatusLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightMedium];
	_exportStatusLabel.textColor = TSGlassAccentColor();
	_exportStatusLabel.numberOfLines = 2;
	_exportStatusLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
	_exportStatusLabel.hidden = YES;

	_exportButton = [[TSGlassPillButton alloc] initWithTitle:@"Export Log File" symbolName:nil style:TSGlassPillStyleSecondary];
	_exportButton.cornerRadius = 16;
	_exportButton.fontSize = 22;
	[_exportButton.heightAnchor constraintEqualToConstant:62].active = YES;
	[_exportButton addTarget:self action:@selector(exportPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_doneButton = [[TSGlassPillButton alloc] initWithTitle:@"Done" symbolName:nil style:TSGlassPillStyleAccent];
	_doneButton.cornerRadius = 16;
	_doneButton.fontSize = 22;
	[_doneButton.heightAnchor constraintEqualToConstant:62].active = YES;
	[_doneButton addTarget:self action:@selector(donePressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	UIStackView *buttons = [[UIStackView alloc] initWithArrangedSubviews:@[_exportButton, _doneButton]];
	buttons.translatesAutoresizingMaskIntoConstraints = NO;
	buttons.axis = UILayoutConstraintAxisHorizontal;
	buttons.distribution = UIStackViewDistributionFillEqually;
	buttons.spacing = 18;

	UIView *content = _cardBlurView.contentView;
	for(UIView *v in @[_titleLabel, _subtitleLabel, _textView, _exportStatusLabel, buttons])
	{
		[content addSubview:v];
	}

	[NSLayoutConstraint activateConstraints:@[
		[_backdropView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
		[_backdropView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
		[_backdropView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
		[_backdropView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

		[_cardBlurView.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
		[_cardBlurView.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
		[_cardBlurView.widthAnchor constraintEqualToConstant:1240],
		[_cardBlurView.heightAnchor constraintEqualToConstant:860],

		[_cardTintView.topAnchor constraintEqualToAnchor:content.topAnchor],
		[_cardTintView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
		[_cardTintView.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
		[_cardTintView.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],

		[_titleLabel.topAnchor constraintEqualToAnchor:content.topAnchor constant:32],
		[_titleLabel.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:36],
		[_titleLabel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-36],

		[_subtitleLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:6],
		[_subtitleLabel.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:36],
		[_subtitleLabel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-36],

		[_textView.topAnchor constraintEqualToAnchor:_subtitleLabel.bottomAnchor constant:20],
		[_textView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:36],
		[_textView.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-36],

		[_exportStatusLabel.topAnchor constraintEqualToAnchor:_textView.bottomAnchor constant:12],
		[_exportStatusLabel.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:36],
		[_exportStatusLabel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-36],

		[buttons.topAnchor constraintEqualToAnchor:_exportStatusLabel.bottomAnchor constant:14],
		[buttons.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:36],
		[buttons.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-36],
		[buttons.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-30]
	]];

	UITapGestureRecognizer *menuTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(donePressed)];
	menuTap.allowedPressTypes = @[@(UIPressTypeMenu)];
	[self.view addGestureRecognizer:menuTap];
}

- (void)exportPressed
{
	NSMutableArray<NSString *> *candidatePaths = [NSMutableArray array];
	NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"TrollStore_AirDrop_Diagnostics.txt"];
	if(tmpPath.length) [candidatePaths addObject:tmpPath];
	[candidatePaths addObject:@"/var/mobile/Media/Downloads/TrollStore_AirDrop_Diagnostics.txt"];

	NSString *savedPath = nil;
	NSError *lastError = nil;
	NSFileManager *fm = [NSFileManager defaultManager];
	for(NSString *path in candidatePaths)
	{
		NSString *dir = [path stringByDeletingLastPathComponent];
		[fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
		NSError *writeErr = nil;
		if([_reportText writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&writeErr])
		{
			if(!savedPath) savedPath = path;
		}
		else
		{
			lastError = writeErr;
		}
	}

	_exportStatusLabel.hidden = NO;
	if(savedPath)
	{
		_exportStatusLabel.textColor = TSGlassAccentColor();
		_exportStatusLabel.text = [NSString stringWithFormat:@"Saved log to: %@", savedPath];
	}
	else
	{
		_exportStatusLabel.textColor = [UIColor colorWithRed:0.95 green:0.30 blue:0.28 alpha:1.0];
		_exportStatusLabel.text = [NSString stringWithFormat:@"Failed to save log: %@", lastError.localizedDescription ?: @"unknown error"];
	}
}

- (void)donePressed
{
	[self dismissViewControllerAnimated:YES completion:nil];
}

@end

@implementation TSAirDropReceiveViewController
{
	TSAirDropReceiveSnapshot *_initialSnapshot;
	TSAirDropReceiveSnapshot *_lastSnapshot;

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

	TSAirDropProgressBarView *_progressBarView;

	UILabel *_bytesLabel;
	UILabel *_statusLabel;

	TSAirDropStatCard *_speedCard;
	TSAirDropStatCard *_etaCard;
	TSAirDropStatCard *_packageCard;

	UIStackView *_buttonStack;
	TSGlassPillButton *_acceptButton;
	TSGlassPillButton *_cancelButton;
	TSGlassPillButton *_diagnosticsButton;
	TSGlassPillButton *_closeButton;

	TSAirDropReceiveUIState _currentState;
	double _displayedFraction;
	double _smoothedDisplayBps;
	NSTimeInterval _lastUIUpdateTime;
}

- (instancetype)initWithSnapshot:(TSAirDropReceiveSnapshot *)snapshot
{
	self = [super initWithNibName:nil bundle:nil];
	if(self)
	{
		_initialSnapshot = snapshot;
		_lastSnapshot = snapshot;
		_diagnosticReport = [snapshot.diagnosticReport copy];
		_currentState = snapshot ? snapshot.state : TSAirDropReceiveUIStateWaitingForTransfer;
		self.modalPresentationStyle = UIModalPresentationOverFullScreen;
		self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
	}
	return self;
}

- (NSArray<id<UIFocusEnvironment>> *)preferredFocusEnvironments
{
	if(_acceptButton && !_acceptButton.hidden) return @[_acceptButton];
	if(_cancelButton && !_cancelButton.hidden) return @[_cancelButton];
	if(_closeButton && !_closeButton.hidden) return @[_closeButton];
	if(_diagnosticsButton && !_diagnosticsButton.hidden) return @[_diagnosticsButton];
	return [super preferredFocusEnvironments];
}

- (void)viewDidLoad
{
	[super viewDidLoad];
	[self buildUI];
	[self applyAppearance];
	[self updateWithSnapshot:_initialSnapshot forceUpdate:YES];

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

	_badgeView = [UIView new];
	_badgeView.translatesAutoresizingMaskIntoConstraints = NO;
	_badgeView.layer.cornerRadius = 16;

	_badgeIconView = [[UIImageView alloc] initWithImage:TSAirDropBadgeIcon(_currentState)];
	_badgeIconView.translatesAutoresizingMaskIntoConstraints = NO;
	_badgeIconView.tintColor = UIColor.whiteColor;
	_badgeIconView.contentMode = UIViewContentModeScaleAspectFit;
	[_badgeView addSubview:_badgeIconView];

	_titleLabel = [UILabel new];
	_titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_titleLabel.font = [UIFont systemFontOfSize:32 weight:UIFontWeightBold];
	_titleLabel.text = @"Receiving via AirDrop";

	_subtitleLabel = [UILabel new];
	_subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_subtitleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightRegular];
	_subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;

	_dividerView = [UIView new];
	_dividerView.translatesAutoresizingMaskIntoConstraints = NO;

	UIImage *fileImg = TSAirDropSymbol(@"doc.zipper", 24, UIImageSymbolWeightMedium)
		?: TSAirDropSymbol(@"archivebox", 24, UIImageSymbolWeightMedium);
	_fileIconView = [[UIImageView alloc] initWithImage:fileImg];
	_fileIconView.translatesAutoresizingMaskIntoConstraints = NO;
	_fileIconView.contentMode = UIViewContentModeScaleAspectFit;

	_fileNameLabel = [UILabel new];
	_fileNameLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_fileNameLabel.font = [UIFont systemFontOfSize:26 weight:UIFontWeightSemibold];
	_fileNameLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;

	_percentLabel = [UILabel new];
	_percentLabel.translatesAutoresizingMaskIntoConstraints = NO;
	_percentLabel.font = [UIFont monospacedDigitSystemFontOfSize:34 weight:UIFontWeightBold];
	_percentLabel.textAlignment = NSTextAlignmentRight;
	_percentLabel.text = @"—";
	[_percentLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
	[_percentLabel setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

	_progressBarView = [TSAirDropProgressBarView new];
	_progressBarView.translatesAutoresizingMaskIntoConstraints = NO;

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

	_speedCard = [[TSAirDropStatCard alloc] initWithSymbolName:@"speedometer" caption:@"Transfer speed"];
	_etaCard = [[TSAirDropStatCard alloc] initWithSymbolName:@"clock" caption:@"Remaining"];
	_packageCard = [[TSAirDropStatCard alloc] initWithSymbolName:@"shippingbox" caption:@"Package"];

	UIStackView *statsStack = [[UIStackView alloc] initWithArrangedSubviews:@[_speedCard, _etaCard, _packageCard]];
	statsStack.translatesAutoresizingMaskIntoConstraints = NO;
	statsStack.axis = UILayoutConstraintAxisHorizontal;
	statsStack.distribution = UIStackViewDistributionFillEqually;
	statsStack.spacing = 18;

	_acceptButton = [[TSGlassPillButton alloc] initWithTitle:@"Accept AirDrop" symbolName:nil style:TSGlassPillStyleAccent];
	_acceptButton.cornerRadius = 16;
	_acceptButton.fontSize = 23;
	_acceptButton.hidden = YES;
	[_acceptButton.heightAnchor constraintEqualToConstant:66].active = YES;
	[_acceptButton addTarget:self action:@selector(acceptPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_cancelButton = [[TSGlassPillButton alloc] initWithTitle:@"Cancel Transfer" symbolName:nil style:TSGlassPillStyleSecondary];
	_cancelButton.cornerRadius = 16;
	_cancelButton.fontSize = 23;
	[_cancelButton.heightAnchor constraintEqualToConstant:66].active = YES;
	[_cancelButton addTarget:self action:@selector(cancelPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_diagnosticsButton = [[TSGlassPillButton alloc] initWithTitle:@"View Diagnostics" symbolName:nil style:TSGlassPillStyleSecondary];
	_diagnosticsButton.cornerRadius = 16;
	_diagnosticsButton.fontSize = 23;
	_diagnosticsButton.hidden = YES;
	[_diagnosticsButton.heightAnchor constraintEqualToConstant:66].active = YES;
	[_diagnosticsButton addTarget:self action:@selector(diagnosticsPressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_closeButton = [[TSGlassPillButton alloc] initWithTitle:@"Close" symbolName:nil style:TSGlassPillStyleSecondary];
	_closeButton.cornerRadius = 16;
	_closeButton.fontSize = 23;
	_closeButton.hidden = YES;
	[_closeButton.heightAnchor constraintEqualToConstant:66].active = YES;
	[_closeButton addTarget:self action:@selector(closePressed) forControlEvents:UIControlEventPrimaryActionTriggered];

	_buttonStack = [[UIStackView alloc] initWithArrangedSubviews:@[_acceptButton, _cancelButton, _diagnosticsButton, _closeButton]];
	_buttonStack.translatesAutoresizingMaskIntoConstraints = NO;
	_buttonStack.axis = UILayoutConstraintAxisHorizontal;
	_buttonStack.distribution = UIStackViewDistributionFillEqually;
	_buttonStack.spacing = 18;

	UIView *content = _cardBlurView.contentView;
	for(UIView *sub in @[_badgeView, _titleLabel, _subtitleLabel, _dividerView,
	                      _fileIconView, _fileNameLabel, _percentLabel,
	                      _progressBarView, _bytesLabel, _statusLabel,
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

		[_progressBarView.topAnchor constraintEqualToAnchor:_fileIconView.bottomAnchor constant:18],
		[_progressBarView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:40],
		[_progressBarView.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-40],
		[_progressBarView.heightAnchor constraintEqualToConstant:14],

		[_bytesLabel.topAnchor constraintEqualToAnchor:_progressBarView.bottomAnchor constant:14],
		[_bytesLabel.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:40],

		[_statusLabel.firstBaselineAnchor constraintEqualToAnchor:_bytesLabel.firstBaselineAnchor],
		[_statusLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:_bytesLabel.trailingAnchor constant:20],
		[_statusLabel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-40],

		[statsStack.topAnchor constraintEqualToAnchor:_statusLabel.bottomAnchor constant:26],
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

	_backdropView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:dark ? 0.62 : 0.44];
	_cardBlurView.layer.borderColor = TSGlassHairlineColor(dark).CGColor;
	_cardTintView.backgroundColor = dark
		? [UIColor colorWithRed:0.055 green:0.075 blue:0.125 alpha:0.68]
		: [UIColor colorWithWhite:0.97 alpha:0.78];

	_shadowContainer.layer.shadowColor = UIColor.blackColor.CGColor;
	_shadowContainer.layer.shadowOpacity = dark ? 0.56f : 0.24f;
	_shadowContainer.layer.shadowRadius = 40.0f;
	_shadowContainer.layer.shadowOffset = CGSizeMake(0, 20);

	_titleLabel.textColor = UIColor.labelColor;
	_subtitleLabel.textColor = UIColor.secondaryLabelColor;
	_dividerView.backgroundColor = TSGlassDividerColor(dark);
	_fileIconView.tintColor = TSGlassAccentColor();
	_fileNameLabel.textColor = UIColor.labelColor;
	_bytesLabel.textColor = UIColor.secondaryLabelColor;
	_statusLabel.textColor = UIColor.secondaryLabelColor;
	_progressBarView.backgroundColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.12] : [UIColor colorWithWhite:0.0 alpha:0.10];

	[self applyAccentForState:_currentState];
}

- (void)applyAccentForState:(TSAirDropReceiveUIState)state
{
	UIColor *accent = TSGlassAccentColor();
	switch(state)
	{
		case TSAirDropReceiveUIStateValidating:
		case TSAirDropReceiveUIStateCompleted:
			accent = [UIColor colorWithRed:0.18 green:0.78 blue:0.44 alpha:1.0];
			break;
		case TSAirDropReceiveUIStateFailed:
		case TSAirDropReceiveUIStateCancelled:
			accent = [UIColor colorWithRed:0.95 green:0.30 blue:0.28 alpha:1.0];
			break;
		default:
			break;
	}

	_badgeView.backgroundColor = [accent colorWithAlphaComponent:0.16];
	_badgeView.layer.borderWidth = 1.0;
	_badgeView.layer.borderColor = [accent colorWithAlphaComponent:0.38].CGColor;
	_badgeIconView.tintColor = accent;
	_badgeIconView.image = TSAirDropBadgeIcon(state);
	_progressBarView.fillColor = accent;
	_percentLabel.textColor = accent;
}

- (void)updateWithSnapshot:(TSAirDropReceiveSnapshot *)snapshot
{
	[self updateWithSnapshot:snapshot forceUpdate:NO];
}

- (void)updateWithSnapshot:(TSAirDropReceiveSnapshot *)snapshot forceUpdate:(BOOL)force
{
	if(!snapshot) return;

	BOOL stateChanged = (snapshot.state != _currentState);
	BOOL terminalOrTransition = force || stateChanged ||
		snapshot.state == TSAirDropReceiveUIStateAwaitingAuthorization ||
		snapshot.state == TSAirDropReceiveUIStateValidating ||
		snapshot.state == TSAirDropReceiveUIStateCompleted ||
		snapshot.state == TSAirDropReceiveUIStateFailed ||
		snapshot.state == TSAirDropReceiveUIStateCancelled;

	NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
	if(!terminalOrTransition && (now - _lastUIUpdateTime) < 0.20) return;
	_lastUIUpdateTime = now;

	TSAirDropReceiveUIState previousState = _currentState;
	_currentState = snapshot.state;
	_lastSnapshot = snapshot;
	if(snapshot.diagnosticReport.length)
	{
		_diagnosticReport = [snapshot.diagnosticReport copy];
	}

	if(stateChanged || force)
	{
		[self applyAccentForState:_currentState];
		[self updateButtonsForState:_currentState previousState:previousState];
	}

	_fileNameLabel.text = snapshot.fileName.length ? snapshot.fileName : @"Package.ipa";
	_subtitleLabel.text = snapshot.senderName.length
		? [NSString stringWithFormat:@"From %@ · AirDrop", snapshot.senderName]
		: @"Incoming AirDrop Transfer";

	NSString *ext = snapshot.fileName.pathExtension.uppercaseString;
	_packageCard.valueLabel.text = ([ext isEqualToString:@"IPA"] || [ext isEqualToString:@"TIPA"])
		? [NSString stringWithFormat:@"%@ Archive", ext]
		: @"Package";

	switch(_currentState)
	{
		case TSAirDropReceiveUIStateAwaitingAuthorization:
			_titleLabel.text = @"Incoming AirDrop";
			break;
		case TSAirDropReceiveUIStateWaitingForTransfer:
			_titleLabel.text = @"Receiving via AirDrop";
			break;
		case TSAirDropReceiveUIStateReceiving:
			_titleLabel.text = @"Receiving via AirDrop";
			break;
		case TSAirDropReceiveUIStateValidating:
			_titleLabel.text = @"Validating Package";
			break;
		case TSAirDropReceiveUIStateCompleted:
			_titleLabel.text = @"Ready to Install";
			break;
		case TSAirDropReceiveUIStateCancelled:
			_titleLabel.text = @"Transfer Cancelled";
			break;
		case TSAirDropReceiveUIStateFailed:
			_titleLabel.text = @"Transfer Failed";
			break;
	}

	int64_t total = snapshot.totalBytes;
	int64_t received = MAX(0, snapshot.bytesReceived);

	if(total > 0)
	{
		[self setIndeterminate:NO];
		double fraction = (double)received / (double)total;
		if(fraction < 0.0) fraction = 0.0;
		if(_currentState != TSAirDropReceiveUIStateCompleted && _currentState != TSAirDropReceiveUIStateValidating && fraction >= 1.0)
		{
			fraction = 0.99;
		}
		if(_currentState == TSAirDropReceiveUIStateCompleted || _currentState == TSAirDropReceiveUIStateValidating)
		{
			fraction = 1.0;
		}

		NSInteger pct = (NSInteger)floor(fraction * 100.0);
		if(_currentState != TSAirDropReceiveUIStateCompleted && _currentState != TSAirDropReceiveUIStateValidating && pct >= 100 && received < total)
		{
			pct = 99;
		}
		_percentLabel.text = [NSString stringWithFormat:@"%ld%%", (long)pct];
		if(_currentState == TSAirDropReceiveUIStateAwaitingAuthorization && received == 0)
		{
			_bytesLabel.text = [NSString stringWithFormat:@"Package size: %@", [self formatBytes:total]];
		}
		else
		{
			_bytesLabel.text = [NSString stringWithFormat:@"%@ of %@", [self formatBytes:received], [self formatBytes:total]];
		}
		[self animateProgressToFraction:fraction];
	}
	else
	{
		BOOL shouldPulse = (_currentState == TSAirDropReceiveUIStateWaitingForTransfer || _currentState == TSAirDropReceiveUIStateReceiving);
		[self setIndeterminate:shouldPulse];
		_percentLabel.text = (_currentState == TSAirDropReceiveUIStateCompleted || _currentState == TSAirDropReceiveUIStateValidating) ? @"100%" : @"—";
		if(received > 0)
		{
			_bytesLabel.text = [NSString stringWithFormat:@"%@ received", [self formatBytes:received]];
		}
		else
		{
			_bytesLabel.text = (_currentState == TSAirDropReceiveUIStateAwaitingAuthorization) ? @"Size pending authorization" : @"Waiting for data";
		}
		if(_currentState == TSAirDropReceiveUIStateCompleted || _currentState == TSAirDropReceiveUIStateValidating)
		{
			[self animateProgressToFraction:1.0];
		}
	}

	_statusLabel.text = snapshot.statusDetail.length ? snapshot.statusDetail : [self defaultStatusDetailForState:_currentState];

	if(_currentState == TSAirDropReceiveUIStateReceiving && snapshot.bytesPerSecond > 1.0)
	{
		if(_smoothedDisplayBps <= 1.0)
		{
			_smoothedDisplayBps = snapshot.bytesPerSecond;
		}
		else
		{
			_smoothedDisplayBps = (_smoothedDisplayBps * 0.65) + (snapshot.bytesPerSecond * 0.35);
		}
		_speedCard.valueLabel.text = [NSString stringWithFormat:@"%@/s", [self formatBytes:(int64_t)_smoothedDisplayBps]];
		if(total > received)
		{
			_etaCard.valueLabel.text = [self formatRemaining:(double)(total - received) / _smoothedDisplayBps];
		}
		else
		{
			_etaCard.valueLabel.text = @"—";
		}
	}
	else if(_currentState == TSAirDropReceiveUIStateValidating || _currentState == TSAirDropReceiveUIStateCompleted)
	{
		_speedCard.valueLabel.text = _smoothedDisplayBps > 1.0
			? [NSString stringWithFormat:@"%@/s", [self formatBytes:(int64_t)_smoothedDisplayBps]]
			: @"—";
		_etaCard.valueLabel.text = @"0 sec";
	}
	else
	{
		_smoothedDisplayBps = 0;
		_speedCard.valueLabel.text = @"—";
		_etaCard.valueLabel.text = @"—";
	}
}

- (void)showFailureWithMessage:(NSString *)message title:(nullable NSString *)title
{
	[self showFailureWithMessage:message title:title diagnosticReport:nil];
}

- (void)showFailureWithMessage:(NSString *)message title:(nullable NSString *)title diagnosticReport:(nullable NSString *)diagnosticReport
{
	if(diagnosticReport.length)
	{
		_diagnosticReport = [diagnosticReport copy];
	}
	TSAirDropReceiveSnapshot *prev = _lastSnapshot ?: _initialSnapshot;
	TSAirDropReceiveSnapshot *snap = [TSAirDropReceiveSnapshot new];
	snap.state = TSAirDropReceiveUIStateFailed;
	snap.fileName = prev.fileName.length ? prev.fileName : (_fileNameLabel.text ?: @"Package.ipa");
	snap.senderName = prev.senderName;
	snap.bytesReceived = prev.bytesReceived;
	snap.totalBytes = prev.totalBytes;
	snap.statusDetail = message.length ? message : @"The AirDrop transfer could not be completed.";
	snap.diagnosticReport = _diagnosticReport;
	[self updateWithSnapshot:snap forceUpdate:YES];
	if(title.length)
	{
		_titleLabel.text = title;
	}
}

- (void)updateButtonsForState:(TSAirDropReceiveUIState)state previousState:(TSAirDropReceiveUIState)previousState
{
	BOOL awaiting = (state == TSAirDropReceiveUIStateAwaitingAuthorization);
	BOOL terminal = (state == TSAirDropReceiveUIStateFailed || state == TSAirDropReceiveUIStateCancelled);
	BOOL locking = (state == TSAirDropReceiveUIStateValidating || state == TSAirDropReceiveUIStateCompleted);

	_acceptButton.hidden = !awaiting;
	_cancelButton.hidden = terminal || locking;
	_diagnosticsButton.hidden = !(terminal && _diagnosticReport.length > 0);
	_closeButton.hidden = !terminal;

	if(awaiting)
	{
		[_cancelButton setTitle:@"Decline" symbolName:nil];
	}
	else
	{
		[_cancelButton setTitle:@"Cancel Transfer" symbolName:nil];
	}

	// Only shift focus when button visibility actually changes between action modes.
	BOOL prevAwaiting = (previousState == TSAirDropReceiveUIStateAwaitingAuthorization);
	BOOL prevTerminal = (previousState == TSAirDropReceiveUIStateFailed || previousState == TSAirDropReceiveUIStateCancelled);
	if(awaiting != prevAwaiting || terminal != prevTerminal)
	{
		[self setNeedsFocusUpdate];
		[self updateFocusIfNeeded];
	}
}

- (NSString *)defaultStatusDetailForState:(TSAirDropReceiveUIState)state
{
	switch(state)
	{
		case TSAirDropReceiveUIStateAwaitingAuthorization:
			return @"Accept to begin receiving";
		case TSAirDropReceiveUIStateWaitingForTransfer:
			return @"Connecting…";
		case TSAirDropReceiveUIStateReceiving:
			return @"Receiving…";
		case TSAirDropReceiveUIStateValidating:
			return @"Verifying archive…";
		case TSAirDropReceiveUIStateCompleted:
			return @"Opening installer…";
		case TSAirDropReceiveUIStateCancelled:
			return @"Transfer cancelled";
		case TSAirDropReceiveUIStateFailed:
			return @"Transfer failed";
	}
}

- (void)setIndeterminate:(BOOL)indeterminate
{
	_progressBarView.indeterminate = indeterminate;
}

- (void)animateProgressToFraction:(double)fraction
{
	_displayedFraction = fraction;
	_progressBarView.progressFraction = (CGFloat)fraction;
}

- (void)viewDidLayoutSubviews
{
	[super viewDidLayoutSubviews];
	[_progressBarView setNeedsLayout];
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
	if(_currentState == TSAirDropReceiveUIStateFailed || _currentState == TSAirDropReceiveUIStateCancelled)
	{
		[self closePressed];
	}
	else if(_currentState != TSAirDropReceiveUIStateValidating && _currentState != TSAirDropReceiveUIStateCompleted)
	{
		[self cancelPressed];
	}
}

- (void)acceptPressed
{
	if(self.onAccept) self.onAccept();
}

- (void)cancelPressed
{
	if(self.onDeclineOrCancel) self.onDeclineOrCancel();
}

- (void)diagnosticsPressed
{
	NSString *report = _diagnosticReport.length ? _diagnosticReport : @"No diagnostic events were captured for this transfer.";
	TSAirDropDiagnosticsViewController *diagVC = [[TSAirDropDiagnosticsViewController alloc] initWithTitle:@"AirDrop Transfer Diagnostics"
	                                                                                               subtitle:_statusLabel.text
	                                                                                                 report:report];
	[self presentViewController:diagVC animated:YES completion:nil];
}

- (void)closePressed
{
	if(self.onClose) self.onClose();
}

@end
