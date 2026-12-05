#import "NPSettingsController.h"
#import "NPAPIClient.h"

static UIColor *NPSettingsRGB(CGFloat r, CGFloat g, CGFloat b) {
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
}

@implementation NPSettingsController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Settings";
    self.view.backgroundColor = [UIColor colorWithWhite:0.94 alpha:1.0];
    _switches = [[NSMutableArray alloc] init];
    _fields = [[NSMutableArray alloc] init];
    _segments = [[NSMutableArray alloc] init];

    CGFloat width = self.view.bounds.size.width;
    _scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, width, self.view.bounds.size.height - 52)];
    _scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _scrollView.backgroundColor = [UIColor colorWithWhite:0.94 alpha:1.0];
    [self.view addSubview:_scrollView];

    CGFloat y = 12.0;
    [self addSection:@"Instances" y:&y];
    [self addSwitch:@"Update instances from URL" key:@"np_update_instances" defaultValue:YES y:&y];
    [self addTextField:@"Instances URL" key:@"np_instances_url" value:@"http://85.113.51.159/notPipe.json" y:&y];
    [self addCaption:@"If a mirror is unavailable, notPipe automatically tries the other mirrors." y:&y];
    [self addSegment:@"Update frequency" key:@"np_update_frequency" items:[NSArray arrayWithObjects:@"On open", @"Daily", @"2 days", @"3 days", nil] selected:1 y:&y];
    [self addButton:@"Update" action:@selector(updateInstancesTapped:) y:&y];
    [self addButton:@"Show instance list" action:@selector(showInstancesTapped:) y:&y];

    [self addSection:@"Playback" y:&y];
    [self addSegment:@"Video player" key:@"np_external_player" items:[NSArray arrayWithObjects:@"Internal", @"External", nil] selected:0 y:&y];
    [self addCaption:@"The internal player uses the system video player. External opens the stream in another app." y:&y];
    [self addSwitch:@"Stream playback" key:@"np_stream_playback" defaultValue:YES y:&y];
    [self addCaption:@"When disabled, videos are downloaded to storage before playback." y:&y];
    [self addSwitch:@"Asynchronous player initialization" key:@"np_async_uri" defaultValue:NO y:&y];
    [self addCaption:@"May help with playback initialization on some older devices." y:&y];
    [self addSegment:@"Video quality" key:@"np_quality_index" items:[NSArray arrayWithObjects:@"360p", @"480p", @"720p", @"1080p", nil] selected:0 y:&y];
    [self addCaption:@"For smooth playback, 360p is recommended." y:&y];

    [self addSection:@"Conversion" y:&y];
    [self addCaption:@"Conversion may help if the device does not support H.264. Available only on compatible yt2009 and YtAPILegacy instances. Do not enable if videos play normally." y:&y];
    [self addSwitch:@"Convert videos" key:@"np_convert_videos" defaultValue:NO y:&y];
    [self addSegment:@"Video codec" key:@"np_codec" items:[NSArray arrayWithObjects:@"MPEG-4 Visual", @"H.263", nil] selected:0 y:&y];

    [self addSection:@"General" y:&y];
    [self addSwitch:@"Force landscape in full-screen" key:@"np_fullscreen_rotate" defaultValue:NO y:&y];

    [self addSection:@"Hide Shorts" y:&y];
    [self addCaption:@"Hide short videos by duration and choose where the filter is applied." y:&y];
    [self addField:@"Hide videos shorter than (seconds)" key:@"np_short_length" value:@"90" y:&y];
    [self addSwitch:@"Hide Shorts in recommendations" key:@"np_hide_shorts_recommendations" defaultValue:NO y:&y];
    [self addSwitch:@"Hide Shorts in subscriptions" key:@"np_hide_shorts_subscriptions" defaultValue:NO y:&y];
    [self addCaption:@"notPipe — YouTube client for legacy Android\ngithub.com/gohoski/notPipe\nt.me/AppDataApps" y:&y];

    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, y + 8, width, 54)];
    footer.backgroundColor = [UIColor colorWithWhite:0.88 alpha:1.0];
    UIButton *cancel = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    cancel.frame = CGRectMake(12, 8, (width - 36) / 2, 38);
    [cancel setTitle:@"Cancel" forState:UIControlStateNormal];
    [cancel addTarget:self action:@selector(cancelTapped:) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:cancel];
    UIButton *save = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    save.frame = CGRectMake(width / 2 + 6, 8, (width - 36) / 2, 38);
    [save setTitle:@"OK" forState:UIControlStateNormal];
    [save addTarget:self action:@selector(saveTapped:) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:save];
    [_scrollView addSubview:footer];
    y += 70;
    _scrollView.contentSize = CGSizeMake(width, y);
}

