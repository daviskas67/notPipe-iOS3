#import "NPHomeController.h"
#import <QuartzCore/QuartzCore.h>
#import "NPAPIClient.h"
#import "NPVideoController.h"
#import "NPSettingsController.h"
#import "NPLoginController.h"
#import "NPChannelController.h"
#import "NPVideoListCell.h"
#import "NPAsyncImageView.h"

static UIColor *NPHomeRGB(CGFloat r, CGFloat g, CGFloat b) {
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
}

static NSString *NPHomeVideoID(NSString *text) {
    NSRange range = [text rangeOfString:@"v="];
    if (range.location != NSNotFound) {
        NSString *part = [text substringFromIndex:range.location + 2];
        NSRange cut = [part rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"&#"]];
        if (cut.location != NSNotFound) part = [part substringToIndex:cut.location];
        return part;
    }
    range = [text rangeOfString:@"youtu.be/"];
    if (range.location != NSNotFound) {
        NSString *part = [text substringFromIndex:range.location + 9];
        NSRange cut = [part rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"?&#/"]];
        if (cut.location != NSNotFound) part = [part substringToIndex:cut.location];
        return part;
    }
    return nil;
}

@implementation NPHomeController

- (id)init {
    if ((self = [super init])) {
        _items = [[NSMutableArray alloc] init];
        _tabIndex = 0;
    }
    return self;
}

- (UIView *)titleView {
    UIView *view = [[[UIView alloc] initWithFrame:CGRectMake(0, 0, 150, 32)] autorelease];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"ic_actionbar.png"]];
    icon.frame = CGRectMake(0, 3, 25, 25);
    icon.contentMode = UIViewContentModeScaleAspectFit;
    [view addSubview:icon];
    [icon release];
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(32, 0, 112, 31)];
    label.backgroundColor = [UIColor clearColor];
    label.textColor = [UIColor whiteColor];
    label.font = [UIFont systemFontOfSize:20.0];
    label.text = @"notPipe";
    [view addSubview:label];
    [label release];
    return view;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    self.navigationController.navigationBar.barStyle = UIBarStyleBlack;
    self.navigationController.navigationBar.tintColor = [UIColor blackColor];
    self.navigationItem.titleView = [self titleView];
    self.navigationItem.rightBarButtonItem = [[[UIBarButtonItem alloc]
        initWithTitle:@"Settings" style:UIBarButtonItemStylePlain target:self action:@selector(openSettings)] autorelease];

    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 44.0, width, height - 44.0) style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor whiteColor];
    _tableView.separatorColor = NPHomeRGB(215, 215, 215);
    _tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    _tableView.delegate = self;
    _tableView.dataSource = self;
    [self.view addSubview:_tableView];

    _messageLabel = [[UILabel alloc] initWithFrame:CGRectMake(18, height * 0.34, width - 36, 76)];
    _messageLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _messageLabel.backgroundColor = [UIColor clearColor];
    _messageLabel.textColor = NPHomeRGB(85, 85, 85);
    _messageLabel.font = [UIFont systemFontOfSize:15.0];
    _messageLabel.textAlignment = UITextAlignmentCenter;
    _messageLabel.numberOfLines = 3;
    _messageLabel.hidden = YES;
    [self.view addSubview:_messageLabel];

    _activity = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
    _activity.frame = CGRectMake((width - 32.0) / 2.0, height * 0.28, 32, 32);
    _activity.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _activity.hidden = YES;
    [self.view addSubview:_activity];

    [self buildSearchHeader];
    [self buildBottomBar];
    [self loadTab:0 force:YES];
}

