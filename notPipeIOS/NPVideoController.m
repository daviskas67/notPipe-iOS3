#import "NPVideoController.h"
#import <QuartzCore/QuartzCore.h>
#import "NPAPIClient.h"
#import "NPAsyncImageView.h"
#import "NPVideoListCell.h"
#import "NPCommentCell.h"
#import "NPChannelController.h"
#import "NPLoginController.h"

static UIColor *NPVideoRGB(CGFloat r, CGFloat g, CGFloat b) {
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
}

static NSString *NPVideoURL(NSString *videoID) {
    return [NSString stringWithFormat:@"https://www.youtube.com/watch?v=%@", videoID];
}

@interface NPPlaybackViewController : UIViewController {
    MPMoviePlayerController *_player;
    UIButton *_closeButton;
}
- (id)initWithURL:(NSURL *)url;
@end

@implementation NPPlaybackViewController

- (id)initWithURL:(NSURL *)url {
    if ((self = [super init])) {
        _player = [[MPMoviePlayerController alloc] initWithContentURL:url];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    SEL viewSelector = NSSelectorFromString(@"view");
    if ([_player respondsToSelector:viewSelector]) {
        UIView *movieView = (UIView *)[_player performSelector:viewSelector];
        movieView.frame = self.view.bounds;
        movieView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self.view addSubview:movieView];

        _closeButton = [UIButton buttonWithType:UIButtonTypeCustom];
        _closeButton.frame = CGRectMake(10, 24, 62, 32);
        _closeButton.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
        [_closeButton setTitle:@"Done" forState:UIControlStateNormal];
        [_closeButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        _closeButton.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
        [_closeButton addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:_closeButton];
    } else {
        [_player setMovieControlMode:MPMovieControlModeDefault];
    }

    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(moviePlaybackDidFinish:)
        name:MPMoviePlayerPlaybackDidFinishNotification object:_player];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_player play];
}

- (void)closeTapped {
    [_player stop];
    [self dismissModalViewControllerAnimated:YES];
}

- (void)moviePlaybackDidFinish:(NSNotification *)notification {
    (void)notification;
    [self dismissModalViewControllerAnimated:YES];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_player stop];
    [_player release];
    [super dealloc];
}
@end

@implementation NPVideoController

- (id)initWithVideo:(NSDictionary *)video {
    if ((self = [super init])) {
        _video = [video copy];
        _related = [[NSArray alloc] init];
        _comments = [[NSArray alloc] init];
        _pendingQuality = nil;
        _pendingCodec = nil;
        _showComments = NO;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Video";
    self.view.backgroundColor = [UIColor whiteColor];
    self.navigationController.navigationBar.barStyle = UIBarStyleBlack;
    self.navigationController.navigationBar.tintColor = [UIColor blackColor];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor whiteColor];
    _tableView.separatorColor = NPVideoRGB(215, 215, 215);
    _tableView.delegate = self;
    _tableView.dataSource = self;
    [self.view addSubview:_tableView];

    [self buildHeader];
    [self performSelectorInBackground:@selector(loadVideoThread) withObject:nil];
}

