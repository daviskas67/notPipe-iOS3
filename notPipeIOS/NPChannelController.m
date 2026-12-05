#import "NPChannelController.h"
#import <QuartzCore/QuartzCore.h>
#import "NPAPIClient.h"
#import "NPAsyncImageView.h"
#import "NPVideoListCell.h"
#import "NPVideoController.h"

static UIColor *NPChannelRGB(CGFloat r, CGFloat g, CGFloat b) {
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
}

@implementation NPChannelController

- (id)initWithChannelID:(NSString *)channelID provider:(NSString *)provider instance:(NSString *)instance {
    if ((self = [super init])) {
        _channelID = [channelID copy];
        _provider = [provider copy];
        _instance = [instance copy];
        _videos = [[NSArray alloc] init];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Channel";
    self.view.backgroundColor = [UIColor whiteColor];
    self.navigationController.navigationBar.barStyle = UIBarStyleBlack;
    self.navigationController.navigationBar.tintColor = [UIColor blackColor];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor whiteColor];
    _tableView.separatorColor = NPChannelRGB(215, 215, 215);
    _tableView.delegate = self;
    _tableView.dataSource = self;
    [self.view addSubview:_tableView];

    _activity = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _activity.center = CGPointMake(self.view.bounds.size.width / 2.0, 40.0);
    _activity.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [_activity startAnimating];
    [self.view addSubview:_activity];

    [self performSelectorInBackground:@selector(loadChannelThread) withObject:nil];
}

- (void)loadChannelThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NPAPIClient *client = [NPAPIClient sharedClient];
    NSDictionary *channel = [client channelDetailsForID:_channelID provider:_provider instance:_instance];
    NSArray *videos = [channel objectForKey:@"videos"];
    if ([videos count] == 0) videos = [client channelVideosForID:_channelID provider:_provider instance:_instance sort:_sort];
    NSDictionary *result = [NSDictionary dictionaryWithObjectsAndKeys:
        (channel == nil ? (id)[NSNull null] : (id)channel), @"channel",
        (videos == nil ? [NSArray array] : videos), @"videos", nil];
    [self performSelectorOnMainThread:@selector(installChannel:) withObject:result waitUntilDone:NO];
    [pool drain];
}

- (void)installChannel:(NSDictionary *)result {
    [_activity stopAnimating];
    _activity.hidden = YES;
    id channel = [result objectForKey:@"channel"];
    [_channel release];
    _channel = (channel == [NSNull null] ? nil : [channel retain]);
    [_videos release];
    _videos = [[result objectForKey:@"videos"] copy];
    if (_channel != nil) {
        self.title = [_channel objectForKey:@"title"];
        [self buildHeader];
    }
    [_tableView reloadData];
}

- (void)buildHeader {
    CGFloat width = _tableView.bounds.size.width;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 188)];
    header.backgroundColor = [UIColor whiteColor];

    NPAsyncImageView *banner = [[NPAsyncImageView alloc] initWithFrame:CGRectMake(0, 0, width, 86)];
    banner.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    banner.contentMode = UIViewContentModeScaleAspectFill;
    banner.clipsToBounds = YES;
    [banner setImageURL:[_channel objectForKey:@"banner"]];
    [header addSubview:banner];
    [banner release];

    NPAsyncImageView *avatar = [[NPAsyncImageView alloc] initWithFrame:CGRectMake(14, 58, 60, 60)];
    avatar.contentMode = UIViewContentModeScaleAspectFill;
    avatar.clipsToBounds = YES;
    avatar.layer.borderWidth = 2.0;
    avatar.layer.borderColor = [[UIColor colorWithWhite:0.86 alpha:1.0] CGColor];
    [avatar setImageURL:[_channel objectForKey:@"thumbnail"]];
    [header addSubview:avatar];
    [avatar release];

    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(84, 92, width - 98, 25)];
    name.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    name.backgroundColor = [UIColor clearColor];
    name.textColor = [UIColor blackColor];
    name.font = [UIFont boldSystemFontOfSize:17.0];
    name.text = [_channel objectForKey:@"title"];
    [header addSubview:name];
    [name release];

    UILabel *subscribers = [[UILabel alloc] initWithFrame:CGRectMake(84, 118, width - 98, 18)];
    subscribers.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    subscribers.backgroundColor = [UIColor clearColor];
    subscribers.textColor = NPChannelRGB(105, 105, 105);
    subscribers.font = [UIFont systemFontOfSize:12.0];
    NSString *count = [_channel objectForKey:@"subscribers"];
    subscribers.text = ([count length] > 0 ? [NSString stringWithFormat:@"%@ subscribers", count] : @"");
    [header addSubview:subscribers];
    [subscribers release];

    UILabel *description = [[UILabel alloc] initWithFrame:CGRectMake(14, 145, width - 28, 38)];
    description.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    description.backgroundColor = [UIColor clearColor];
    description.textColor = NPChannelRGB(85, 85, 85);
    description.font = [UIFont systemFontOfSize:11.0];
    description.numberOfLines = 2;
    description.text = [_channel objectForKey:@"description"];
    [header addSubview:description];
    [description release];

    _tableView.tableHeaderView = header;
    [header release];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return [_videos count];
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)indexPath;
    return [NPVideoListCell heightForWidth:tableView.bounds.size.width];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *reuse = @"NPChannelVideoCell";
    NPVideoListCell *cell = (NPVideoListCell *)[tableView dequeueReusableCellWithIdentifier:reuse];
    if (cell == nil) cell = [[[NPVideoListCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:reuse] autorelease];
    [cell setVideo:[_videos objectAtIndex:indexPath.row]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NPVideoController *video = [[NPVideoController alloc] initWithVideo:[_videos objectAtIndex:indexPath.row]];
    [self.navigationController pushViewController:video animated:YES];
    [video release];
}

- (void)dealloc {
    [_channelID release];
    [_provider release];
    [_instance release];
    [_channel release];
    [_videos release];
    [_tableView release];
    [_activity release];
    [super dealloc];
}
@end
