#import "NPSettingsController.h"
#import "NPAPIClient.h"

static UIColor *NPSettingsRGB(CGFloat r, CGFloat g, CGFloat b) {
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
}

@implementation NPSettingsController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Settings";
    self.navigationController.navigationBar.barStyle = UIBarStyleBlack;
    self.tableView.backgroundColor = NPSettingsRGB(27, 30, 33);
    self.tableView.separatorColor = NPSettingsRGB(60, 64, 67);
    self.tableView.rowHeight = 58.0;
    self.tableView.sectionHeaderHeight = 34.0;
    self.tableView.sectionFooterHeight = 8.0;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return 2;
    if (section == 1) return 2;
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return @"INSTANCES";
    if (section == 1) return @"PLAYBACK";
    return @"ABOUT";
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    (void)tableView;
    UILabel *label = [[[UILabel alloc] initWithFrame:CGRectMake(14, 0, self.tableView.bounds.size.width - 28, 32)] autorelease];
    label.backgroundColor = NPSettingsRGB(27, 30, 33);
    label.textColor = NPSettingsRGB(49, 184, 224);
    label.font = [UIFont boldSystemFontOfSize:13.0];
    label.text = [self tableView:self.tableView titleForHeaderInSection:section];
    return label;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *reuse = @"NPSettingCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuse];
    if (cell == nil) cell = [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuse] autorelease];
    cell.backgroundColor = NPSettingsRGB(34, 37, 40);
    cell.textLabel.textColor = [UIColor whiteColor];
    cell.detailTextLabel.textColor = NPSettingsRGB(165, 170, 174);
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:11.0];
    cell.detailTextLabel.numberOfLines = 2;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

    NPAPIClient *client = [NPAPIClient sharedClient];
    if (indexPath.section == 0 && indexPath.row == 0) {
        cell.textLabel.text = (_refreshing ? @"Updating instance list…" : @"Update instances now");
        cell.detailTextLabel.text = @"Download server lists from the notPipe directory";
    } else if (indexPath.section == 0 && indexPath.row == 1) {
        cell.textLabel.text = @"Configured API servers";
        cell.detailTextLabel.text = [client instanceSummary];
    } else if (indexPath.section == 1 && indexPath.row == 0) {
        cell.textLabel.text = @"Preferred video quality";
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@p", [client preferredQuality]];
    } else if (indexPath.section == 1 && indexPath.row == 1) {
        cell.textLabel.text = @"Legacy playback";
        cell.detailTextLabel.text = @"MPEG-4 Visual and H.263 are exposed from the video quality menu";
    } else if (indexPath.section == 2 && indexPath.row == 0) {
        cell.textLabel.text = @"About notPipe";
        cell.detailTextLabel.text = @"Version 0.2 · Native iOS port";
    } else {
        cell.textLabel.text = @"Original project";
        cell.detailTextLabel.text = @"gohoski/notPipe · WTFPL v2";
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0 && indexPath.row == 0 && !_refreshing) {
        _refreshing = YES;
        [self.tableView reloadData];
        [self performSelectorInBackground:@selector(refreshThread) withObject:nil];
    } else if (indexPath.section == 0 && indexPath.row == 1) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"API servers"
            message:[[NPAPIClient sharedClient] instanceSummary]
            delegate:nil cancelButtonTitle:@"Close" otherButtonTitles:nil];
        [alert show]; [alert release];
    } else if (indexPath.section == 1 && indexPath.row == 0) {
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Preferred video quality"
            delegate:self cancelButtonTitle:@"Cancel" destructiveButtonTitle:nil
            otherButtonTitles:@"360p", @"480p", @"720p", @"1080p", nil];
        [sheet showInView:self.view];
        [sheet release];
    } else if (indexPath.section == 1 && indexPath.row == 1) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Legacy playback"
            message:@"On supported servers, the video screen can request MPEG-4 Visual or H.263 streams for older devices. The server must provide the requested conversion."
            delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show]; [alert release];
    } else if (indexPath.section == 2 && indexPath.row == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"notPipe for iOS"
            message:@"A native Objective-C port of notPipe for iPhone OS 3.0 and 32-bit ARM devices. Original Android project by gohoski. This iOS port is still under active compatibility work."
            delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show]; [alert release];
    } else if (indexPath.section == 2 && indexPath.row == 1) {
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/gohoski/notPipe"]];
    }
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    (void)actionSheet;
    if (buttonIndex < 0 || buttonIndex > 3) return;
    NSArray *qualities = [NSArray arrayWithObjects:@"360", @"480", @"720", @"1080", nil];
    [[NPAPIClient sharedClient] setPreferredQuality:[qualities objectAtIndex:buttonIndex]];
    [self.tableView reloadData];
}

- (void)refreshThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    BOOL ok = [[NPAPIClient sharedClient] refreshInstances];
    [self performSelectorOnMainThread:@selector(refreshFinished:) withObject:[NSNumber numberWithBool:ok] waitUntilDone:NO];
    [pool drain];
}

- (void)refreshFinished:(NSNumber *)success {
    _refreshing = NO;
    [self.tableView reloadData];
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:([success boolValue] ? @"Updated" : @"Update failed")
        message:([success boolValue] ? @"The instance lists have been saved on this device." : @"The instance directory could not be downloaded or parsed. Check your connection and try again.")
        delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
    [alert show]; [alert release];
}

- (void)dealloc {
    [_activity release];
    [super dealloc];
}
@end