- (void)buildSearchHeader {
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 56)];
    header.backgroundColor = [UIColor whiteColor];
    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 54, header.bounds.size.width, 2)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = NPHomeRGB(210, 210, 210);
    [header addSubview:line];
    [line release];

    _searchField = [[UITextField alloc] initWithFrame:CGRectMake(12, 8, header.bounds.size.width - 86, 38)];
    _searchField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchField.borderStyle = UITextBorderStyleRoundedRect;
    _searchField.backgroundColor = [UIColor whiteColor];
    _searchField.textColor = [UIColor blackColor];
    _searchField.font = [UIFont systemFontOfSize:16.0];
    _searchField.placeholder = @"Search";
    _searchField.autocorrectionType = UITextAutocorrectionTypeNo;
    _searchField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _searchField.returnKeyType = UIReturnKeySearch;
    _searchField.delegate = self;
    [header addSubview:_searchField];

    UIButton *search = [UIButton buttonWithType:UIButtonTypeCustom];
    search.frame = CGRectMake(header.bounds.size.width - 66, 8, 54, 38);
    search.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [search setTitle:@"⌕" forState:UIControlStateNormal];
    [search setTitleColor:NPHomeRGB(45, 45, 45) forState:UIControlStateNormal];
    search.titleLabel.font = [UIFont boldSystemFontOfSize:26.0];
    search.backgroundColor = NPHomeRGB(230, 230, 230);
    search.layer.cornerRadius = 2.0;
    [search addTarget:self action:@selector(searchTapped) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:search];

    [_searchHeader release];
    _searchHeader = [header retain];
    _tableView.tableHeaderView = header;
    [header release];
}

- (void)buildBottomBar {
    CGFloat width = self.view.bounds.size.width;
    _bottomBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 44)];
    _bottomBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _bottomBar.backgroundColor = NPHomeRGB(55, 55, 55);
    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 43, width, 1)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = NPHomeRGB(35, 35, 35);
    [_bottomBar addSubview:line];
    [line release];

    NSArray *titles = [NSArray arrayWithObjects:@"Home", @"Subscriptions", @"You", nil];
    NSArray *icons = [NSArray arrayWithObjects:@"ic_home.png", @"ic_subscriptions.png", @"ic_user.png", nil];
    NSInteger i;
    for (i = 0; i < 3; i++) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.frame = CGRectMake(width * i / 3.0, 0, width / 3.0, 43);
        button.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        button.tag = i;
        UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage imageNamed:[icons objectAtIndex:i]]];
        icon.frame = CGRectMake((width / 3.0 - 22.0) / 2.0, 2, 22, 22);
        icon.contentMode = UIViewContentModeScaleAspectFit;
        [button addSubview:icon];
        [icon release];
        UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(0, 24, width / 3.0, 17)];
        label.backgroundColor = [UIColor clearColor];
        label.textAlignment = UITextAlignmentCenter;
        label.text = [titles objectAtIndex:i];
        label.font = [UIFont systemFontOfSize:11.0];
        label.textColor = [UIColor whiteColor];
        label.tag = 900;
        [button addSubview:label];
        [label release];
        [button addTarget:self action:@selector(tabTapped:) forControlEvents:UIControlEventTouchUpInside];
        [_bottomBar addSubview:button];
    }
    [self.view addSubview:_bottomBar];
}

- (void)updateBottomBar {
    NSEnumerator *enumerator = [_bottomBar.subviews objectEnumerator];
    UIView *view;
    while ((view = [enumerator nextObject]) != nil) {
        if (![view isKindOfClass:[UIButton class]]) continue;
        UILabel *label = (UILabel *)[view viewWithTag:900];
        label.textColor = [UIColor whiteColor];
        UIView *marker = (UIView *)[view viewWithTag:901];
        [marker removeFromSuperview];
        if (view.tag == _tabIndex) {
            marker = [[UIView alloc] initWithFrame:CGRectMake(0, 41, view.bounds.size.width, 2)];
            marker.autoresizingMask = UIViewAutoresizingFlexibleWidth;
            marker.backgroundColor = NPHomeRGB(50, 184, 224);
            marker.tag = 901;
            [view addSubview:marker];
            [marker release];
        }
    }
}

- (void)tabTapped:(UIButton *)sender {
    if (sender.tag < 0 || sender.tag > 2 || sender.tag == _tabIndex) return;
    [self loadTab:sender.tag force:YES];
}

