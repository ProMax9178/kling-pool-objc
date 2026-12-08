#import "KLAppDelegate.h"
#import "KLAccountsViewController.h"
#import "KLGenerateViewController.h"
#import "KLTasksViewController.h"
#import "KLKit.h"

@implementation KLAppDelegate

- (BOOL)application:(UIApplication *)application
didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];

    KLAccountsViewController *accounts = [KLAccountsViewController new];
    UINavigationController *nav1 = [[UINavigationController alloc] initWithRootViewController:accounts];
    nav1.navigationBar.prefersLargeTitles = NO;
    nav1.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"号池" image:[UIImage systemImageNamed:@"person.2.fill"] tag:0];

    UINavigationController *nav2 = [[UINavigationController alloc]
        initWithRootViewController:[KLGenerateViewController new]];
    nav2.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"生成" image:[UIImage systemImageNamed:@"sparkles"] tag:1];

    UINavigationController *nav3 = [[UINavigationController alloc]
        initWithRootViewController:[KLTasksViewController new]];
    nav3.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"任务" image:[UIImage systemImageNamed:@"tray.full.fill"] tag:2];

    UITabBarController *tabs = [[UITabBarController alloc] init];
    tabs.viewControllers = @[nav1, nav2, nav3];
    tabs.tabBar.tintColor = KLAccent();

    for (UINavigationController *nav in @[nav1, nav2, nav3]) {
        nav.navigationBar.prefersLargeTitles = NO;
    }

    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
