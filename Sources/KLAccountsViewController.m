#import "KLAccountsViewController.h"
#import "KLStore.h"
#import "KLKit.h"
#import "KLAddAccountViewController.h"
#import "KLWebLoginViewController.h"
#import <objc/runtime.h>

@interface KLAccountsViewController ()
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *content;
@property (nonatomic, strong) KLStatChip *pointChip;
@property (nonatomic, strong) KLStatChip *usableChip;
@property (nonatomic, strong) UIStackView *rowsStack;
@property (nonatomic, strong) UIRefreshControl *refresher;
@end

@implementation KLAccountsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"号池";
    self.view.backgroundColor = KLGroupedBG();

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                             target:self action:@selector(addTapped)];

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

    self.refresher = [[UIRefreshControl alloc] init];
    [self.refresher addTarget:self action:@selector(pullRefresh) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.refresher];

    self.content = [[UIStackView alloc] init];
    self.content.axis = UILayoutConstraintAxisVertical;
    self.content.spacing = 12;
    self.content.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scroll addSubview:self.content];
    [NSLayoutConstraint activateConstraints:@[
        [self.content.topAnchor constraintEqualToAnchor:self.scroll.topAnchor constant:12],
        [self.content.bottomAnchor constraintEqualToAnchor:self.scroll.bottomAnchor constant:-24],
        [self.content.leadingAnchor constraintEqualToAnchor:self.scroll.leadingAnchor constant:16],
        [self.content.trailingAnchor constraintEqualToAnchor:self.scroll.trailingAnchor constant:-16],
        [self.content.widthAnchor constraintEqualToAnchor:self.scroll.widthAnchor constant:-32]
    ]];

    [self buildStaticUI];

    __weak typeof(self) weakSelf = self;
    [KLStore shared].onChange = ^{ [weakSelf renderAccounts]; };
    [self renderAccounts];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    __weak typeof(self) weakSelf = self;
    [KLStore shared].onChange = ^{ [weakSelf renderAccounts]; };
    [self renderAccounts];
}

- (void)buildStaticUI {
    self.pointChip = [[KLStatChip alloc] initWithIcon:@"" label:@"合计点数" value:@"0.0" tint:[UIColor labelColor]];
    self.usableChip = [[KLStatChip alloc] initWithIcon:@"" label:@"可用账号" value:@"0/0" tint:[UIColor labelColor]];
    UIStackView *chips = [[UIStackView alloc] initWithArrangedSubviews:@[self.pointChip, self.usableChip]];
    chips.axis = UILayoutConstraintAxisHorizontal;
    chips.spacing = 10;
    chips.distribution = UIStackViewDistributionFillEqually;
    [self.content addArrangedSubview:chips];

    KLCard *actionCard = [[KLCard alloc] init];
    UIButton *refreshBtn = [self actionButton:@"刷新额度" color:KLAccent() action:@selector(refreshTapped)];
    UIButton *dailyBtn = [self actionButton:@"领免费点" color:KLGreen() action:@selector(dailyTapped)];
    UIStackView *btnRow = [[UIStackView alloc] initWithArrangedSubviews:@[refreshBtn, dailyBtn]];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFillEqually;
    [actionCard.stack addArrangedSubview:btnRow];
    [self.content addArrangedSubview:actionCard];

    self.rowsStack = [[UIStackView alloc] init];
    self.rowsStack.axis = UILayoutConstraintAxisVertical;
    self.rowsStack.spacing = 10;
    [self.content addArrangedSubview:self.rowsStack];

    UILabel *footer = [[UILabel alloc] init];
    footer.text = @"额度用完或提交失败会自动冷却 30 分钟\n生成时按剩余点数从高到低自动选号";
    footer.font = [UIFont systemFontOfSize:11];
    footer.textColor = [UIColor tertiaryLabelColor];
    footer.numberOfLines = 0;
    footer.textAlignment = NSTextAlignmentCenter;
    [self.content addArrangedSubview:footer];
}