- (void)showLoading:(NSString *)message {
    _messageLabel.hidden = YES;
    _activity.hidden = NO;
    [_activity startAnimating];
    _busy = YES;
    if ([message length] > 0) self.title = message;
}

- (void)showMessage:(NSString *)message {
    [_activity stopAnimating];
    _activity.hidden = YES;
    _messageLabel.text = message;
    _messageLabel.hidden = NO;
}

- (void)hideMessage {
    [_activity stopAnimating];
    _activity.hidden = YES;
    _messageLabel.hidden = YES;
}

- (void)loadTab:(NSInteger)tab force:(BOOL)force {
    _tabIndex = tab;
    [self updateBottomBar];
    _busy = NO;
    [self hideSuggestions];
    if (tab == 0) {
        _tableView.tableHeaderView = _searchHeader;
        if (!force && _initialLoaded) return;
        [self showLoading:@"Home"];
    } else {
        _tableView.tableHeaderView = nil;
        [self showLoading:(tab == 1 ? @"Subscriptions" : @"You")];
    }
    [self performSelectorInBackground:@selector(loadTabThread) withObject:nil];
}

- (void)loadTabThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NPAPIClient *client = [NPAPIClient sharedClient];
    NSArray *items = [NSArray array];
    NSArray *channels = [NSArray array];
    NSDictionary *profile = nil;
    NSString *status = nil;

    if (_tabIndex == 0) {
        NSDate *last = [[NSUserDefaults standardUserDefaults] objectForKey:@"np_last_update"];
        BOOL refresh = (last == nil || [[NSDate date] timeIntervalSinceDate:last] > 86400.0);
        if (refresh) [client refreshInstances];
        items = [client popularVideos];
        if ([items count] == 0) {
            /* Cached instance data may point at a blocked or dead directory.
               Refresh through the mirror fallback once before showing an empty feed. */
            if ([client refreshInstances]) items = [client popularVideos];
        }
        status = @"No popular videos found. Try searching.";
    } else if (_tabIndex == 1) {
        if ([client isLoggedIn]) {
            channels = [client subscribedChannels];
            items = [client subscriptionsVideos];
            status = @"No recent uploads from your subscriptions.";
        } else {
            status = @"Sign in through yt2009 to see your subscriptions.";
        }
    } else {
        if ([client isLoggedIn]) {
            profile = [client profileInfo];
            items = [client historyVideos];
            status = @"Your watch history is empty.";
        } else {
            status = @"Sign in to view your YouTube profile.";
        }
    }
    NSDictionary *result = [NSDictionary dictionaryWithObjectsAndKeys:
        (items == nil ? [NSArray array] : items), @"items",
        (channels == nil ? [NSArray array] : channels), @"channels",
        (profile == nil ? (id)[NSNull null] : (id)profile), @"profile",
        (status == nil ? @"" : status), @"status", nil];
    [self performSelectorOnMainThread:@selector(installTabData:) withObject:result waitUntilDone:NO];
    [pool drain];
}

- (void)installTabData:(NSDictionary *)result {
    [_items removeAllObjects];
    [_items addObjectsFromArray:[result objectForKey:@"items"]];
    [_channels release];
    _channels = [[result objectForKey:@"channels"] copy];
    [_profile release];
    id profile = [result objectForKey:@"profile"];
    _profile = (profile == [NSNull null] ? nil : [profile retain]);
    _busy = NO;
    _initialLoaded = YES;

    if (_tabIndex == 0) {
        self.navigationItem.titleView = [self titleView];
        if ([_items count] == 0) [self showMessage:[result objectForKey:@"status"]];
        else [self hideMessage];
    } else if (_tabIndex == 1) {
        self.navigationItem.titleView = nil;
        self.title = @"Subscriptions";
        [self buildSubscriptionsHeader];
        if ([_items count] == 0) [self showMessage:[result objectForKey:@"status"]];
        else [self hideMessage];
    } else {
        self.navigationItem.titleView = nil;
        self.title = @"You";
        _tableView.tableHeaderView = nil;
        if ([_items count] == 0) [self showMessage:[result objectForKey:@"status"]];
        else [self hideMessage];
        [self buildYouHeader];
    }
    [_tableView reloadData];
}

