#import "KLWebLoginViewController.h"
#import "KLKit.h"
#import <WebKit/WebKit.h>

@interface KLWebLoginViewController () <WKNavigationDelegate>
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic) BOOL finished;
@end

@implementation KLWebLoginViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"登录可灵";
    self.view.backgroundColor = [UIColor systemBackgroundColor];

    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"取消"
                                         style:UIBarButtonItemStylePlain
                                        target:self action:@selector(cancelTapped)];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.text = @"在下方页面用手机号登录，成功后会自动返回";
    self.statusLabel.font = [UIFont systemFontOfSize:12];
    self.statusLabel.textColor = [UIColor secondaryLabelColor];
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.statusLabel];

    WKWebViewConfiguration *cfg = [[WKWebViewConfiguration alloc] init];
    cfg.websiteDataStore = [WKWebsiteDataStore defaultDataStore];
    self.webView = [[WKWebView alloc] initWithFrame:CGRectZero configuration:cfg];
    self.webView.navigationDelegate = self;
    self.webView.translatesAutoresizingMaskIntoConstraints = NO;
    self.webView.allowsBackForwardNavigationGestures = YES;
    [self.view addSubview:self.webView];

    [NSLayoutConstraint activateConstraints:@[
        [self.statusLabel.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [self.statusLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.statusLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [self.webView.topAnchor constraintEqualToAnchor:self.statusLabel.bottomAnchor constant:8],
        [self.webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.webView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    NSURL *url = [NSURL URLWithString:@"https://klingai.com/app/"];
    [self.webView loadRequest:[NSURLRequest requestWithURL:url]];

    self.timer = [NSTimer scheduledTimerWithTimeInterval:1.5
                                                   target:self
                                                 selector:@selector(pollCookies)
                                                 userInfo:nil
                                                  repeats:YES];
}

- (void)cancelTapped {
    [self finishWithCookies:nil error:@"已取消"];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.timer invalidate];
    self.timer = nil;
}

- (void)pollCookies {
    if (self.finished) return;
    __weak typeof(self) weakSelf = self;
    [[WKWebsiteDataStore defaultDataStore].httpCookieStore getAllCookies:^(NSArray<NSHTTPCookie *> *cookies) {
        [weakSelf inspectCookies:cookies];
    }];
}

- (void)inspectCookies:(NSArray<NSHTTPCookie *> *)cookies {
    if (self.finished) return;

    NSMutableDictionary<NSString *, NSString *> *jar = [NSMutableDictionary dictionary];
    BOOL hasSession = NO;
    for (NSHTTPCookie *c in cookies) {
        if (![c.domain containsString:@"klingai"]) continue;
        if (c.name.length == 0) continue;
        jar[c.name] = c.value ?: @"";
        if ([c.name isEqualToString:@"klingcn.web.api_st"] && c.value.length > 0) hasSession = YES;
    }
    // 网页登录成功后会话令牌和 userId 都会到位
    if (hasSession && jar[@"userId"] && jar[@"userId"].length > 0) {
        [self finishWithCookies:jar error:nil];
    }
}

- (void)finishWithCookies:(NSDictionary<NSString *, NSString *> *)cookies error:(NSString *)err {
    if (self.finished) return;
    self.finished = YES;
    [self.timer invalidate];
    self.timer = nil;
    if (self.onFinish) self.onFinish(cookies, err);
}

#pragma mark - WKNavigationDelegate

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    [self pollCookies];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    self.statusLabel.text = [NSString stringWithFormat:@"页面加载失败：%@", error.localizedDescription];
}

@end
