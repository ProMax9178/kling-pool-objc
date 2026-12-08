#import "KLKit.h"

UIColor *KLOragne(void) { return [UIColor colorWithRed:0.96 green:0.62 blue:0.20 alpha:1.0]; }
UIColor *KLGreen(void)  { return [UIColor colorWithRed:0.20 green:0.72 blue:0.55 alpha:1.0]; }
UIColor *KLAccent(void) { return [UIColor systemBlueColor]; }
UIColor *KLGroupedBG(void) {
    if (@available(iOS 13.0, *)) return [UIColor systemGroupedBackgroundColor];
    return [UIColor colorWithWhite:0.95 alpha:1.0];
}
UIColor *KLCardBG(void) {
    if (@available(iOS 13.0, *)) return [UIColor secondarySystemGroupedBackgroundColor];
    return [UIColor whiteColor];
}

#pragma mark - 背景

@interface KLBackdropView : UIView @end

@implementation KLBackdropView
+ (Class)layerClass { return [CAGradientLayer class]; }

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        CAGradientLayer *g = (CAGradientLayer *)self.layer;
        g.colors = @[
            (__bridge id)[UIColor colorWithRed:0.93 green:0.94 blue:1.00 alpha:1.0].CGColor,
            (__bridge id)[UIColor colorWithRed:0.98 green:0.93 blue:0.97 alpha:1.0].CGColor,
            (__bridge id)[UIColor colorWithRed:0.92 green:0.97 blue:0.99 alpha:1.0].CGColor
        ];
        g.locations = @[@0.0, @0.55, @1.0];
        g.startPoint = CGPointMake(0.0, 0.0);
        g.endPoint = CGPointMake(1.0, 1.0);
        self.userInteractionEnabled = NO;
    }
    return self;
}
@end

void KLInstallBackdrop(UIView *host) {
    if (!host) return;
    host.backgroundColor = [UIColor clearColor];
    KLBackdropView *bg = [[KLBackdropView alloc] initWithFrame:CGRectZero];
    bg.translatesAutoresizingMaskIntoConstraints = NO;
    [host insertSubview:bg atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [bg.topAnchor constraintEqualToAnchor:host.topAnchor],
        [bg.bottomAnchor constraintEqualToAnchor:host.bottomAnchor],
        [bg.leadingAnchor constraintEqualToAnchor:host.leadingAnchor],
        [bg.trailingAnchor constraintEqualToAnchor:host.trailingAnchor]
    ]];
}

/// 玻璃材质（iOS 26 起）；老系统回落到不透明卡片底色
static UIView *KLMaterialView(void) {
    if (@available(iOS 26.0, *)) {
        UIGlassEffect *effect = [UIGlassEffect effectWithStyle:UIGlassEffectStyleRegular];
        effect.interactive = NO;
        UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:effect];
        v.translatesAutoresizingMaskIntoConstraints = NO;
        return v;
    }
    UIView *v = [[UIView alloc] initWithFrame:CGRectZero];
    v.backgroundColor = KLCardBG();
    v.translatesAutoresizingMaskIntoConstraints = NO;
    return v;
}

static void KLInstallMaterial(UIView *host, CGFloat radius) {
    UIView *bg = KLMaterialView();
    bg.layer.cornerRadius = radius;
    bg.layer.cornerCurve = kCACornerCurveContinuous;
    bg.clipsToBounds = YES;
    bg.userInteractionEnabled = NO;
    [host insertSubview:bg atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [bg.topAnchor constraintEqualToAnchor:host.topAnchor],
        [bg.bottomAnchor constraintEqualToAnchor:host.bottomAnchor],
        [bg.leadingAnchor constraintEqualToAnchor:host.leadingAnchor],
        [bg.trailingAnchor constraintEqualToAnchor:host.trailingAnchor]
    ]];
}

#pragma mark - Toast

void KLShowToast(NSString *msg) {
    if (msg.length == 0) return;
    UIWindow *win = nil;
    if (@available(iOS 13.0, *)) {
        for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
            if (![s isKindOfClass:[UIWindowScene class]]) continue;
            UIWindowScene *ws = (UIWindowScene *)s;
            for (UIWindow *w in ws.windows) {
                if (w.isKeyWindow) { win = w; break; }
            }
            if (win) break;
        }
    }
    if (!win) win = UIApplication.sharedApplication.keyWindow;
    if (!win) return;

    UILabel *label = [[UILabel alloc] init];
    label.text = msg;
    label.textColor = [UIColor whiteColor];
    label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    label.numberOfLines = 0;
    label.textAlignment = NSTextAlignmentCenter;
    label.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.92];
    label.layer.cornerRadius = 12;
    label.layer.masksToBounds = YES;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [win addSubview:label];

    [NSLayoutConstraint activateConstraints:@[
        [label.centerXAnchor constraintEqualToAnchor:win.centerXAnchor],
        [label.bottomAnchor constraintEqualToAnchor:win.safeAreaLayoutGuide.bottomAnchor constant:-90],
        [label.widthAnchor constraintLessThanOrEqualToConstant:320]
    ]];
    label.text = [NSString stringWithFormat:@"  %@  ", msg];

    label.alpha = 0;
    [UIView animateWithDuration:0.2 animations:^{ label.alpha = 1; } completion:^(BOOL finished) {
        [UIView animateWithDuration:0.25 delay:2.0 options:0 animations:^{
            label.alpha = 0;
        } completion:^(BOOL done) {
            [label removeFromSuperview];
        }];
    }];
}

