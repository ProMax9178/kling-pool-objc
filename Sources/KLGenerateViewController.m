#import "KLGenerateViewController.h"
#import "KLStore.h"
#import "KLKit.h"

@interface KLGenerateViewController () <UITextViewDelegate>
@property (nonatomic, strong) KLStatChip *pointChip;
@property (nonatomic, strong) KLStatChip *accountChip;
@property (nonatomic, strong) UITextView *promptView;
@property (nonatomic, strong) UISegmentedControl *kindSeg;
@property (nonatomic, strong) KLCard *videoCard;
@property (nonatomic, strong) UISegmentedControl *modelSeg;
@property (nonatomic, strong) UISegmentedControl *durationSeg;
@property (nonatomic, strong) UISwitch *hqSwitch;
@property (nonatomic, strong) UITextField *imageField;
@property (nonatomic, strong) UITextView *negativeView;
@property (nonatomic, strong) KLPrimaryButton *goButton;
@property (nonatomic, strong) UILabel *footer;
@end

@implementation KLGenerateViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"生成";
    self.view.backgroundColor = KLGroupedBG();

    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectZero];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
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
        [stack.topAnchor constraintEqualToAnchor:scroll.topAnchor constant:12],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor constant:-24],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor constant:-16],
        [stack.widthAnchor constraintEqualToAnchor:scroll.widthAnchor constant:-32]
    ]];

    self.pointChip = [[KLStatChip alloc] initWithIcon:@"" label:@"可用点数" value:@"0.0" tint:[UIColor labelColor]];
    self.accountChip = [[KLStatChip alloc] initWithIcon:@"" label:@"可用号" value:@"0" tint:[UIColor labelColor]];
    UIStackView *chips = [[UIStackView alloc] initWithArrangedSubviews:@[self.pointChip, self.accountChip]];
    chips.axis = UILayoutConstraintAxisHorizontal;
    chips.spacing = 10;
    chips.distribution = UIStackViewDistributionFillEqually;
    [stack addArrangedSubview:chips];

    // 提示词
    KLCard *promptCard = [[KLCard alloc] init];
    [promptCard.stack addArrangedSubview:[self sectionTitle:@"提示词"]];
    self.promptView = [self textViewWithHeight:104];
    [promptCard.stack addArrangedSubview:self.promptView];

    self.kindSeg = [[UISegmentedControl alloc] initWithItems:@[@"视频", @"图片"]];
    self.kindSeg.selectedSegmentIndex = 0;
    [self.kindSeg addTarget:self action:@selector(kindChanged) forControlEvents:UIControlEventValueChanged];
    [promptCard.stack addArrangedSubview:self.kindSeg];
    [stack addArrangedSubview:promptCard];

    // 视频参数
    self.videoCard = [[KLCard alloc] init];
    [self.videoCard.stack addArrangedSubview:[self sectionTitle:@"视频参数"]];

    self.modelSeg = [[UISegmentedControl alloc] initWithItems:@[@"1.0", @"1.5", @"1.6", @"2.1"]];
    self.modelSeg.selectedSegmentIndex = 2;
    UIStackView *modelRow = [self labeledRow:@"模型" control:self.modelSeg];
    [self.videoCard.stack addArrangedSubview:modelRow];

    self.durationSeg = [[UISegmentedControl alloc] initWithItems:@[@"5 秒", @"10 秒"]];
    self.durationSeg.selectedSegmentIndex = 0;
    [self.durationSeg.widthAnchor constraintEqualToConstant:150].active = YES;
    [self.videoCard.stack addArrangedSubview:[self labeledRow:@"时长" control:self.durationSeg]];

    self.hqSwitch = [[UISwitch alloc] init];
    [self.videoCard.stack addArrangedSubview:[self labeledRow:@"高质量模式" control:self.hqSwitch]];

    self.imageField = [[UITextField alloc] init];
    self.imageField.placeholder = @"首帧图片地址（图生视频，可留空）";
    self.imageField.font = [UIFont systemFontOfSize:13];
    self.imageField.backgroundColor = [UIColor tertiarySystemFillColor];
    self.imageField.layer.cornerRadius = 10;
    self.imageField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.imageField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.imageField.keyboardType = UIKeyboardTypeURL;
    self.imageField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 1)];
    self.imageField.leftViewMode = UITextFieldViewModeAlways;
    [self.imageField.heightAnchor constraintEqualToConstant:40].active = YES;
    [self.videoCard.stack addArrangedSubview:self.imageField];
    [stack addArrangedSubview:self.videoCard];

    // 反向提示词
    KLCard *negCard = [[KLCard alloc] init];
    [negCard.stack addArrangedSubview:[self sectionTitle:@"反向提示词"]];
    self.negativeView = [self textViewWithHeight:72];
    [negCard.stack addArrangedSubview:self.negativeView];
    [stack addArrangedSubview:negCard];

    self.goButton = [[KLPrimaryButton alloc] init];
    [self.goButton setTitle:@"开始生成" forState:UIControlStateNormal];
    [self.goButton addTarget:self action:@selector(goTapped) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:self.goButton];

    self.footer = [[UILabel alloc] init];
    self.footer.font = [UIFont systemFontOfSize:11];
    self.footer.textColor = [UIColor tertiaryLabelColor];
    self.footer.numberOfLines = 0;
    self.footer.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:self.footer];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissKeyboard)];
    tap.cancelsTouchesInView = NO;
    [scroll addGestureRecognizer:tap];
}

