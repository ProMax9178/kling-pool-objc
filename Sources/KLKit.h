#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

UIColor *KLOragne(void);
UIColor *KLGreen(void);
UIColor *KLAccent(void);
UIColor *KLGroupedBG(void);
UIColor *KLCardBG(void);

/// 悬浮提示
void KLShowToast(NSString *msg);

/// 给页面铺一层柔和渐变底，玻璃才有东西可以折射
void KLInstallBackdrop(UIView *host);

/// 圆角卡片容器（垂直排列内容）
@interface KLCard : UIView
@property (nonatomic, strong, readonly) UIStackView *stack;
@end

/// 统计小卡
@interface KLStatChip : UIView
- (instancetype)initWithIcon:(NSString *)icon label:(NSString *)label value:(NSString *)value tint:(UIColor *)tint;
- (void)setValueText:(NSString *)text;
@end

/// 空状态
@interface KLEmptyState : UIView
- (instancetype)initWithIcon:(NSString *)icon text:(NSString *)text;
@end

/// 主按钮
@interface KLPrimaryButton : UIButton
@end

NS_ASSUME_NONNULL_END
