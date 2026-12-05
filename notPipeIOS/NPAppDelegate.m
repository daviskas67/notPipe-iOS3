#import "NPAppDelegate.h"
#import "NPHomeController.h"
#import "NPAPIClient.h"

@implementation NPAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    (void)application; (void)launchOptions;
    _window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    NPHomeController *home = [[NPHomeController alloc] initWithStyle:UITableViewStylePlain];
    _navigationController = [[UINavigationController alloc] initWithRootViewController:home];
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
