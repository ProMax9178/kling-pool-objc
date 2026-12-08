#import "KLTasksViewController.h"
#import "KLStore.h"
#import "KLKit.h"
#import "KLAPI.h"

@interface KLTasksViewController ()
@property (nonatomic, strong) UIStackView *rows;
@property (nonatomic, strong) UIScrollView *scroll;
@end

@implementation KLTasksViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"任务";
    self.view.backgroundColor = KLGroupedBG();

    self.scroll = [[UIScrollView alloc] initWithFrame:CGRectZero];
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroll.alwaysBounceVertical = YES;
    [self.view addSubview:self.scroll];
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    self.rows = [[UIStackView alloc] init];
    self.rows.axis = UILayoutConstraintAxisVertical;
    self.rows.spacing = 10;
    self.rows.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scroll addSubview:self.rows];
    [NSLayoutConstraint activateConstraints:@[
        [self.rows.topAnchor constraintEqualToAnchor:self.scroll.topAnchor constant:12],
        [self.rows.bottomAnchor constraintEqualToAnchor:self.scroll.bottomAnchor constant:-24],
        [self.rows.leadingAnchor constraintEqualToAnchor:self.scroll.leadingAnchor constant:16],
        [self.rows.trailingAnchor constraintEqualToAnchor:self.scroll.trailingAnchor constant:-16],
        [self.rows.widthAnchor constraintEqualToAnchor:self.scroll.widthAnchor constant:-32]
    ]];

    __weak typeof(self) weakSelf = self;
    [KLStore shared].onChange = ^{ [weakSelf render]; };
    [self render];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    __weak typeof(self) weakSelf = self;
    [KLStore shared].onChange = ^{ [weakSelf render]; };
    [self render];
}

- (void)render {
    for (UIView *v in self.rows.arrangedSubviews) {
        [self.rows removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    NSArray<KLTask *> *tasks = [KLStore shared].tasks;
    if (tasks.count == 0) {
        [self.rows addArrangedSubview:[[KLEmptyState alloc] initWithIcon:@"🗂" text:@"还没有生成记录"]];
        return;
    }
    for (KLTask *t in tasks) [self.rows addArrangedSubview:[self cardFor:t]];
}

- (UIColor *)colorForState:(KLTaskState)s {
    if (s == KLTaskStateDone) return KLGreen();
    if (s == KLTaskStateFailed) return [UIColor systemRedColor];
    return [UIColor secondaryLabelColor];
}

- (KLCard *)cardFor:(KLTask *)t {
    KLCard *card = [[KLCard alloc] init];

    UILabel *badge = [[UILabel alloc] init];
    badge.text = [NSString stringWithFormat:@"  %@  ", KLTaskKindLabel(t.kind)];
    badge.font = [UIFont systemFontOfSize:10 weight:UIFontWeightBold];
    badge.textColor = [UIColor whiteColor];
    badge.backgroundColor = t.kind == KLTaskKindVideo ? KLAccent() : KLOragne();
    badge.layer.cornerRadius = 8;
    badge.layer.masksToBounds = YES;
    [badge setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UILabel *state = [[UILabel alloc] init];
    state.text = KLTaskStateLabel(t.state);
    state.font = [UIFont systemFontOfSize:11];
    state.textColor = [self colorForState:t.state];

    UIView *spacer = [[UIView alloc] init];
    [spacer setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];

    UILabel *time = [[UILabel alloc] init];
    time.text = [t createdText];
    time.font = [UIFont systemFontOfSize:11];
    time.textColor = [UIColor tertiaryLabelColor];

    UIStackView *head = [[UIStackView alloc] initWithArrangedSubviews:@[badge, state, spacer, time]];
    head.axis = UILayoutConstraintAxisHorizontal;
    head.spacing = 8;
    head.alignment = UIStackViewAlignmentCenter;
    [card.stack addArrangedSubview:head];

    UILabel *prompt = [[UILabel alloc] init];
    prompt.text = t.prompt;
    prompt.font = [UIFont systemFontOfSize:13];
    prompt.numberOfLines = 3;
    [card.stack addArrangedSubview:prompt];

    UILabel *account = [[UILabel alloc] init];
    account.text = [NSString stringWithFormat:@"👤 %@", t.accountEmail];
    account.font = [UIFont systemFontOfSize:11];
    account.textColor = [UIColor secondaryLabelColor];
    account.lineBreakMode = NSLineBreakByTruncatingTail;

    UIStackView *foot = [[UIStackView alloc] init];
    foot.axis = UILayoutConstraintAxisHorizontal;
    foot.spacing = 8;
    foot.alignment = UIStackViewAlignmentCenter;
    [foot addArrangedSubview:account];
    UIView *sp2 = [[UIView alloc] init];
    [sp2 setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    [foot addArrangedSubview:sp2];

    if (t.resultURLs.count > 0) {
        UIButton *save = [UIButton buttonWithType:UIButtonTypeSystem];
        [save setTitle:@"⤓ 存到相册" forState:UIControlStateNormal];
        save.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
        save.tag = (NSInteger)[[KLStore shared].tasks indexOfObject:t];
        [save addTarget:self action:@selector(saveTapped:) forControlEvents:UIControlEventTouchUpInside];
        [foot addArrangedSubview:save];
    }
    [card.stack addArrangedSubview:foot];

    if (t.error.length > 0) {
        UILabel *err = [[UILabel alloc] init];
        err.text = t.error;
        err.font = [UIFont systemFontOfSize:11];
        err.textColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.85];
        err.numberOfLines = 0;
        [card.stack addArrangedSubview:err];
    }
    return card;
}

- (void)saveTapped:(UIButton *)sender {
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)[KLStore shared].tasks.count) return;
    KLTask *t = [KLStore shared].tasks[(NSUInteger)idx];

    sender.enabled = NO;
    KLShowToast(@"开始下载…");
    for (NSString *url in t.resultURLs) {
        [[KLAPI shared] fetchData:url completion:^(NSData *data, NSString *err) {
            if (!data) {
                sender.enabled = YES;
                KLShowToast([NSString stringWithFormat:@"保存失败：%@", err ?: @"下载失败"]);
                return;
            }
            if (t.kind == KLTaskKindVideo) {
                NSString *tmp = [NSTemporaryDirectory() stringByAppendingPathComponent:
                                 [NSString stringWithFormat:@"%@.mp4", [[NSUUID UUID] UUIDString]]];
                NSError *werr = nil;
                [data writeToFile:tmp options:NSDataWritingAtomic error:&werr];
                if (werr) {
                    sender.enabled = YES;
                    KLShowToast([NSString stringWithFormat:@"保存失败：%@", werr.localizedDescription]);
                    return;
                }
                UISaveVideoAtPathToSavedPhotosAlbum(tmp, self, @selector(image:didFinishSavingWithError:contextInfo:), NULL);
            } else {
                UIImage *img = [UIImage imageWithData:data];
                if (!img) {
                    sender.enabled = YES;
                    KLShowToast(@"保存失败：图片解码失败");
                    return;
                }
                UIImageWriteToSavedPhotosAlbum(img, self, @selector(image:didFinishSavingWithError:contextInfo:), NULL);
            }
        }];
    }
}

- (void)image:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)ctx {
    KLShowToast(error ? [NSString stringWithFormat:@"保存失败：%@", error.localizedDescription]
                      : @"已保存到相册");
}

@end