- (UIButton *)buttonWithTitle:(NSString *)title frame:(CGRect)frame action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.frame = frame;
    button.backgroundColor = NPVideoRGB(235, 235, 235);
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:NPVideoRGB(45, 45, 45) forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:12.0];
    button.titleLabel.numberOfLines = 2;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)buildHeader {
    CGFloat width = _tableView.bounds.size.width;
    CGFloat previewHeight = width * 0.5625;
    CGFloat height = previewHeight + 252.0;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, height)];
    header.backgroundColor = [UIColor whiteColor];

    NPAsyncImageView *preview = [[NPAsyncImageView alloc] initWithFrame:CGRectMake(0, 0, width, previewHeight)];
    preview.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    preview.contentMode = UIViewContentModeScaleAspectFill;
    preview.clipsToBounds = YES;
    [preview setImageURL:[_video objectForKey:@"thumbnail"]];
    [header addSubview:preview];
    [preview release];

    UIView *shade = [[UIView alloc] initWithFrame:CGRectMake(0, previewHeight - 42, width, 42)];
    shade.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    shade.backgroundColor = [UIColor colorWithWhite:0 alpha:0.36];
    [header addSubview:shade];
    [shade release];

    _playButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _playButton.frame = CGRectMake((width - 72.0) / 2.0, (previewHeight - 72.0) / 2.0, 72.0, 72.0);
    [_playButton setTitle:@"▶" forState:UIControlStateNormal];
    [_playButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _playButton.titleLabel.font = [UIFont boldSystemFontOfSize:45.0];
    _playButton.backgroundColor = [UIColor colorWithWhite:0 alpha:0.38];
    _playButton.layer.cornerRadius = 36.0;
    [_playButton addTarget:self action:@selector(showPlaybackOptions) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:_playButton];

    _titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, previewHeight + 9, width - 24, 42)];
    _titleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _titleLabel.backgroundColor = [UIColor clearColor];
    _titleLabel.textColor = [UIColor blackColor];
    _titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
    _titleLabel.numberOfLines = 2;
    _titleLabel.text = [_video objectForKey:@"title"];
    [header addSubview:_titleLabel];

    _metaLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, previewHeight + 52, width - 24, 18)];
    _metaLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _metaLabel.backgroundColor = [UIColor clearColor];
    _metaLabel.textColor = NPVideoRGB(105, 105, 105);
    _metaLabel.font = [UIFont systemFontOfSize:11.0];
    [header addSubview:_metaLabel];

    UIView *channelRow = [[UIView alloc] initWithFrame:CGRectMake(0, previewHeight + 76, width, 56)];
    channelRow.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    channelRow.backgroundColor = NPVideoRGB(247, 247, 247);
    NPAsyncImageView *channelImage = [[NPAsyncImageView alloc] initWithFrame:CGRectMake(12, 8, 40, 40)];
    channelImage.contentMode = UIViewContentModeScaleAspectFill;
    channelImage.clipsToBounds = YES;
    [channelImage setImageURL:[_video objectForKey:@"channelThumbnail"]];
    [channelRow addSubview:channelImage];
    [channelImage release];

    _channelLabel = [[UILabel alloc] initWithFrame:CGRectMake(62, 8, width - 174, 40)];
    _channelLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _channelLabel.backgroundColor = [UIColor clearColor];
    _channelLabel.textColor = [UIColor blackColor];
    _channelLabel.font = [UIFont boldSystemFontOfSize:13.0];
    _channelLabel.numberOfLines = 2;
    _channelLabel.text = [_video objectForKey:@"channel"];
    [channelRow addSubview:_channelLabel];

    _subscribeButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _subscribeButton.frame = CGRectMake(width - 104, 12, 92, 32);
    _subscribeButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [_subscribeButton setTitle:@"Subscribe" forState:UIControlStateNormal];
    [_subscribeButton addTarget:self action:@selector(subscribeTapped) forControlEvents:UIControlEventTouchUpInside];
    [channelRow addSubview:_subscribeButton];
    [header addSubview:channelRow];
    [channelRow release];

    CGFloat actionY = previewHeight + 139;
    UIButton *like = [self buttonWithTitle:@"Like" frame:CGRectMake(12, actionY, (width - 36) / 4.0, 38) action:@selector(likeTapped)];
    UIImage *likeIcon = [UIImage imageNamed:@"ic_like.png"];
    if (likeIcon != nil) [like setImage:likeIcon forState:UIControlStateNormal];
    [header addSubview:like];

    UIButton *dislike = [self buttonWithTitle:@"Dislike" frame:CGRectMake(18 + (width - 36) / 4.0, actionY, (width - 36) / 4.0, 38) action:@selector(dislikeTapped)];
    UIImage *dislikeIcon = [UIImage imageNamed:@"ic_dislike.png"];
    if (dislikeIcon != nil) [dislike setImage:dislikeIcon forState:UIControlStateNormal];
    [header addSubview:dislike];

    UIButton *share = [self buttonWithTitle:@"Share" frame:CGRectMake(24 + (width - 36) / 2.0, actionY, (width - 36) / 4.0, 38) action:@selector(shareTapped)];
    UIImage *shareIcon = [UIImage imageNamed:@"ic_share.png"];
    if (shareIcon != nil) [share setImage:shareIcon forState:UIControlStateNormal];
    [header addSubview:share];

    UIButton *download = [self buttonWithTitle:@"Download" frame:CGRectMake(30 + 3 * (width - 36) / 4.0, actionY, (width - 36) / 4.0, 38) action:@selector(downloadTapped)];
    [header addSubview:download];

    _playbackLabel = [UIButton buttonWithType:UIButtonTypeCustom];
    _playbackLabel.frame = CGRectMake(12, previewHeight + 183, width - 24, 24);
    _playbackLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _playbackLabel.backgroundColor = [UIColor clearColor];
    [_playbackLabel setTitleColor:NPVideoRGB(85, 85, 85) forState:UIControlStateNormal];
    _playbackLabel.titleLabel.font = [UIFont systemFontOfSize:12.0];
    _playbackLabel.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [_playbackLabel setTitle:@"Playback via loading…  ›" forState:UIControlStateNormal];
    [_playbackLabel addTarget:self action:@selector(showPlaybackOptions) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:_playbackLabel];

    UIView *tabs = [[UIView alloc] initWithFrame:CGRectMake(0, previewHeight + 210, width, 42)];
    tabs.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    tabs.backgroundColor = [UIColor whiteColor];
    UIButton *related = [UIButton buttonWithType:UIButtonTypeCustom];
    related.frame = CGRectMake(0, 0, width / 2.0, 40);
    related.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    related.tag = 0;
    [related setTitle:@"RELATED" forState:UIControlStateNormal];
    related.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
    [related setTitleColor:NPVideoRGB(45, 45, 45) forState:UIControlStateNormal];
    [related addTarget:self action:@selector(segmentTapped:) forControlEvents:UIControlEventTouchUpInside];
    [tabs addSubview:related];

    UIButton *comments = [UIButton buttonWithType:UIButtonTypeCustom];
    comments.frame = CGRectMake(width / 2.0, 0, width / 2.0, 40);
    comments.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleWidth;
    comments.tag = 1;
    [comments setTitle:@"COMMENTS" forState:UIControlStateNormal];
    comments.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
    [comments setTitleColor:NPVideoRGB(45, 45, 45) forState:UIControlStateNormal];
    [comments addTarget:self action:@selector(segmentTapped:) forControlEvents:UIControlEventTouchUpInside];
    [tabs addSubview:comments];

    _relatedUnderline = [[UIView alloc] initWithFrame:CGRectMake(12, 39, width / 2.0 - 12, 3)];
    _relatedUnderline.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _relatedUnderline.backgroundColor = NPVideoRGB(48, 181, 220);
    [tabs addSubview:_relatedUnderline];
    [_relatedUnderline release];

    _commentsUnderline = [[UIView alloc] initWithFrame:CGRectMake(width / 2.0, 39, width / 2.0 - 12, 3)];
    _commentsUnderline.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleWidth;
    _commentsUnderline.backgroundColor = NPVideoRGB(48, 181, 220);
    _commentsUnderline.hidden = YES;
    [tabs addSubview:_commentsUnderline];
    [_commentsUnderline release];

    [header addSubview:tabs];
    [tabs release];

    _tableView.tableHeaderView = header;
    [header release];
    [self updateSegments];
}

