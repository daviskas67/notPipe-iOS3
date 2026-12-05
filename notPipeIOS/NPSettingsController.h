#import <UIKit/UIKit.h>

@interface NPSettingsController : UITableViewController <UIActionSheetDelegate> {
    BOOL _refreshing;
    UIActivityIndicatorView *_activity;
}
@end
