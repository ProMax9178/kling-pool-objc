#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 弹出可灵网页，用户在里面登录，登录成功后自动把 cookie 取回来
@interface KLWebLoginViewController : UIViewController
@property (nonatomic, copy) void (^onFinish)(NSDictionary<NSString *, NSString *> * _Nullable cookies,
                                             NSString * _Nullable err);
@end

NS_ASSUME_NONNULL_END