- (void)updateSegments {
    _relatedUnderline.hidden = _showComments;
    _commentsUnderline.hidden = !_showComments;
}

- (void)segmentTapped:(UIButton *)sender {
    _showComments = (sender.tag == 1);
    [self updateSegments];
    [_tableView reloadData];
}

- (void)loadVideoThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NPAPIClient *client = [NPAPIClient sharedClient];
    NSDictionary *detail = [client videoDetailsForItem:_video];
    NSArray *related = [detail objectForKey:@"related"];
    if (![related isKindOfClass:[NSArray class]] || [related count] == 0) {
        related = [client relatedVideosForItem:_video detail:NULL];
    }
    NSArray *comments = [client commentsForItem:_video];
    BOOL subscribed = NO;
    if ([client isLoggedIn]) {
        NSArray *channels = [client subscribedChannels];
        NSString *channelID = [detail objectForKey:@"channelID"];
        if ([channelID length] == 0) channelID = [_video objectForKey:@"channelID"];
        NSUInteger i;
        for (i = 0; i < [channels count]; i++) {
            if ([[[channels objectAtIndex:i] objectForKey:@"id"] isEqualToString:channelID]) {
                subscribed = YES;
                break;
            }
        }
    }
    NSDictionary *result = [NSDictionary dictionaryWithObjectsAndKeys:
        (detail == nil ? (id)[NSNull null] : (id)detail), @"detail",
        (related == nil ? [NSArray array] : related), @"related",
        (comments == nil ? [NSArray array] : comments), @"comments",
        [NSNumber numberWithBool:subscribed], @"subscribed", nil];
    [self performSelectorOnMainThread:@selector(installVideoData:) withObject:result waitUntilDone:NO];
    [pool drain];
}