- (void)buildSubscriptionsHeader {
    CGFloat width = _tableView.bounds.size.width;
    CGFloat height = ([_channels count] > 0 ? 108.0 : 64.0);
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, height)];
    header.backgroundColor = [UIColor whiteColor];
    if ([_channels count] > 0) {
        UIScrollView *strip = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, width, 104)];
        strip.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        strip.showsHorizontalScrollIndicator = NO;
        NSUInteger i;
        for (i = 0; i < [_channels count]; i++) {
            NSDictionary *channel = [_channels objectAtIndex:i];
            CGFloat x = 10.0 + i * 78.0;
            UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
            button.frame = CGRectMake(x, 6, 70, 92);
            button.tag = (NSInteger)i;
            NPAsyncImageView *avatar = [[NPAsyncImageView alloc] initWithFrame:CGRectMake(7, 0, 56, 56)];
            avatar.contentMode = UIViewContentModeScaleAspectFill;
            avatar.clipsToBounds = YES;
            [avatar setImageURL:[channel objectForKey:@"thumbnail"]];
            [button addSubview:avatar];
            [avatar release];
            UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(0, 60, 70, 30)];
            name.backgroundColor = [UIColor clearColor];
            name.textAlignment = UITextAlignmentCenter;
            name.textColor = NPHomeRGB(211, 214, 216);
            name.font = [UIFont systemFontOfSize:10.0];
            name.numberOfLines = 2;
            name.text = [channel objectForKey:@"title"];
            [button addSubview:name];
            [name release];
            [button addTarget:self action:@selector(channelStripTapped:) forControlEvents:UIControlEventTouchUpInside];
            [strip addSubview:button];
        }
        strip.contentSize = CGSizeMake(10 + [_channels count] * 78.0, 104);
        [header addSubview:strip];
        [strip release];
    } else if (![[NPAPIClient sharedClient] isLoggedIn]) {
        UIButton *login = [UIButton buttonWithType:UIButtonTypeRoundedRect];
        login.frame = CGRectMake(16, 12, width - 32, 38);
        login.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [login setTitle:@"Sign in to view subscriptions" forState:UIControlStateNormal];
        [login addTarget:self action:@selector(profileButtonTapped) forControlEvents:UIControlEventTouchUpInside];
        [header addSubview:login];
    } else {
        UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(16, 8, width - 32, 24)];
        hint.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        hint.backgroundColor = [UIColor clearColor];
        hint.textColor = NPHomeRGB(173, 177, 181);
        hint.font = [UIFont systemFontOfSize:12.0];
        hint.text = @"No subscribed channels";
        [header addSubview:hint];
        [hint release];
    }
    _tableView.tableHeaderView = header;
    [header release];
}

- (void)channelStripTapped:(UIButton *)sender {
    if (sender.tag < 0 || sender.tag >= (NSInteger)[_channels count]) return;
    NSDictionary *channel = [_channels objectAtIndex:(NSUInteger)sender.tag];
    NPChannelController *controller = [[NPChannelController alloc]
        initWithChannelID:[channel objectForKey:@"id"] provider:@"yt2009"
        instance:[[NSUserDefaults standardUserDefaults] stringForKey:@"np_auth_instance"]];
    [self.navigationController pushViewController:controller animated:YES];
    [controller release];
}