#pragma mark - Card

@implementation KLCard
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        KLInstallMaterial(self, 20);

        _stack = [[UIStackView alloc] init];
        _stack.axis = UILayoutConstraintAxisVertical;
        _stack.spacing = 10;
        _stack.alignment = UIStackViewAlignmentFill;
        _stack.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_stack];
        [NSLayoutConstraint activateConstraints:@[
            [_stack.topAnchor constraintEqualToAnchor:self.topAnchor constant:14],
            [_stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-14],
            [_stack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:14],
            [_stack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14]
        ]];
    }
    return self;
}
@end

#pragma mark - StatChip

@interface KLStatChip ()
@property (nonatomic, strong) UILabel *valueLabel;
@end

@implementation KLStatChip
- (instancetype)initWithIcon:(NSString *)icon label:(NSString *)label value:(NSString *)value tint:(UIColor *)tint {
    if ((self = [super init])) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        KLInstallMaterial(self, 16);

        UIView *circle = [[UIView alloc] init];
        circle.hidden = (icon.length == 0);
        circle.backgroundColor = [tint colorWithAlphaComponent:0.14];
        circle.layer.cornerRadius = 17;
        circle.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [circle.widthAnchor constraintEqualToConstant:34],
            [circle.heightAnchor constraintEqualToConstant:34]
        ]];

        UILabel *iconLabel = [[UILabel alloc] init];
        iconLabel.text = icon;
        iconLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        iconLabel.textColor = tint;
        iconLabel.textAlignment = NSTextAlignmentCenter;
        iconLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [circle addSubview:iconLabel];
        [NSLayoutConstraint activateConstraints:@[
            [iconLabel.centerXAnchor constraintEqualToAnchor:circle.centerXAnchor],
            [iconLabel.centerYAnchor constraintEqualToAnchor:circle.centerYAnchor]
        ]];

        UILabel *nameLabel = [[UILabel alloc] init];
        nameLabel.text = label;
        nameLabel.font = [UIFont systemFontOfSize:11];
        nameLabel.textColor = [UIColor secondaryLabelColor];

        UILabel *v = [[UILabel alloc] init];
        v.text = value;
        v.font = [UIFont monospacedDigitSystemFontOfSize:19 weight:UIFontWeightBold];
        v.textColor = [UIColor labelColor];
        self.valueLabel = v;

        UIStackView *texts = [[UIStackView alloc] initWithArrangedSubviews:@[nameLabel, v]];
        texts.axis = UILayoutConstraintAxisVertical;
        texts.spacing = 1;

        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[circle, texts]];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.spacing = 10;
        row.alignment = UIStackViewAlignmentCenter;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:row];
        [NSLayoutConstraint activateConstraints:@[
            [row.topAnchor constraintEqualToAnchor:self.topAnchor constant:12],
            [row.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-12],
            [row.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12],
            [row.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-12]
        ]];
    }
    return self;
}
- (void)setValueText:(NSString *)text { self.valueLabel.text = text; }
@end

#pragma mark - EmptyState

@implementation KLEmptyState
- (instancetype)initWithIcon:(NSString *)icon text:(NSString *)text {
    if ((self = [super init])) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        UILabel *i = [[UILabel alloc] init];
        i.text = icon;
        i.font = [UIFont systemFontOfSize:34 weight:UIFontWeightLight];
        i.textAlignment = NSTextAlignmentCenter;
        i.textColor = [UIColor tertiaryLabelColor];

        UILabel *t = [[UILabel alloc] init];
        t.text = text;
        t.font = [UIFont systemFontOfSize:14];
        t.textAlignment = NSTextAlignmentCenter;
        t.textColor = [UIColor secondaryLabelColor];
        t.numberOfLines = 0;

        UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[i, t]];
        s.axis = UILayoutConstraintAxisVertical;
        s.spacing = 10;
        s.alignment = UIStackViewAlignmentCenter;
        s.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:s];
        [NSLayoutConstraint activateConstraints:@[
            [s.topAnchor constraintEqualToAnchor:self.topAnchor constant:48],
            [s.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-48],
            [s.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [s.trailingAnchor constraintEqualToAnchor:self.trailingAnchor]
        ]];
    }
    return self;
}
@end

#pragma mark - PrimaryButton

@implementation KLPrimaryButton
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = KLAccent();
        self.layer.cornerRadius = 14;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        [self setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        self.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        self.translatesAutoresizingMaskIntoConstraints = NO;
        [self.heightAnchor constraintEqualToConstant:50].active = YES;
    }
    return self;
}
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.alpha = highlighted ? 0.84 : 1.0;
}
@end
