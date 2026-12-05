#import "NPVideoController.h"
#import "NPAPIClient.h"
#import "NPHomeController.h"

static NSString *NPVideoString(id value) {
    if (value == nil || value == [NSNull null]) return nil;
    if ([value isKindOfClass:[NSString class]]) return value;
    if ([value respondsToSelector:@selector(stringValue)]) return [value stringValue];
    return nil;
}

@implementation NPVideoController

- (id)initWithVideo:(NSDictionary *)video {
    if ((self = [super init])) {
        _video = [video copy];
        _related = [[NSArray alloc] init];
        _comments = [[NSArray alloc] init];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Video";
    self.view.backgroundColor = [UIColor whiteColor];

    _headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 152)];
    _titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(10, 8, 300, 46)];
    _titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
    _titleLabel.numberOfLines = 2;
    _titleLabel.backgroundColor = [UIColor clearColor];
    _titleLabel.text = [_video objectForKey:@"title"];
    [_headerView addSubview:_titleLabel];

    _metaLabel = [[UILabel alloc] initWithFrame:CGRectMake(10, 54, 300, 24)];
    _metaLabel.font = [UIFont systemFontOfSize:12.0];
    _metaLabel.textColor = [UIColor darkGrayColor];
    _metaLabel.backgroundColor = [UIColor clearColor];
    _metaLabel.text = [NSString stringWithFormat:@"%@ · %@",
        [_video objectForKey:@"channel"], [_video objectForKey:@"duration"]];
    [_headerView addSubview:_metaLabel];

    _playButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _playButton.frame = CGRectMake(10, 82, 145, 34);
    [_playButton setTitle:@"Play video" forState:UIControlStateNormal];
    [_playButton addTarget:self action:@selector(showPlaybackOptions) forControlEvents:UIControlEventTouchUpInside];
    [_headerView addSubview:_playButton];

    _channelButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _channelButton.frame = CGRectMake(165, 82, 145, 34);
    [_channelButton setTitle:@"Open channel" forState:UIControlStateNormal];
    [_channelButton addTarget:self action:@selector(openChannel) forControlEvents:UIControlEventTouchUpInside];
    [_headerView addSubview:_channelButton];

    _segments = [[UISegmentedControl alloc] initWithItems:[NSArray arrayWithObjects:@"Related", @"Comments", nil]];
    _segments.frame = CGRectMake(10, 120, 300, 28);
    _segments.selectedSegmentIndex = 0;
    [_segments addTarget:self action:@selector(segmentChanged:) forControlEvents:UIControlEventValueChanged];
    [_headerView addSubview:_segments];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.delegate = self;
    _tableView.dataSource = self;
    _tableView.tableHeaderView = _headerView;
    [self.view addSubview:_tableView];

    [self loadVideoData];
}

- (void)loadVideoData {
    if (_loading) return;
    _loading = YES;
    [_playButton setTitle:@"Loading…" forState:UIControlStateNormal];
    [self performSelectorInBackground:@selector(loadVideoThread) withObject:nil];
}

- (void)loadVideoThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSDictionary *detail = nil;
    NSArray *related = [[NPAPIClient sharedClient] relatedVideosForItem:_video detail:&detail];
    NSArray *comments = [[NPAPIClient sharedClient] commentsForItem:_video];
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    [result setObject:(detail == nil ? (id)[NSNull null] : (id)detail) forKey:@"detail"];
    [result setObject:(related == nil ? (id)[NSArray array] : (id)related) forKey:@"related"];
    [result setObject:(comments == nil ? (id)[NSArray array] : (id)comments) forKey:@"comments"];
    NSDictionary *safe = [result copy];
    [self performSelectorOnMainThread:@selector(installVideoData:) withObject:safe waitUntilDone:NO];
    [safe release];
    [pool drain];
}

- (void)installVideoData:(NSDictionary *)data {
    [_detail release];
    id detail = [data objectForKey:@"detail"];
    _detail = (detail == [NSNull null] ? nil : [detail retain]);
    [_related release]; _related = [[data objectForKey:@"related"] copy];
    [_comments release]; _comments = [[data objectForKey:@"comments"] copy];
    _loading = NO;
    [_playButton setTitle:@"Play video" forState:UIControlStateNormal];
    NSString *channel = NPVideoString([_detail objectForKey:@"author"]);
    if ([channel length] == 0) channel = [_video objectForKey:@"channel"];
    NSString *duration = NPVideoString([_detail objectForKey:@"lengthSeconds"]);
    if ([duration length] == 0) duration = [_video objectForKey:@"duration"];
    _metaLabel.text = [NSString stringWithFormat:@"%@ · %@", (channel == nil ? @"" : channel), (duration == nil ? @"" : duration)];
    [_tableView reloadData];
}