- (void)buildYouHeader {
    if (_tabIndex != 2) return;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 90)];
    header.backgroundColor = NPHomeRGB(27, 30, 33);
    UILabel *profileTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, 12, header.bounds.size.width - 32, 24)];
    profileTitle.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    profileTitle.backgroundColor = [UIColor clearColor];
    profileTitle.textColor = [UIColor whiteColor];
    profileTitle.font = [UIFont boldSystemFontOfSize:17.0];
    profileTitle.text = (_profile == nil ? @"Not signed in" : [_profile objectForKey:@"title"]);
    [header addSubview:profileTitle];
    [profileTitle release];
    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(16, 39, header.bounds.size.width - 32, 18)];
    sub.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    sub.backgroundColor = [UIColor clearColor];
    sub.textColor = NPHomeRGB(165, 169, 172);
    sub.font = [UIFont systemFontOfSize:12.0];
    sub.text = (_profile == nil ? @"YouTube account" : @"Watch history");
    [header addSubview:sub];
    [sub release];

    UIButton *button = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    button.frame = CGRectMake(16, 60, 110, 28);
    [button setTitle:(_profile == nil ? @"Login" : @"Logout") forState:UIControlStateNormal];
    [button addTarget:self action:@selector(profileButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:button];
    _tableView.tableHeaderView = header;
    [header release];
}

- (void)profileButtonTapped {
    if ([[NPAPIClient sharedClient] isLoggedIn]) {
        [[NPAPIClient sharedClient] logout];
        [self loadTab:2 force:YES];
    } else {
        NPLoginController *login = [[NPLoginController alloc] init];
        [self.navigationController pushViewController:login animated:YES];
        [login release];
    }
}

- (void)searchTapped {
    NSString *query = [[_searchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] copy];
    if ([query length] == 0) { [query release]; return; }
    [self hideSuggestions];
    NSString *videoID = NPHomeVideoID(query);
    if ([videoID length] > 0 && ([query rangeOfString:@"http"].location != NSNotFound)) {
        NSDictionary *item = [NSDictionary dictionaryWithObjectsAndKeys:videoID, @"id", @"", @"title", nil];
        NPVideoController *video = [[NPVideoController alloc] initWithVideo:item];
        [self.navigationController pushViewController:video animated:YES];
        [video release];
        [query release];
        [_searchField resignFirstResponder];
        return;
    }
    _tabIndex = 0;
    [self updateBottomBar];
    [self showLoading:@"Searching"];
    [_items removeAllObjects];
    [_tableView reloadData];
    [self performSelectorInBackground:@selector(searchThread:) withObject:query];
    [query release];
    [_searchField resignFirstResponder];
}

- (void)searchThread:(NSString *)query {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSArray *results = [[NPAPIClient sharedClient] searchVideos:query];
    NSArray *safe = (results == nil ? [NSArray array] : [results copy]);
    [self performSelectorOnMainThread:@selector(installSearchResults:) withObject:safe waitUntilDone:NO];
    [safe release];
    [pool drain];
}

- (void)installSearchResults:(NSArray *)results {
    [_items removeAllObjects];
    [_items addObjectsFromArray:results];
    [self hideMessage];
    if ([_items count] == 0) [self showMessage:@"No videos found. Try another search."];
    [_tableView reloadData];
}

- (BOOL)textField:(UITextField *)textField shouldChangeCharactersInRange:(NSRange)range replacementString:(NSString *)string {
    NSString *next = [textField.text stringByReplacingCharactersInRange:range withString:string];
    if ([next length] >= 3) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(delayedSuggestions:) object:nil];
        [self performSelector:@selector(delayedSuggestions:) withObject:next afterDelay:0.35];
    } else {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(delayedSuggestions:) object:nil];
        [self hideSuggestions];
    }
    return YES;
}

- (void)delayedSuggestions:(NSString *)query {
    if ([query length] < 3 || ![_searchField.text isEqualToString:query]) return;
    [self performSelectorInBackground:@selector(suggestionsThread:) withObject:query];
}

- (void)suggestionsThread:(NSString *)query {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSArray *suggestions = [[NPAPIClient sharedClient] searchSuggestions:query];
    NSDictionary *payload = [NSDictionary dictionaryWithObjectsAndKeys:
        (suggestions == nil ? [NSArray array] : suggestions), @"items",
        query, @"query", nil];
    [self performSelectorOnMainThread:@selector(installSuggestions:) withObject:payload waitUntilDone:NO];
    [pool drain];
}