- (UILabel *)sectionTitle:(NSString *)text {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    l.textColor = [UIColor secondaryLabelColor];
    return l;
}

- (UITextView *)textViewWithHeight:(CGFloat)h {
    UITextView *tv = [[UITextView alloc] init];
    tv.font = [UIFont systemFontOfSize:15];
    tv.backgroundColor = [UIColor tertiarySystemFillColor];
    tv.layer.cornerRadius = 12;
    tv.textContainerInset = UIEdgeInsetsMake(10, 8, 10, 8);
    tv.autocorrectionType = UITextAutocorrectionTypeNo;
    [tv.heightAnchor constraintEqualToConstant:h].active = YES;
    return tv;
}

- (UIStackView *)labeledRow:(NSString *)title control:(UIView *)control {
    UILabel *l = [[UILabel alloc] init];
    l.text = title;
    l.font = [UIFont systemFontOfSize:14];
    UIView *spacer = [[UIView alloc] init];
    [spacer setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[l, spacer, control]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 8;
    row.alignment = UIStackViewAlignmentCenter;
    return row;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    __weak typeof(self) weakSelf = self;
    [KLStore shared].onChange = ^{ [weakSelf renderStats]; };
    [self renderStats];
}

- (void)renderStats {
    KLStore *s = [KLStore shared];
    [self.pointChip setValueText:[NSString stringWithFormat:@"%.1f", [s totalPoints]]];
    [self.accountChip setValueText:[NSString stringWithFormat:@"%ld", (long)[s usableCount]]];
    self.goButton.enabled = !s.busy;
    if (s.busy) {
        [self.goButton setTitle:(s.progress ?: @"处理中…") forState:UIControlStateNormal];
    } else {
        [self.goButton setTitle:@"开始生成" forState:UIControlStateNormal];
    }
    self.footer.text = [s usableCount] == 0
        ? @"没有可用账号，先去「账号」页添加并刷新额度"
        : @"自动挑剩余点数最高的账号，失败会换下一个";
}

- (void)kindChanged {
    BOOL video = self.kindSeg.selectedSegmentIndex == 0;
    self.videoCard.hidden = !video;
}

- (void)dismissKeyboard {
    [self.view endEditing:YES];
}

- (void)goTapped {
    NSString *prompt = [self.promptView.text stringByTrimmingCharactersInSet:
                        [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSInteger modelIndex = self.modelSeg.selectedSegmentIndex;
    NSArray *models = @[@"1.0", @"1.5", @"1.6", @"2.1"];

    NSDictionary *opts = @{
        @"prompt": prompt,
        @"kind": @(self.kindSeg.selectedSegmentIndex == 0 ? KLTaskKindVideo : KLTaskKindImage),
        @"imageURL": [self.imageField.text ?: @"" stringByTrimmingCharactersInSet:
                      [NSCharacterSet whitespaceAndNewlineCharacterSet]],
        @"hq": @(self.hqSwitch.isOn),
        @"model": models[(NSUInteger)MAX(0, MIN(modelIndex, 3))],
        @"duration": @(self.durationSeg.selectedSegmentIndex == 0 ? 5 : 10),
        @"negative": self.negativeView.text ?: @""
    };

    [self dismissKeyboard];
    __weak typeof(self) weakSelf = self;
    [[KLStore shared] generate:opts completion:^(NSString *msg) {
        KLShowToast(msg);
        [weakSelf renderStats];
    }];
}

@end
