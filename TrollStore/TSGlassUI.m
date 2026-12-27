#import "TSGlassUI.h"
#import <sys/utsname.h>
#import <sys/sysctl.h>

NSString *TSDeviceModelIdentifier(void)
{
	size_t size = 0;
	sysctlbyname("hw.machine", NULL, &size, NULL, 0);
	if(size > 1)
	{
		char *machine = malloc(size);
		if(machine)
		{
			if(sysctlbyname("hw.machine", machine, &size, NULL, 0) == 0)
			{
				NSString *result = [NSString stringWithUTF8String:machine];
				free(machine);
				if(result.length > 0) return result;
			}
			else
			{
				free(machine);
			}
		}
	}
	struct utsname systemInfo;
	uname(&systemInfo);
	return [NSString stringWithCString:systemInfo.machine encoding:NSUTF8StringEncoding] ?: @"AppleTV";
}

NSString *TSDeviceModelDisplayName(void)
{
#if TARGET_OS_SIMULATOR
	return @"Apple TV Simulator";
#else
	NSString *model = TSDeviceModelIdentifier();
	static NSDictionary<NSString *, NSString *> *map = nil;
	static dispatch_once_t onceToken;
	dispatch_once(&onceToken, ^{
		map = @{
			@"AppleTV5,3"  : @"Apple TV HD",
			@"AppleTV6,2"  : @"Apple TV 4K (1st gen)",
			@"AppleTV11,1" : @"Apple TV 4K (2nd gen)",
			@"AppleTV14,1" : @"Apple TV 4K (3rd gen)"
		};
	});
	return map[model] ?: model;
#endif
}

NSString *TSBundleVersionString(void)
{
	NSString *ver = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"];
	if(ver.length == 0) ver = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
	return ver.length > 0 ? ver : @"2.1.1";
}

void TSGetDeviceStorageBytes(int64_t *outUsedBytes, int64_t *outTotalBytes)
{
	NSDictionary *attrs = [NSFileManager.defaultManager attributesOfFileSystemForPath:NSHomeDirectory() error:nil];
	int64_t total = [attrs[NSFileSystemSize] longLongValue];
	int64_t free = [attrs[NSFileSystemFreeSize] longLongValue];
	int64_t used = (total > free) ? (total - free) : 0;
	if(outUsedBytes) *outUsedBytes = used;
	if(outTotalBytes) *outTotalBytes = total;
}

UIImage *TSGlassSymbolImage(NSString *name, CGFloat pointSize, UIImageSymbolWeight weight)
{
	if(name.length == 0) return nil;
	Class cfgClass = NSClassFromString(@"UIImageSymbolConfiguration");
	if(cfgClass)
	{
		id cfg = [cfgClass configurationWithPointSize:pointSize weight:weight];
		UIImage *img = [UIImage systemImageNamed:name withConfiguration:cfg];
		if(img) return img;
	}
	return [UIImage systemImageNamed:name];
}

UIColor *TSGlassAccentColor(void)
{
	return [UIColor colorWithRed:0.22 green:0.68 blue:0.98 alpha:1.0];
}

UIColor *TSGlassSurfaceColor(BOOL dark)
{
	return dark ? [UIColor colorWithWhite:1.0 alpha:0.048] : [UIColor colorWithWhite:0.0 alpha:0.045];
}

UIColor *TSGlassElevatedSurfaceColor(BOOL dark)
{
	return dark ? [UIColor colorWithWhite:1.0 alpha:0.085] : [UIColor colorWithWhite:0.0 alpha:0.075];
}

UIColor *TSGlassHairlineColor(BOOL dark)
{
	return dark ? [UIColor colorWithWhite:1.0 alpha:0.10] : [UIColor colorWithWhite:0.0 alpha:0.10];
}

UIColor *TSGlassDividerColor(BOOL dark)
{
	return dark ? [UIColor colorWithWhite:1.0 alpha:0.075] : [UIColor colorWithWhite:0.0 alpha:0.08];
}

UIColor *TSGlassFocusRingColor(void)
{
	return [UIColor colorWithRed:0.78 green:0.93 blue:1.0 alpha:0.96];
}

UIView *TSGlassSeparatorView(BOOL dark)
{
	UIView *sep = [UIView new];
	sep.translatesAutoresizingMaskIntoConstraints = NO;
	sep.backgroundColor = TSGlassDividerColor(dark);
	[sep.heightAnchor constraintEqualToConstant:1.0].active = YES;
	return sep;
}

@implementation TSGlassBackgroundView
{
	CAGradientLayer *_gradientLayer;
	CAGradientLayer *_glowLayer;
}

