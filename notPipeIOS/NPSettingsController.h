#import <UIKit/UIKit.h>

@interface NPSettingsController : UIViewController <UIActionSheetDelegate, UITextFieldDelegate> {
    UIScrollView *_scrollView;
    NSMutableArray *_switches;
    NSMutableArray *_fields;
    NSMutableArray *_segments;
    BOOL _refreshing;
}
@end
