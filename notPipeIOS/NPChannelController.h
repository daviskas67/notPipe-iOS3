#import <UIKit/UIKit.h>

@interface NPChannelController : UIViewController <UITableViewDataSource, UITableViewDelegate> {
    NSString *_channelID;
    NSString *_provider;
    NSString *_instance;
    NSDictionary *_channel;
    NSArray *_videos;
    UITableView *_tableView;
    UIActivityIndicatorView *_activity;
    NSInteger _sort;
}
- (id)initWithChannelID:(NSString *)channelID provider:(NSString *)provider instance:(NSString *)instance;
@end