- (instancetype)initWithFrame:(CGRect)frame
{
	self = [super initWithFrame:frame];
	if(self)
	{
		_gradientLayer = [CAGradientLayer layer];
		_gradientLayer.startPoint = CGPointMake(0.0, 0.0);
		_gradientLayer.endPoint = CGPointMake(1.0, 1.0);
		[self.layer addSublayer:_gradientLayer];

		_glowLayer = [CAGradientLayer layer];
		_glowLayer.type = kCAGradientLayerRadial;
		_glowLayer.startPoint = CGPointMake(0.5, 0.12);
		_glowLayer.endPoint = CGPointMake(1.25, 0.95);
		[self.layer addSublayer:_glowLayer];

		[self applyAppearance];
	}
	return self;
}

- (void)layoutSubviews
{
	[super layoutSubviews];
	_gradientLayer.frame = self.bounds;
	_glowLayer.frame = self.bounds;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection
{
	[super traitCollectionDidChange:previousTraitCollection];
	[self applyAppearance];
}

- (void)applyAppearance
{
	BOOL dark = self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
	if(dark)
	{
		_gradientLayer.colors = @[
			(id)[UIColor colorWithRed:0.035 green:0.050 blue:0.078 alpha:1.0].CGColor,
			(id)[UIColor colorWithRed:0.052 green:0.075 blue:0.118 alpha:1.0].CGColor,
			(id)[UIColor colorWithRed:0.026 green:0.036 blue:0.056 alpha:1.0].CGColor
		];
		_glowLayer.colors = @[
			(id)[UIColor colorWithRed:0.10 green:0.20 blue:0.34 alpha:0.18].CGColor,
			(id)[UIColor colorWithRed:0.03 green:0.06 blue:0.10 alpha:0.0].CGColor
		];
	}
	else
	{
		_gradientLayer.colors = @[
			(id)[UIColor colorWithRed:0.92 green:0.94 blue:0.97 alpha:1.0].CGColor,
			(id)[UIColor colorWithRed:0.88 green:0.91 blue:0.96 alpha:1.0].CGColor,
			(id)[UIColor colorWithRed:0.93 green:0.95 blue:0.97 alpha:1.0].CGColor
		];
		_glowLayer.colors = @[
			(id)[UIColor colorWithRed:0.25 green:0.55 blue:0.88 alpha:0.10].CGColor,
			(id)[UIColor colorWithRed:0.90 green:0.94 blue:0.98 alpha:0.0].CGColor
		];
	}
}

@end

@implementation TSGlassPillButton
{
	UIView *_bgView;
	UIStackView *_stack;
	UIImageView *_iconView;
	UILabel *_titleLabel;
}

- (instancetype)initWithTitle:(NSString *)title symbolName:(NSString *)symbolName style:(TSGlassPillStyle)style
{
	self = [super initWithFrame:CGRectZero];
	if(self)
	{
		_pillStyle = style;
		_titleText = [title copy];
		_symbolName = [symbolName copy];
		_cornerRadius = 22.0;
		_fontSize = 20.0;
		_contentInsets = UIEdgeInsetsMake(10, 22, 10, 22);
		self.translatesAutoresizingMaskIntoConstraints = NO;

		_bgView = [UIView new];
		_bgView.translatesAutoresizingMaskIntoConstraints = NO;
		_bgView.userInteractionEnabled = NO;
		_bgView.layer.cornerRadius = _cornerRadius;
		_bgView.layer.borderWidth = 1.0;
		[self addSubview:_bgView];

		_iconView = [UIImageView new];
		_iconView.translatesAutoresizingMaskIntoConstraints = NO;
		_iconView.contentMode = UIViewContentModeScaleAspectFit;

		_titleLabel = [UILabel new];
		_titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
		_titleLabel.font = [UIFont systemFontOfSize:_fontSize weight:UIFontWeightSemibold];
		_titleLabel.text = title;
		_titleLabel.hidden = (title.length == 0);

		_stack = [[UIStackView alloc] initWithArrangedSubviews:@[_iconView, _titleLabel]];
		_stack.translatesAutoresizingMaskIntoConstraints = NO;
		_stack.axis = UILayoutConstraintAxisHorizontal;
		_stack.alignment = UIStackViewAlignmentCenter;
		_stack.spacing = 10;
		_stack.userInteractionEnabled = NO;
		[self addSubview:_stack];

		[NSLayoutConstraint activateConstraints:@[
			[_bgView.topAnchor constraintEqualToAnchor:self.topAnchor],
			[_bgView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
			[_bgView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
			[_bgView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],

			[_stack.topAnchor constraintEqualToAnchor:self.topAnchor constant:_contentInsets.top],
			[_stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-_contentInsets.bottom],
			[_stack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:_contentInsets.left],
			[_stack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-_contentInsets.right]
		]];

		[self setTitle:title symbolName:symbolName];

		UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTrigger)];
		tap.allowedPressTypes = @[@(UIPressTypeSelect)];
		[self addGestureRecognizer:tap];
	}
	return self;
}

- (void)setCornerRadius:(CGFloat)cornerRadius
{
	_cornerRadius = cornerRadius;
	_bgView.layer.cornerRadius = cornerRadius;
}

- (void)setFontSize:(CGFloat)fontSize
{
	_fontSize = fontSize;
	_titleLabel.font = [UIFont systemFontOfSize:fontSize weight:UIFontWeightSemibold];
	[self setTitle:_titleText symbolName:_symbolName];
}

- (void)setSelectedTab:(BOOL)selectedTab
{
	_selectedTab = selectedTab;
	[self refreshAppearance];
}

- (void)setPillStyle:(TSGlassPillStyle)pillStyle
{
	_pillStyle = pillStyle;
	[self refreshAppearance];
}

- (void)setTitle:(NSString *)title symbolName:(NSString *)symbolName
{
	_titleText = [title copy];
	_symbolName = [symbolName copy];
	_titleLabel.text = title;
	_titleLabel.hidden = (title.length == 0);
	UIImage *img = TSGlassSymbolImage(symbolName, _fontSize, UIImageSymbolWeightMedium);
	_iconView.image = img;
	_iconView.hidden = (img == nil);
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

	UIColor *bg = nil;
	UIColor *border = nil;
	UIColor *fg = nil;

	if(focused)
	{
		if(_pillStyle == TSGlassPillStyleDestructive)
		{
			bg = [UIColor systemRedColor];
			border = [UIColor colorWithWhite:1.0 alpha:0.6];
			fg = UIColor.whiteColor;
		}
		else
		{
			bg = [UIColor colorWithWhite:1.0 alpha:0.95];
			border = [UIColor colorWithWhite:1.0 alpha:1.0];
			fg = [UIColor colorWithRed:0.06 green:0.10 blue:0.18 alpha:1.0];
		}
		self.layer.shadowColor = UIColor.blackColor.CGColor;
		self.layer.shadowOpacity = dark ? 0.45f : 0.22f;
		self.layer.shadowRadius = 14.0f;
		self.layer.shadowOffset = CGSizeMake(0, 8);
	}
	else
	{
		self.layer.shadowOpacity = 0.0f;
		if(_selectedTab || _pillStyle == TSGlassPillStyleTabActive)
		{
			bg = dark ? [UIColor colorWithWhite:1.0 alpha:0.90] : [UIColor colorWithRed:0.06 green:0.50 blue:0.96 alpha:0.95];
			border = dark ? [UIColor colorWithWhite:1.0 alpha:0.25] : [UIColor colorWithRed:0.06 green:0.50 blue:0.96 alpha:1.0];
			fg = dark ? [UIColor colorWithRed:0.07 green:0.10 blue:0.16 alpha:1.0] : UIColor.whiteColor;
		}
		else if(_pillStyle == TSGlassPillStyleAccent)
		{
			bg = dark ? [UIColor colorWithRed:0.16 green:0.56 blue:0.92 alpha:0.22] : [UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:0.12];
			border = _borderlessWhenUnfocused ? UIColor.clearColor : [UIColor colorWithRed:0.24 green:0.66 blue:0.98 alpha:0.42];
			fg = dark ? UIColor.whiteColor : [UIColor colorWithRed:0.02 green:0.42 blue:0.90 alpha:1.0];
		}
		else if(_pillStyle == TSGlassPillStyleDestructive)
		{
			bg = [UIColor colorWithRed:0.92 green:0.24 blue:0.22 alpha:0.18];
			border = _borderlessWhenUnfocused ? UIColor.clearColor : [UIColor colorWithRed:1.0 green:0.35 blue:0.32 alpha:0.38];
			fg = [UIColor colorWithRed:1.0 green:0.48 blue:0.45 alpha:1.0];
		}
		else
		{
			bg = _borderlessWhenUnfocused ? UIColor.clearColor : TSGlassSurfaceColor(dark);
			border = _borderlessWhenUnfocused ? UIColor.clearColor : TSGlassHairlineColor(dark);
			fg = dark ? [UIColor colorWithWhite:0.86 alpha:1.0] : UIColor.labelColor;
		}
	}

	_bgView.layer.borderWidth = (focused || !_borderlessWhenUnfocused || _selectedTab) ? 1.0 : 0.0;
	_bgView.backgroundColor = bg;
	_bgView.layer.borderColor = border.CGColor;
	_titleLabel.textColor = fg;
	_iconView.tintColor = fg;
}

- (void)setBorderlessWhenUnfocused:(BOOL)borderlessWhenUnfocused
{
	_borderlessWhenUnfocused = borderlessWhenUnfocused;
	[self refreshAppearance];
}

- (void)didUpdateFocusInContext:(UIFocusUpdateContext *)context withAnimationCoordinator:(UIFocusAnimationCoordinator *)coordinator
{
	[super didUpdateFocusInContext:context withAnimationCoordinator:coordinator];
	BOOL focused = (context.nextFocusedView == self);
	[coordinator addCoordinatedAnimations:^{
		self.transform = focused ? CGAffineTransformMakeScale(1.045, 1.045) : CGAffineTransformIdentity;
		[self refreshAppearance];
	} completion:nil];
}

@end
