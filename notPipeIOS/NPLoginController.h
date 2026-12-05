#import <UIKit/UIKit.h>

@interface NPLoginController : UIViewController <UIAlertViewDelegate> {
    UILabel *_instructions;
    UILabel *_codeLabel;
    UIButton *_startButton;
    UIButton *_openButton;
    UIButton *_checkButton;
    UIActivityIndicatorView *_activity;
    NSDictionary *_loginInfo;
    BOOL _checking;
}
@end
