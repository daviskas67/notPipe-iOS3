#import <UIKit/UIKit.h>
#import <MediaPlayer/MediaPlayer.h>

@interface NPVideoController : UIViewController <UITableViewDataSource, UITableViewDelegate, UIActionSheetDelegate> {
    NSDictionary *_video;
    NSDictionary *_detail;
    NSArray *_related;
    NSArray *_comments;
    UITableView *_tableView;
    UIView *_headerView;
    UILabel *_titleLabel;
    UILabel *_metaLabel;
    UIButton *_playButton;
    UIButton *_channelButton;
    UISegmentedControl *_segments;
    BOOL _showComments;
    BOOL _loading;
    NSString *_pendingQuality;
    NSString *_pendingCodec;
    MPMoviePlayerController *_movieController;
}
- (id)initWithVideo:(NSDictionary *)video;
@end