- (void)installVideoData:(NSDictionary *)result {
    id detail = [result objectForKey:@"detail"];
    [_detail release];
    _detail = (detail == [NSNull null] ? nil : [detail retain]);
    [_related release];
    _related = [[result objectForKey:@"related"] copy];
    [_comments release];
    _comments = [[result objectForKey:@"comments"] copy];
    _subscribed = [[result objectForKey:@"subscribed"] boolValue];

    if (_detail != nil) {
        NSString *title = [_detail objectForKey:@"title"];
        if ([title length] > 0) _titleLabel.text = title;
        NSString *views = [_detail objectForKey:@"views"];
        NSString *date = [_detail objectForKey:@"published"];
        NSMutableArray *meta = [NSMutableArray array];
        if ([views length] > 0) [meta addObject:[NSString stringWithFormat:@"%@ views", views]];
        if ([date length] > 0) [meta addObject:date];
        _metaLabel.text = [meta componentsJoinedByString:@"   "];
        _channelLabel.text = [_detail objectForKey:@"author"];
        NSString *quality = [[NPAPIClient sharedClient] preferredQuality];
        NSString *provider = [_detail objectForKey:@"provider"];
        NSString *instance = [_detail objectForKey:@"instance"];
        NSString *host = [[NSURL URLWithString:instance] host];
        [_playbackLabel setTitle:[NSString stringWithFormat:@"Playback via %@  ›", (host == nil ? (provider == nil ? @"API" : provider) : host)] forState:UIControlStateNormal];
        [_subscribeButton setTitle:(_subscribed ? @"Subscribed" : @"Subscribe") forState:UIControlStateNormal];
        (void)quality;
    }
    _loading = NO;
    [_tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return (_showComments ? [_comments count] : [_related count]);
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (_showComments) {
        NSDictionary *comment = [_comments objectAtIndex:indexPath.row];
        return [NPCommentCell heightForWidth:tableView.bounds.size.width text:[comment objectForKey:@"text"]];
    }
    return [NPVideoListCell heightForWidth:tableView.bounds.size.width];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (_showComments) {
        static NSString *commentReuse = @"NPCommentCell";
        NPCommentCell *cell = (NPCommentCell *)[tableView dequeueReusableCellWithIdentifier:commentReuse];
        if (cell == nil) cell = [[[NPCommentCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:commentReuse] autorelease];
        [cell setComment:[_comments objectAtIndex:indexPath.row]];
        return cell;
    }
    static NSString *videoReuse = @"NPRelatedCell";
    NPVideoListCell *cell = (NPVideoListCell *)[tableView dequeueReusableCellWithIdentifier:videoReuse];
    if (cell == nil) cell = [[[NPVideoListCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:videoReuse] autorelease];
    [cell setVideo:[_related objectAtIndex:indexPath.row]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_showComments) return;
    NPVideoController *next = [[NPVideoController alloc] initWithVideo:[_related objectAtIndex:indexPath.row]];
    [self.navigationController pushViewController:next animated:YES];
    [next release];
}

- (NSDictionary *)mergedVideo {
    NSMutableDictionary *item = [NSMutableDictionary dictionaryWithDictionary:_video];
    if (_detail != nil) [item addEntriesFromDictionary:_detail];
    if ([item objectForKey:@"id"] == nil) [item setObject:@"" forKey:@"id"];
    return item;
}

- (void)showPlaybackOptions {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Select playback quality"
        delegate:self cancelButtonTitle:@"Cancel" destructiveButtonTitle:nil
        otherButtonTitles:@"360p", @"480p", @"720p", @"1080p", @"MPEG-4 (legacy)", @"H.263 (3GP)", nil];
    [sheet showInView:self.view];
    [sheet release];
}

- (void)resolveStreamThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSString *url = [[NPAPIClient sharedClient] streamURLForItem:[self mergedVideo]
        quality:_pendingQuality codec:_pendingCodec];
    NSString *safe = [url copy];
    [self performSelectorOnMainThread:@selector(playResolvedURL:) withObject:safe waitUntilDone:NO];
    [safe release];
    [pool drain];
}

- (void)playResolvedURL:(NSString *)url {
    [_playButton setTitle:@"▶" forState:UIControlStateNormal];
    if ([url length] == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Playback failed"
            message:@"No configured API instance could resolve a compatible stream. Update instances in Settings and try another quality."
            delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show]; [alert release];
        return;
    }
    NSURL *movieURL = [NSURL URLWithString:url];
    if (movieURL == nil) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Playback failed"
            message:@"The API returned an invalid video URL."
            delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show]; [alert release];
        return;
    }

    [_playbackController release];
    _playbackController = nil;
    [_movieController stop];
    [_movieController release];
    _movieController = [[MPMoviePlayerController alloc] initWithContentURL:movieURL];

    /*
     * iPhone OS 3.0/3.1 only supports the original full-screen player.
     * Its -play method presents the system movie UI itself. The embedded
     * player view and UIViewController presentation API arrived in 3.2.
     */
    SEL fullscreenSelector = NSSelectorFromString(@"setFullscreen:animated:");
    if (![_movieController respondsToSelector:fullscreenSelector]) {
        [_movieController setMovieControlMode:MPMovieControlModeDefault];
        [_movieController play];
        return;
    }

    [_movieController release];
    _movieController = nil;
    _playbackController = [[NPPlaybackViewController alloc] initWithURL:movieURL];
    _playbackController.modalTransitionStyle = UIModalTransitionStyleCoverVertical;
    [self presentModalViewController:_playbackController animated:YES];
}

