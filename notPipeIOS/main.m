#import <UIKit/UIKit.h>
#import "NPAppDelegate.h"

int main(int argc, char *argv[]) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    int result = UIApplicationMain(argc, argv, nil, @"NPAppDelegate");
    [pool drain];
    return result;
}
