#import "NPAppDelegate.h"
#import "NPHomeController.h"

@implementation NPAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    (void)application; (void)launchOptions;
    _window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    _window.backgroundColor = [UIColor blackColor];
    NPHomeController *home = [[NPHomeController alloc] init];
    _navigationController = [[UINavigationController alloc] initWithRootViewController:home];
    [_navigationController.navigationBar setBarStyle:UIBarStyleBlack];
    [_navigationController.navigationBar setTintColor:[UIColor blackColor]];
    [home release];
    [_window addSubview:[_navigationController view]];
    [_window makeKeyAndVisible];
    return YES;
}

- (void)applicationDidReceiveMemoryWarning:(UIApplication *)application {
    (void)application;
}

- (void)dealloc {
    [_navigationController release];
    [_window release];
    [super dealloc];
}
@end
