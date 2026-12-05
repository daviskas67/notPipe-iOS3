#import "NPSettingsController.h"
#import "NPAPIClient.h"

@implementation NPSettingsController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Settings";
    self.tableView.backgroundColor = [UIColor groupTableViewBackgroundColor];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? 2 : 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? @"Playback and instances" : @"About";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *reuse = @"NPSettingCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuse];
    if (cell == nil) cell = [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuse] autorelease];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    if (indexPath.section == 0 && indexPath.row == 0) {
        cell.textLabel.text = @"Preferred video quality";
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@p", [[NPAPIClient sharedClient] preferredQuality]];
    } else if (indexPath.section == 0 && indexPath.row == 1) {
        cell.textLabel.text = (_refreshing ? @"Updating instance list…" : @"Update instances now");
        cell.detailTextLabel.text = @"Fetches the upstream notPipe instance directory";
    } else if (indexPath.section == 1 && indexPath.row == 0) {
        cell.textLabel.text = @"Configured API servers";
        cell.detailTextLabel.text = [[NPAPIClient sharedClient] instanceSummary];
    } else {
        cell.textLabel.text = @"About notPipe for iOS";
        cell.detailTextLabel.text = @"Native port · iOS 3.0 · ARMv6 / ARMv7";
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:11.0];
    cell.detailTextLabel.numberOfLines = 0;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0 && indexPath.row == 0) {
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Preferred video quality"
            delegate:self cancelButtonTitle:@"Cancel" destructiveButtonTitle:nil
            otherButtonTitles:@"360p", @"480p", @"720p", @"1080p", nil];
        [sheet showInView:self.view];
        [sheet release];
    } else if (indexPath.section == 0 && indexPath.row == 1 && !_refreshing) {
        _refreshing = YES;
        [self.tableView reloadData];
        [self performSelectorInBackground:@selector(refreshThread) withObject:nil];
    } else if (indexPath.section == 1 && indexPath.row == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"API servers"
            message:[[NPAPIClient sharedClient] instanceSummary] delegate:nil
            cancelButtonTitle:@"Close" otherButtonTitles:nil];
        [alert show];
        [alert release];
    } else if (indexPath.section == 1 && indexPath.row == 1) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"notPipe"
            message:@"A native Objective-C port based on gohoski/notPipe. Original project license: WTFPL v2."
            delegate:nil cancelButtonTitle:@"Close" otherButtonTitles:nil];
        [alert show];
        [alert release];
    }
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    (void)actionSheet;
    if (buttonIndex >= 0 && buttonIndex < 4) {
        NSArray *qualities = [NSArray arrayWithObjects:@"360", @"480", @"720", @"1080", nil];
        [[NPAPIClient sharedClient] setPreferredQuality:[qualities objectAtIndex:buttonIndex]];
        [self.tableView reloadData];
    }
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
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:( [success boolValue] ? @"Updated" : @"Update failed" )
        message:( [success boolValue] ? @"Instance lists were saved." : @"Could not download or parse the instance directory." )
        delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
    [alert show];
    [alert release];
}
@end
