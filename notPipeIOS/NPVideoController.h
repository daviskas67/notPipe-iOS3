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
    UILabel *_channelLabel;
    UIButton *_playbackLabel;
    UIButton *_subscribeButton;
    UIButton *_playButton;
    UIView *_relatedUnderline;
    UIView *_commentsUnderline;
    BOOL _showComments;
    BOOL _loading;
    BOOL _subscribed;
    NSString *_pendingQuality;
    NSString *_pendingCodec;
    UIViewController *_playbackController;
    MPMoviePlayerController *_movieController;
    NSURLConnection *_downloadConnection;
    NSFileHandle *_downloadFileHandle;
    NSString *_downloadPath;
    BOOL _downloadStarted;
}
- (id)initWithVideo:(NSDictionary *)video;
@end