- (void)addSection:(NSString *)title y:(CGFloat *)y {
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(16, *y + 10, self.view.bounds.size.width - 32, 30)];
    label.backgroundColor = [UIColor clearColor];
    label.textColor = [UIColor colorWithWhite:0.12 alpha:1.0];
    label.font = [UIFont boldSystemFontOfSize:20.0];
    label.text = title;
    [_scrollView addSubview:label];
    [label release];
    *y += 44;
}

- (void)addCaption:(NSString *)text y:(CGFloat *)y {
    CGFloat h = 0;
    CGSize size = [text sizeWithFont:[UIFont systemFontOfSize:13.0] constrainedToSize:CGSizeMake(self.view.bounds.size.width - 32, 200) lineBreakMode:UILineBreakModeWordWrap];
    h = MAX(22, size.height + 8);
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(16, *y, self.view.bounds.size.width - 32, h)];
    label.backgroundColor = [UIColor clearColor];
    label.textColor = [UIColor colorWithWhite:0.34 alpha:1.0];
    label.font = [UIFont systemFontOfSize:13.0];
    label.numberOfLines = 0;
    label.text = text;
    [_scrollView addSubview:label];
    [label release];
    *y += h + 4;
}

- (void)addSwitch:(NSString *)title key:(NSString *)key defaultValue:(BOOL)value y:(CGFloat *)y {
    UIView *row = [[UIView alloc] initWithFrame:CGRectMake(0, *y, self.view.bounds.size.width, 42)];
    row.backgroundColor = [UIColor whiteColor];
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(16, 0, row.bounds.size.width - 92, 42)];
    label.backgroundColor = [UIColor clearColor];
    label.font = [UIFont systemFontOfSize:15.0];
    label.textColor = [UIColor blackColor];
    label.text = title;
    [row addSubview:label];
    [label release];
    UISwitch *control = [[UISwitch alloc] initWithFrame:CGRectMake(row.bounds.size.width - 68, 6, 0, 0)];
    control.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    control.on = [[NSUserDefaults standardUserDefaults] objectForKey:key] ? [[NSUserDefaults standardUserDefaults] boolForKey:key] : value;
    control.tag = (NSInteger)[_switches count] + 100;
    [_switches addObject:[NSDictionary dictionaryWithObjectsAndKeys:control, @"control", key, @"key", nil]];
    [row addSubview:control];
    [control release];
    [_scrollView addSubview:row];
    [row release];
    *y += 43;
}

- (void)addField:(NSString *)title key:(NSString *)key value:(NSString *)value y:(CGFloat *)y {
    [self addTextField:title key:key value:value y:y];
}

- (void)addTextField:(NSString *)title key:(NSString *)key value:(NSString *)value y:(CGFloat *)y {
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(16, *y, self.view.bounds.size.width - 32, 20)];
    label.backgroundColor = [UIColor clearColor];
    label.textColor = [UIColor colorWithWhite:0.2 alpha:1.0];
    label.font = [UIFont boldSystemFontOfSize:14.0];
    label.text = title;
    [_scrollView addSubview:label];
    [label release];
    UITextField *field = [[UITextField alloc] initWithFrame:CGRectMake(16, *y + 22, self.view.bounds.size.width - 32, 36)];
    field.borderStyle = UITextBorderStyleRoundedRect;
    field.backgroundColor = [UIColor whiteColor];
    field.font = [UIFont systemFontOfSize:14.0];
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.text = [[NSUserDefaults standardUserDefaults] stringForKey:key];
    if ([field.text length] == 0) field.text = value;
    field.tag = (NSInteger)[_fields count] + 200;
    [_fields addObject:[NSDictionary dictionaryWithObjectsAndKeys:field, @"control", key, @"key", nil]];
    [_scrollView addSubview:field];
    [field release];
    *y += 64;
}

