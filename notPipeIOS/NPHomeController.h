#import <UIKit/UIKit.h>

@interface NPHomeController : UIViewController <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate> {
    UITableView *_tableView;
    UITableView *_suggestionTable;
    NSArray *_suggestions;
    UITextField *_searchField;
    UIView *_bottomBar;
    UIView *_searchHeader;
    UILabel *_messageLabel;
    UIActivityIndicatorView *_activity;
    NSMutableArray *_items;
    NSArray *_channels;
    NSDictionary *_profile;
    NSInteger _tabIndex;
    BOOL _busy;
    BOOL _initialLoaded;
}
@end