- (UIButton *)actionButton:(NSString *)title color:(UIColor *)color action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:color forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    b.backgroundColor = [color colorWithAlphaComponent:0.13];
    b.layer.cornerRadius = 11;
    [b.heightAnchor constraintEqualToConstant:42].active = YES;
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

#pragma mark - 渲染

- (void)renderAccounts {
    KLStore *store = [KLStore shared];
    [self.pointChip setValueText:[NSString stringWithFormat:@"%.1f", [store totalPoints]]];
    [self.usableChip setValueText:[NSString stringWithFormat:@"%ld/%lu",
                                  (long)[store usableCount], (unsigned long)store.accounts.count]];

    for (UIView *v in self.rowsStack.arrangedSubviews) {
        [self.rowsStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    if (store.accounts.count == 0) {
        [self.rowsStack addArrangedSubview:[[KLEmptyState alloc] initWithIcon:@""
                                                                         text:@"还没有账号，点右上角添加"]];
        return;
    }
    for (KLAccount *acc in store.accounts) {
        [self.rowsStack addArrangedSubview:[self rowFor:acc]];
    }
}

- (UIColor *)statusColorFor:(KLAccount *)acc {
    if ([acc isCooling]) return [UIColor systemOrangeColor];
    if (!acc.points || acc.points.doubleValue <= 0) return [UIColor systemRedColor];
    return KLGreen();
}

- (UIView *)rowFor:(KLAccount *)acc {
    KLCard *card = [[KLCard alloc] init];
    UIColor *tint = [self statusColorFor:acc];

    UIView *circle = [[UIView alloc] init];
    circle.backgroundColor = [tint colorWithAlphaComponent:0.16];
    circle.layer.cornerRadius = 20;
    circle.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [circle.widthAnchor constraintEqualToConstant:40],
        [circle.heightAnchor constraintEqualToConstant:40]
    ]];

    UILabel *initial = [[UILabel alloc] init];
    initial.text = acc.email.length ? [[acc.email substringToIndex:1] uppercaseString] : @"?";
    initial.font = [UIFont systemFontOfSize:17 weight:UIFontWeightBold];
    initial.textColor = tint;
    initial.textAlignment = NSTextAlignmentCenter;
    initial.translatesAutoresizingMaskIntoConstraints = NO;
    [circle addSubview:initial];
    [NSLayoutConstraint activateConstraints:@[
        [initial.centerXAnchor constraintEqualToAnchor:circle.centerXAnchor],
        [initial.centerYAnchor constraintEqualToAnchor:circle.centerYAnchor]
    ]];

    UILabel *email = [[UILabel alloc] init];
    email.text = acc.email;
    email.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightSemibold];
    email.lineBreakMode = NSLineBreakByTruncatingTail;

    UILabel *region = [[UILabel alloc] init];
    region.text = [acc.region isEqualToString:@"intl"] ? @"  国际  " : @"  国内  ";
    region.font = [UIFont systemFontOfSize:9 weight:UIFontWeightBold];
    region.textColor = [UIColor secondaryLabelColor];
    region.backgroundColor = [UIColor tertiarySystemFillColor];
    region.layer.cornerRadius = 7;
    region.layer.masksToBounds = YES;

    UIStackView *titleRow = [[UIStackView alloc] initWithArrangedSubviews:@[email, region]];
    titleRow.axis = UILayoutConstraintAxisHorizontal;
    titleRow.spacing = 6;
    titleRow.alignment = UIStackViewAlignmentCenter;

    NSMutableString *detail = [NSMutableString stringWithFormat:@"%@ 点", [acc pointsText]];
    if ([acc isCooling]) {
        [detail appendFormat:@"    冷却 %ld 分", (long)[acc coolingMinutes]];
    }
    UILabel *detailLabel = [[UILabel alloc] init];
    detailLabel.text = detail;
    detailLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.5 weight:UIFontWeightMedium];
    detailLabel.textColor = tint;

    UIStackView *texts = [[UIStackView alloc] initWithArrangedSubviews:@[titleRow, detailLabel]];
    texts.axis = UILayoutConstraintAxisVertical;
    texts.spacing = 5;
    texts.alignment = UIStackViewAlignmentLeading;

    if (acc.lastError.length > 0) {
        UILabel *err = [[UILabel alloc] init];
        err.text = acc.lastError;
        err.font = [UIFont systemFontOfSize:11];
        err.textColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.8];
        err.lineBreakMode = NSLineBreakByTruncatingTail;
        [texts addArrangedSubview:err];
    }
    if (acc.note.length > 0) {
        UILabel *note = [[UILabel alloc] init];
        note.text = acc.note;
        note.font = [UIFont systemFontOfSize:11];
        note.textColor = [UIColor secondaryLabelColor];
        [texts addArrangedSubview:note];
    }

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[circle, texts]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 12;
    row.alignment = UIStackViewAlignmentTop;
    [card.stack addArrangedSubview:row];

    UITapGestureRecognizer *longPress = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(cardTapped:)];
    [card addGestureRecognizer:longPress];
    objc_setAssociatedObject(longPress, "acc", acc, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    return card;
}