- (void)installSuggestions:(NSDictionary *)payload {
    NSString *query = [payload objectForKey:@"query"];
    if (![_searchField.text isEqualToString:query]) return;
    [_suggestions release];
    _suggestions = [[payload objectForKey:@"items"] copy];
    if ([_suggestions count] == 0) {
        [self hideSuggestions];
        return;
    }
    if (_suggestionTable == nil) {
        _suggestionTable = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, 0, 0) style:UITableViewStylePlain];
        _suggestionTable.delegate = self;
        _suggestionTable.dataSource = self;
        _suggestionTable.rowHeight = 38.0;
        _suggestionTable.backgroundColor = NPHomeRGB(20, 22, 24);
        _suggestionTable.separatorColor = NPHomeRGB(57, 61, 64);
        _suggestionTable.layer.borderWidth = 1.0;
        _suggestionTable.layer.borderColor = [NPHomeRGB(50, 184, 224) CGColor];
        [self.view addSubview:_suggestionTable];
    }
    CGFloat width = self.view.bounds.size.width - 24.0;
    CGFloat height = MIN(4, [_suggestions count]) * 38.0;
    _suggestionTable.frame = CGRectMake(12, 56, width, height);
    _suggestionTable.hidden = NO;
    [self.view bringSubviewToFront:_suggestionTable];
    [_tableView reloadData];
    [_suggestionTable reloadData];
}

- (void)hideSuggestions {
    _suggestionTable.hidden = YES;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    (void)textField;
    [self searchTapped];
    return YES;
}

- (void)openSettings {
    NPSettingsController *settings = [[NPSettingsController alloc] init];
    [self.navigationController pushViewController:settings animated:YES];
    [settings release];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)section;
    if (tableView == _suggestionTable) return [_suggestions count];
    return [_items count];
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)indexPath;
    if (tableView == _suggestionTable) return 38.0;
    return [NPVideoListCell heightForWidth:tableView.bounds.size.width];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (tableView == _suggestionTable) {
        static NSString *suggestionReuse = @"NPSuggestionCell";
        UITableViewCell *suggestion = [tableView dequeueReusableCellWithIdentifier:suggestionReuse];
        if (suggestion == nil) suggestion = [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:suggestionReuse] autorelease];
        suggestion.backgroundColor = NPHomeRGB(20, 22, 24);
        suggestion.textLabel.textColor = [UIColor whiteColor];
        suggestion.textLabel.font = [UIFont systemFontOfSize:13.0];
        suggestion.textLabel.text = [_suggestions objectAtIndex:indexPath.row];
        return suggestion;
    }
    static NSString *reuse = @"NPVideoListCell";
    NPVideoListCell *cell = (NPVideoListCell *)[tableView dequeueReusableCellWithIdentifier:reuse];
    if (cell == nil) cell = [[[NPVideoListCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:reuse] autorelease];
    [cell setVideo:[_items objectAtIndex:indexPath.row]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (tableView == _suggestionTable) {
        _searchField.text = [_suggestions objectAtIndex:indexPath.row];
        [self hideSuggestions];
        [self searchTapped];
        return;
    }
    NSDictionary *item = [_items objectAtIndex:indexPath.row];
    NPVideoController *video = [[NPVideoController alloc] initWithVideo:item];
    [self.navigationController pushViewController:video animated:YES];
    [video release];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (_initialLoaded && !_busy && _tabIndex != 0) {
        [self loadTab:_tabIndex force:YES];
    }
}

- (void)dealloc {
    [_tableView release];
    [_suggestionTable release];
    [_suggestions release];
    [_searchField release];
    [_bottomBar release];
    [_searchHeader release];
    [_messageLabel release];
    [_activity release];
    [_items release];
    [_channels release];
    [_profile release];
    [super dealloc];
}
@end