- (void)openChannel {
    NSString *channelID = [_detail objectForKey:@"channelID"];
    if ([channelID length] == 0) channelID = [_video objectForKey:@"channelID"];
    if ([channelID length] == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Channel unavailable"
            message:@"This API did not return a channel ID." delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show]; [alert release]; return;
    }
    NPChannelController *channel = [[NPChannelController alloc] initWithChannelID:channelID
        provider:[_detail objectForKey:@"provider"] instance:[_detail objectForKey:@"instance"]];
    [self.navigationController pushViewController:channel animated:YES];
    [channel release];
}

- (void)subscribeTapped {
    if (![[NPAPIClient sharedClient] isLoggedIn]) {
        NPLoginController *login = [[NPLoginController alloc] init];
        [self.navigationController pushViewController:login animated:YES];
        [login release];
        return;
    }
    NSString *channelID = [_detail objectForKey:@"channelID"];
    if ([channelID length] == 0) channelID = [_video objectForKey:@"channelID"];
    if ([channelID length] == 0) return;
    BOOL target = !_subscribed;
    _subscribeButton.enabled = NO;
    [self performSelectorInBackground:@selector(subscriptionThread:) withObject:
        [NSDictionary dictionaryWithObjectsAndKeys:channelID, @"id", [NSNumber numberWithBool:target], @"target", nil]];
}

- (void)subscriptionThread:(NSDictionary *)args {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    BOOL target = [[args objectForKey:@"target"] boolValue];
    BOOL success = [[NPAPIClient sharedClient] setSubscribed:target channelID:[args objectForKey:@"id"]];
    [self performSelectorOnMainThread:@selector(subscriptionFinished:) withObject:[NSNumber numberWithBool:success] waitUntilDone:NO];
    [pool drain];
}

- (void)subscriptionFinished:(NSNumber *)success {
    _subscribeButton.enabled = YES;
    if ([success boolValue]) {
        _subscribed = !_subscribed;
        [_subscribeButton setTitle:(_subscribed ? @"Subscribed" : @"Subscribe") forState:UIControlStateNormal];
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Subscription failed"
            message:@"The selected yt2009 server could not update your subscription."
            delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show]; [alert release];
    }
}