- (void)segmentChanged:(id)sender {
    (void)sender;
    _showComments = (_segments.selectedSegmentIndex == 1);
    [_tableView reloadData];
}

- (NSArray *)activeItems {
    return (_showComments ? _comments : _related);
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return [[self activeItems] count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *reuse = @"NPVideoDetailCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuse];
    if (cell == nil) cell = [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuse] autorelease];
    NSDictionary *item = [[self activeItems] objectAtIndex:indexPath.row];
    if (_showComments) {
        cell.textLabel.text = [item objectForKey:@"author"];
        cell.detailTextLabel.text = [item objectForKey:@"text"];
        cell.detailTextLabel.numberOfLines = 4;
        cell.accessoryType = UITableViewCellAccessoryNone;
    } else {
        cell.textLabel.text = [item objectForKey:@"title"];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@",
            [item objectForKey:@"channel"], [item objectForKey:@"duration"]];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    cell.textLabel.font = [UIFont boldSystemFontOfSize:13.0];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:11.0];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_showComments) return;
    NSDictionary *item = [[self activeItems] objectAtIndex:indexPath.row];
    NPVideoController *next = [[NPVideoController alloc] initWithVideo:item];
    [self.navigationController pushViewController:next animated:YES];
    [next release];
}

- (void)openChannel {
    NSString *channelID = [_video objectForKey:@"channelID"];
    if ([channelID length] == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Channel unavailable"
            message:@"This API did not return a channel ID." delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show]; [alert release]; return;
    }
    [self performSelectorInBackground:@selector(loadChannelThread) withObject:nil];
}

- (void)loadChannelThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSArray *videos = [[NPAPIClient sharedClient] channelVideosForID:[_video objectForKey:@"channelID"]
        provider:[_video objectForKey:@"provider"] instance:[_video objectForKey:@"instance"]];
    NSArray *safe = [videos copy];
    [self performSelectorOnMainThread:@selector(showChannelVideos:) withObject:safe waitUntilDone:NO];
    [safe release];
    [pool drain];
}

- (void)showChannelVideos:(NSArray *)videos {
    NSString *name = [_video objectForKey:@"channel"];
    NPHomeController *channel = [[NPHomeController alloc] initWithItems:videos title:( [name length] ? name : @"Channel" )];
    [self.navigationController pushViewController:channel animated:YES];
    [channel release];
}

- (void)showPlaybackOptions {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Select playback quality"
        delegate:self cancelButtonTitle:@"Cancel" destructiveButtonTitle:nil
        otherButtonTitles:@"360p", @"480p", @"720p", @"1080p", @"MPEG-4 (legacy)", @"H.263 (3GP)", nil];
    [sheet showInView:self.view];
    [sheet release];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    (void)actionSheet;
    if (buttonIndex < 0 || buttonIndex > 5) return;
    NSArray *qualities = [NSArray arrayWithObjects:@"360", @"480", @"720", @"1080", nil];
    [_pendingQuality release]; _pendingQuality = [[NSString alloc] initWithString:(buttonIndex < 4 ? [qualities objectAtIndex:buttonIndex] : @"360")];
    [_pendingCodec release]; _pendingCodec = [[NSString alloc] initWithString:(buttonIndex == 4 ? @"mpeg4" : (buttonIndex == 5 ? @"h263" : @""))];
    [_playButton setTitle:@"Resolving stream…" forState:UIControlStateNormal];
    [self performSelectorInBackground:@selector(resolveStreamThread) withObject:nil];
}

- (void)resolveStreamThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSString *url = [[NPAPIClient sharedClient] streamURLForItem:_video quality:_pendingQuality codec:_pendingCodec];
    NSString *safe = [url copy];
    [self performSelectorOnMainThread:@selector(playResolvedURL:) withObject:safe waitUntilDone:NO];
    [safe release];
    [pool drain];
}

- (void)playResolvedURL:(NSString *)url {
    [_playButton setTitle:@"Play video" forState:UIControlStateNormal];
    if ([url length] == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Playback failed"
            message:@"No configured API server returned a compatible video stream."
            delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show]; [alert release]; return;
    }
    [_movieController release];
    _movieController = [[MPMoviePlayerController alloc] initWithContentURL:[NSURL URLWithString:url]];
    /* On iPhone OS 3.1 and earlier, play opens the native full-screen player. */
    [_movieController play];
}

- (void)dealloc {
    if (_movieController != nil) [_movieController stop];
    [_movieController release];
    [_video release]; [_detail release]; [_related release]; [_comments release];
    [_tableView release]; [_headerView release]; [_titleLabel release]; [_metaLabel release];
    [_segments release]; [_pendingQuality release]; [_pendingCodec release];
    [super dealloc];
}
@end
