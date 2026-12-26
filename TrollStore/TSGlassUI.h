#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *TSDeviceModelIdentifier(void);
FOUNDATION_EXPORT NSString *TSDeviceModelDisplayName(void);
FOUNDATION_EXPORT NSString *TSBundleVersionString(void);
FOUNDATION_EXPORT void TSGetDeviceStorageBytes(int64_t * _Nullable outUsedBytes, int64_t * _Nullable outTotalBytes);
FOUNDATION_EXPORT UIImage * _Nullable TSGlassSymbolImage(NSString *name, CGFloat pointSize, UIImageSymbolWeight weight);
FOUNDATION_EXPORT UIColor *TSGlassAccentColor(void);
FOUNDATION_EXPORT UIColor *TSGlassSurfaceColor(BOOL dark);
FOUNDATION_EXPORT UIColor *TSGlassElevatedSurfaceColor(BOOL dark);
FOUNDATION_EXPORT UIColor *TSGlassHairlineColor(BOOL dark);
FOUNDATION_EXPORT UIColor *TSGlassDividerColor(BOOL dark);
FOUNDATION_EXPORT UIColor *TSGlassFocusRingColor(void);
FOUNDATION_EXPORT UIView *TSGlassSeparatorView(BOOL dark);

@interface TSGlassBackgroundView : UIView
@end

typedef NS_ENUM(NSInteger, TSGlassPillStyle) {
	TSGlassPillStyleSecondary = 0,
	TSGlassPillStyleTabActive,
	TSGlassPillStyleAccent,
	TSGlassPillStyleDestructive
};

@interface TSGlassPillButton : UIControl
@property (nonatomic, assign) TSGlassPillStyle pillStyle;
@property (nonatomic, assign) BOOL selectedTab;
@property (nonatomic, assign) BOOL borderlessWhenUnfocused;
@property (nonatomic, copy, nullable) NSString *titleText;
@property (nonatomic, copy, nullable) NSString *symbolName;
@property (nonatomic, assign) CGFloat cornerRadius;
@property (nonatomic, assign) CGFloat fontSize;
@property (nonatomic, assign) UIEdgeInsets contentInsets;

- (instancetype)initWithTitle:(nullable NSString *)title
                   symbolName:(nullable NSString *)symbolName
                        style:(TSGlassPillStyle)style;
- (void)setTitle:(nullable NSString *)title symbolName:(nullable NSString *)symbolName;
- (void)refreshAppearance;
@end

NS_ASSUME_NONNULL_END
