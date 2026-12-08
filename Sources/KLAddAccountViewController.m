#import "KLAddAccountViewController.h"
#import "KLStore.h"
#import "KLKit.h"

@interface KLAddAccountViewController () <UITextFieldDelegate, UITextViewDelegate>
@property (nonatomic, strong) UISegmentedControl *modeSeg;
@property (nonatomic, strong) UISegmentedControl *regionSeg;
@property (nonatomic, strong) UITextField *emailField;
@property (nonatomic, strong) UITextField *passwordField;
@property (nonatomic, strong) UITextView *cookieView;
@property (nonatomic, strong) UITextField *noteField;
@property (nonatomic, strong) UILabel *hintLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UIButton *addButton;
@end

@implementation KLAddAccountViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"添加账号";
    self.view.backgroundColor = KLGroupedBG();
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancelTapped)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:@"添加" style:UIBarButtonItemStyleDone target:self action:@selector(addTapped)];

    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectZero];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    [self.view addSubview:scroll];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:scroll.topAnchor constant:16],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:-24],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor constant:-16],
        [stack.widthAnchor constraintEqualToAnchor:scroll.widthAnchor constant:-32]
    ]];

    self.modeSeg = [[UISegmentedControl alloc] initWithItems:@[@"邮箱密码", @"Cookie"]];
    self.modeSeg.selectedSegmentIndex = 0;
    [self.modeSeg addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    [stack addArrangedSubview:self.modeSeg];

    KLCard *card = [[KLCard alloc] init];
    self.emailField = [self fieldWithPlaceholder:@"邮箱 / 账号标识"];
    self.emailField.keyboardType = UIKeyboardTypeEmailAddress;
    self.passwordField = [self fieldWithPlaceholder:@"密码"];
    self.passwordField.secureTextEntry = YES;
    self.cookieView = [[UITextView alloc] init];
    self.cookieView.font = [UIFont systemFontOfSize:13];
    self.cookieView.backgroundColor = [UIColor tertiarySystemFillColor];
    self.cookieView.layer.cornerRadius = 10;
    self.cookieView.textContainerInset = UIEdgeInsetsMake(8, 8, 8, 8);
    self.cookieView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.cookieView.autocorrectionType = UITextAutocorrectionTypeNo;
    [self.cookieView.heightAnchor constraintEqualToConstant:96].active = YES;
    self.cookieView.delegate = self;

    [card.stack addArrangedSubview:self.emailField];
    [card.stack addArrangedSubview:self.passwordField];
    [card.stack addArrangedSubview:self.cookieView];
    [stack addArrangedSubview:card];

    KLCard *more = [[KLCard alloc] init];
    UILabel *regionTitle = [[UILabel alloc] init];
    regionTitle.text = @"地区";
    regionTitle.font = [UIFont systemFontOfSize:13];
    regionTitle.textColor = [UIColor secondaryLabelColor];
    [more.stack addArrangedSubview:regionTitle];

    self.regionSeg = [[UISegmentedControl alloc] initWithItems:@[@"自动", @"国内版", @"国际版"]];
    self.regionSeg.selectedSegmentIndex = 0;
    [more.stack addArrangedSubview:self.regionSeg];

    self.noteField = [self fieldWithPlaceholder:@"备注（可选）"];
    [more.stack addArrangedSubview:self.noteField];
    [stack addArrangedSubview:more];

    self.hintLabel = [[UILabel alloc] init];
    self.hintLabel.text = @"密码只存在本机的钥匙串里，不会上传。";
    self.hintLabel.font = [UIFont systemFontOfSize:11.5];
    self.hintLabel.textColor = [UIColor secondaryLabelColor];
    self.hintLabel.numberOfLines = 0;
    [stack addArrangedSubview:self.hintLabel];

    self.addButton = [[KLPrimaryButton alloc] init];
    [self.addButton setTitle:@"添加并登录" forState:UIControlStateNormal];
    [self.addButton addTarget:self action:@selector(addTapped) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:self.addButton];
    self.navigationItem.rightBarButtonItem = nil;

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    self.spinner.hidesWhenStopped = YES;
    self.spinner.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.spinner];
    [NSLayoutConstraint activateConstraints:@[
        [self.spinner.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.spinner.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor]
    ]];

    [self modeChanged];
}

- (UITextField *)fieldWithPlaceholder:(NSString *)ph {
    UITextField *f = [[UITextField alloc] init];
    f.placeholder = ph;
    f.font = [UIFont systemFontOfSize:15];
    f.borderStyle = UITextBorderStyleNone;
    f.backgroundColor = [UIColor tertiarySystemFillColor];
    f.layer.cornerRadius = 10;
    f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    f.autocorrectionType = UITextAutocorrectionTypeNo;
    f.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 1)];
    f.leftViewMode = UITextFieldViewModeAlways;
    f.rightView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 1)];
    f.rightViewMode = UITextFieldViewModeAlways;
    [f.heightAnchor constraintEqualToConstant:44].active = YES;
    return f;
}

- (void)modeChanged {
    BOOL cookie = self.modeSeg.selectedSegmentIndex == 1;
    self.passwordField.hidden = cookie;
    self.cookieView.hidden = !cookie;
    self.emailField.placeholder = cookie ? @"账号标识（随便填，用于区分）" : @"邮箱";
    self.hintLabel.text = cookie
        ? @"从浏览器里复制整段 cookie 粘进来。没有密码时，cookie 过期后需要重新添加。"
        : @"密码只存在本机的钥匙串里，不会上传。";
}

- (void)cancelTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)addTapped {
    NSString *email = [self.emailField.text stringByTrimmingCharactersInSet:
                       [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (email.length == 0) { [self alert:@"请填写邮箱或账号标识"]; return; }

    BOOL cookieMode = self.modeSeg.selectedSegmentIndex == 1;
    KLAccount *seed = [KLAccount new];
    seed.email = email;
    seed.password = cookieMode ? @"" : (self.passwordField.text ?: @"");
    seed.note = self.noteField.text ?: @"";
    NSArray *regions = @[@"auto", @"cn", @"intl"];
    seed.region = regions[(NSUInteger)MAX(0, self.regionSeg.selectedSegmentIndex)];

    if (cookieMode) {
        NSMutableDictionary *ck = [NSMutableDictionary dictionary];
        for (NSString *part in [self.cookieView.text componentsSeparatedByString:@";"]) {
            NSString *s = [part stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            NSRange eq = [s rangeOfString:@"="];
            if (eq.location == NSNotFound) continue;
            NSString *k = [s substringToIndex:eq.location];
            NSString *v = [s substringFromIndex:eq.location + 1];
            if (k.length > 0) ck[k] = v;
        }
        seed.cookies = ck;
    }

    self.addButton.enabled = NO;
    [self.addButton setTitle:@"登录中…" forState:UIControlStateNormal];
    [self.spinner startAnimating];

    __weak typeof(self) weakSelf = self;
    [[KLStore shared] addAccount:seed completion:^(BOOL ok, NSString *msg) {
        [weakSelf.spinner stopAnimating];
        weakSelf.addButton.enabled = YES;
        [weakSelf.addButton setTitle:@"添加并登录" forState:UIControlStateNormal];
        if (ok) {
            KLShowToast(@"已添加");
            [weakSelf dismissViewControllerAnimated:YES completion:nil];
        } else {
            [weakSelf alert:msg];
        }
    }];
}

- (void)alert:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"提示"
                                                              message:msg
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