- (void)likeTapped {
    [self rateVideo:1];
}

- (void)dislikeTapped {
    [self rateVideo:-1];
}

- (void)rateVideo:(NSInteger)rating {
    if (![[NPAPIClient sharedClient] isLoggedIn]) {
        NPLoginController *login = [[NPLoginController alloc] init];
        [self.navigationController pushViewController:login animated:YES];
        [login release];
        return;
    }
    [self performSelectorInBackground:@selector(rateThread:) withObject:[NSNumber numberWithInteger:rating]];
}

- (void)rateThread:(NSNumber *)rating {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    BOOL success = [[NPAPIClient sharedClient] rateVideo:[_video objectForKey:@"id"] rating:[rating integerValue]];
    [self performSelectorOnMainThread:@selector(rateFinished:) withObject:[NSNumber numberWithBool:success] waitUntilDone:NO];
    [pool drain];
}

- (void)rateFinished:(NSNumber *)success {
    if (![success boolValue]) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Rating failed"
            message:@"The server could not submit your rating." delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show]; [alert release];
    }
}

- (void)shareTapped {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Share video"
        delegate:self cancelButtonTitle:@"Cancel" destructiveButtonTitle:nil
        otherButtonTitles:@"Copy link", @"Open in Safari", nil];
    sheet.tag = 2;
    [sheet showInView:self.view];
    [sheet release];
}

- (void)downloadTapped {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Download quality"
        delegate:self cancelButtonTitle:@"Cancel" destructiveButtonTitle:nil
        otherButtonTitles:@"360p", @"480p", @"720p", @"1080p", nil];
    sheet.tag = 3;
    [sheet showInView:self.view];
    [sheet release];
}

- (void)beginDownloadWithQuality:(NSString *)quality {
    [_pendingQuality release];
    [_pendingCodec release];
    _pendingQuality = [quality copy];
    _pendingCodec = [@"" copy];
    _downloadStarted = YES;
    [_playbackLabel setTitle:@"Resolving download URL…" forState:UIControlStateNormal];
    [self performSelectorInBackground:@selector(resolveDownloadThread) withObject:nil];
}

- (void)resolveDownloadThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSString *url = [[NPAPIClient sharedClient] streamURLForItem:[self mergedVideo]
        quality:_pendingQuality codec:_pendingCodec];
    [self performSelectorOnMainThread:@selector(beginFileDownload:) withObject:url waitUntilDone:NO];
    [pool drain];
}

- (void)beginFileDownload:(NSString *)url {
    if ([url length] == 0) {
        _downloadStarted = NO;
        [_playbackLabel setTitle:@"Could not resolve a download URL." forState:UIControlStateNormal];
        return;
    }
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *documents = [paths count] > 0 ? [paths objectAtIndex:0] : NSTemporaryDirectory();
    NSString *videoID = [_video objectForKey:@"id"];
    NSString *filename = [NSString stringWithFormat:@"notPipe-%@.mp4", videoID];
    [_downloadPath release];
    _downloadPath = [[documents stringByAppendingPathComponent:filename] copy];
    [[NSFileManager defaultManager] removeItemAtPath:_downloadPath error:NULL];
    NSURL *target = [NSURL URLWithString:url];
    if (target == nil) {
        _downloadStarted = NO;
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:target
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:60.0];
    [request setValue:@"notPipe-iOS/0.2 (iPhone OS 3)" forHTTPHeaderField:@"User-Agent"];
    [_downloadConnection cancel];
    [_downloadConnection release];
    _downloadConnection = [[NSURLConnection alloc] initWithRequest:request delegate:self startImmediately:YES];
    [_playbackLabel setTitle:@"Downloading video…" forState:UIControlStateNormal];
}