- (void)cardTapped:(UITapGestureRecognizer *)g {
    KLAccount *acc = objc_getAssociatedObject(g, "acc");
    if (!acc) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:acc.email
                                                                  message:@"选择操作"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"删除账号" style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *a) {
        [[KLStore shared] deleteAccount:acc];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect = CGRectMake(self.view.bounds.size.width / 2, 60, 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

#pragma mark - 动作

- (void)pullRefresh {
    __weak typeof(self) weakSelf = self;
    [[KLStore shared] refreshAll:^{
        [weakSelf.refresher endRefreshing];
    }];
}

- (void)refreshTapped {
    KLShowToast(@"正在刷新额度…");
    __weak typeof(self) weakSelf = self;
    [[KLStore shared] refreshAll:^{
        KLShowToast(@"刷新完成");
        [weakSelf renderAccounts];
    }];
}

- (void)dailyTapped {
    [[KLStore shared] claimDailyAll:^(NSString *msg) {
        KLShowToast(msg);
    }];
}

- (void)addTapped {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"添加账号"
                                                                  message:nil
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"手机号登录（网页）"
                                             style:UIAlertActionStyleDefault
                                           handler:^(UIAlertAction *a) { [self webLogin]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"邮箱密码 / Cookie"
                                             style:UIAlertActionStyleDefault
                                           handler:^(UIAlertAction *a) { [self formLogin]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect =
        CGRectMake(self.view.bounds.size.width - 40, 40, 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)formLogin {
    KLAddAccountViewController *vc = [KLAddAccountViewController new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)webLogin {
    KLWebLoginViewController *vc = [KLWebLoginViewController new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    __weak typeof(self) weakSelf = self;
    vc.onFinish = ^(NSDictionary<NSString *, NSString *> *cookies, NSString *err) {
        [weakSelf dismissViewControllerAnimated:YES completion:^{
            if (cookies.count == 0) {
                if (err.length && ![err isEqualToString:@"已取消"]) KLShowToast(err);
                return;
            }
            KLAccount *seed = [KLAccount new];
            seed.email = @"用户";
            seed.note = @"网页登录";
            seed.cookies = [NSMutableDictionary dictionaryWithDictionary:cookies];
            KLShowToast(@"正在验证登录态…");
            [[KLStore shared] addAccount:seed completion:^(BOOL ok, NSString *msg) {
                KLShowToast(ok ? @"已添加" : msg);
            }];
        }];
    };
    [self presentViewController:nav animated:YES completion:nil];
}

@end
