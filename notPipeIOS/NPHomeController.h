#import <UIKit/UIKit.h>

@interface NPHomeController : UITableViewController <UISearchBarDelegate> {
    NSMutableArray *_items;
    UISearchBar *_searchBar;
    NSString *_query;
    BOOL _busy;
    BOOL _fixedItems;
}
- (id)initWithItems:(NSArray *)items title:(NSString *)title;
@end