- (void)connection:(NSURLConnection *)connection didReceiveResponse:(NSURLResponse *)response {
    if (connection != _downloadConnection) return;
    if ([response isKindOfClass:[NSHTTPURLResponse class]]) {
        NSInteger status = [(NSHTTPURLResponse *)response statusCode];
        if (status < 200 || status >= 300) {
            [connection cancel];
            [self connection:connection didFailWithError:[NSError errorWithDomain:@"notPipe" code:status userInfo:nil]];
            return;
        }
    }
    [[NSFileManager defaultManager] createFileAtPath:_downloadPath contents:nil attributes:nil];
    [_downloadFileHandle closeFile];
    [_downloadFileHandle release];
    _downloadFileHandle = [[NSFileHandle fileHandleForWritingAtPath:_downloadPath] retain];
}

- (void)connection:(NSURLConnection *)connection didReceiveData:(NSData *)data {
    if (connection != _downloadConnection) return;
    if (_downloadFileHandle != nil) [_downloadFileHandle writeData:data];
}

- (void)connectionDidFinishLoading:(NSURLConnection *)connection {
    if (connection != _downloadConnection) return;
    [_downloadFileHandle closeFile];
    [_downloadFileHandle release];
    _downloadFileHandle = nil;
    _downloadStarted = NO;
    [_playbackLabel setTitle:@"Download complete — saved in Documents." forState:UIControlStateNormal];
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Download complete"
        message:_downloadPath delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
    [alert show];
    [alert release];
    [_downloadConnection release];
    _downloadConnection = nil;
}

- (void)connection:(NSURLConnection *)connection didFailWithError:(NSError *)error {
    if (connection != _downloadConnection) return;
    [_downloadFileHandle closeFile];
    [_downloadFileHandle release];
    _downloadFileHandle = nil;
    [[NSFileManager defaultManager] removeItemAtPath:_downloadPath error:NULL];
    _downloadStarted = NO;
    [_playbackLabel setTitle:@"Download failed." forState:UIControlStateNormal];
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Download failed"
        message:[error localizedDescription] delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
    [alert show];
    [alert release];
    [_downloadConnection release];
    _downloadConnection = nil;
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (actionSheet.tag == 2) {
        if (buttonIndex == 0) {
            UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
            [pasteboard setString:NPVideoURL([_video objectForKey:@"id"])];
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Copied"
                message:@"Video link copied to clipboard." delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
            [alert show]; [alert release];
        } else if (buttonIndex == 1) {
            [[UIApplication sharedApplication] openURL:[NSURL URLWithString:NPVideoURL([_video objectForKey:@"id"])]];
        }
        return;
    }
    if (actionSheet.tag == 3) {
        if (buttonIndex >= 0 && buttonIndex < 4) {
            NSArray *qualities = [NSArray arrayWithObjects:@"360", @"480", @"720", @"1080", nil];
            [self beginDownloadWithQuality:[qualities objectAtIndex:buttonIndex]];
        }
        return;
    }
    if (buttonIndex >= 0 && buttonIndex < 4) {
        NSArray *qualities = [NSArray arrayWithObjects:@"360", @"480", @"720", @"1080", nil];
        [self startPlaybackWithQuality:[qualities objectAtIndex:buttonIndex] codec:@""];
    } else if (buttonIndex == 4) {
        [self startPlaybackWithQuality:@"360" codec:@"mpeg4"];
    } else if (buttonIndex == 5) {
        [self startPlaybackWithQuality:@"360" codec:@"h263"];
    }
}

- (void)startPlaybackWithQuality:(NSString *)quality codec:(NSString *)codec {
    [_pendingQuality release];
    [_pendingCodec release];
    _pendingQuality = [quality copy];
    _pendingCodec = [codec copy];
    if ([codec length] == 0) [[NPAPIClient sharedClient] setPreferredQuality:quality];
    [_playButton setTitle:@"…" forState:UIControlStateNormal];
    [self performSelectorInBackground:@selector(resolveStreamThread) withObject:nil];
}

- (void)dealloc {
    [_playbackController release];
    [_movieController stop];
    [_movieController release];
    [_downloadConnection cancel];
    [_downloadConnection release];
    [_downloadFileHandle closeFile];
    [_downloadFileHandle release];
    [_downloadPath release];
    [_video release];
    [_detail release];
    [_related release];
    [_comments release];
    [_titleLabel release];
    [_metaLabel release];
    [_channelLabel release];
    [_pendingQuality release];
    [_pendingCodec release];
    [_tableView release];
    [super dealloc];
}
@end