- (void)addSegment:(NSString *)title key:(NSString *)key items:(NSArray *)items selected:(NSInteger)selected y:(CGFloat *)y {
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(16, *y, self.view.bounds.size.width - 32, 22)];
    label.backgroundColor = [UIColor clearColor];
    label.textColor = [UIColor colorWithWhite:0.2 alpha:1.0];
    label.font = [UIFont boldSystemFontOfSize:14.0];
    label.text = title;
    [_scrollView addSubview:label];
    [label release];
    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:items];
    seg.frame = CGRectMake(16, *y + 24, self.view.bounds.size.width - 32, 32);
    seg.segmentedControlStyle = UISegmentedControlStyleBar;
    NSNumber *saved = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    seg.selectedSegmentIndex = (saved == nil ? selected : [saved integerValue]);
    [_segments addObject:[NSDictionary dictionaryWithObjectsAndKeys:seg, @"control", key, @"key", nil]];
    [_scrollView addSubview:seg];
    [seg release];
    *y += 62;
}

- (void)addButton:(NSString *)title action:(SEL)action y:(CGFloat *)y {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    button.frame = CGRectMake(16, *y + 4, self.view.bounds.size.width - 32, 38);
    [button setTitle:title forState:UIControlStateNormal];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [_scrollView addSubview:button];
    *y += 46;
}

- (void)updateInstancesTapped:(id)sender {
    (void)sender;
    NSDictionary *fieldInfo = nil;
    NSUInteger i;
    for (i = 0; i < [_fields count]; i++) {
        NSDictionary *entry = [_fields objectAtIndex:i];
        if ([[entry objectForKey:@"key"] isEqualToString:@"np_instances_url"]) { fieldInfo = entry; break; }
    }
    if (fieldInfo != nil) [[NPAPIClient sharedClient] setInstancesURL:[[fieldInfo objectForKey:@"control"] text]];
    _refreshing = YES;
    [self performSelectorInBackground:@selector(refreshThread) withObject:nil];
}

- (void)refreshThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    BOOL ok = [[NPAPIClient sharedClient] refreshInstances];
    [self performSelectorOnMainThread:@selector(refreshFinished:) withObject:[NSNumber numberWithBool:ok] waitUntilDone:NO];
    [pool drain];
}

- (void)refreshFinished:(NSNumber *)success {
    _refreshing = NO;
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:([success boolValue] ? @"Updated" : @"Update failed")
        message:([success boolValue] ? @"The instance directory was downloaded and saved." : @"All configured instance-list mirrors failed. Check your connection and try again.")
        delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
    [alert show]; [alert release];
}

- (void)showInstancesTapped:(id)sender {
    (void)sender;
    NSString *summary = [[NPAPIClient sharedClient] instanceSummary];
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"API instances" message:summary delegate:nil cancelButtonTitle:@"Close" otherButtonTitles:nil];
    [alert show]; [alert release];
}

- (void)saveTapped:(id)sender {
    (void)sender;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSUInteger i;
    for (i = 0; i < [_switches count]; i++) {
        NSDictionary *entry = [_switches objectAtIndex:i];
        [defaults setBool:[[entry objectForKey:@"control"] isOn] forKey:[entry objectForKey:@"key"]];
    }
    for (i = 0; i < [_fields count]; i++) {
        NSDictionary *entry = [_fields objectAtIndex:i];
        [defaults setObject:[[entry objectForKey:@"control"] text] forKey:[entry objectForKey:@"key"]];
    }
    for (i = 0; i < [_segments count]; i++) {
        NSDictionary *entry = [_segments objectAtIndex:i];
        [defaults setInteger:[[entry objectForKey:@"control"] selectedSegmentIndex] forKey:[entry objectForKey:@"key"]];
    }
    NSInteger quality = [defaults integerForKey:@"np_quality_index"];
    NSArray *qualities = [NSArray arrayWithObjects:@"360", @"480", @"720", @"1080", nil];
    [[NPAPIClient sharedClient] setPreferredQuality:[qualities objectAtIndex:MIN(3, MAX(0, quality))]];
    [defaults synchronize];
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)cancelTapped:(id)sender {
    (void)sender;
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)dealloc {
    [_scrollView release];
    [_switches release];
    [_fields release];
    [_segments release];
    [super dealloc];
}
@end
