#import "NPHomeController.h"
#import "NPAPIClient.h"
#import "NPVideoController.h"
#import "NPSettingsController.h"

@implementation NPHomeController

- (id)initWithStyle:(UITableViewStyle)style {
    if ((self = [super initWithStyle:style])) {
        _items = [[NSMutableArray alloc] init];
        _query = [@"" retain];
    }
    return self;
}

- (id)initWithItems:(NSArray *)items title:(NSString *)title {
    if ((self = [self initWithStyle:UITableViewStylePlain])) {
        if (items != nil) [_items addObjectsFromArray:items];
        _fixedItems = YES;
        self.title = title;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    if (self.title == nil) self.title = @"notPipe";
    self.navigationItem.rightBarButtonItem = [[[UIBarButtonItem alloc]
        initWithTitle:@"Settings" style:UIBarButtonItemStylePlain target:self action:@selector(openSettings)] autorelease];
    self.navigationItem.leftBarButtonItem = [[[UIBarButtonItem alloc]
        initWithTitle:@"Refresh" style:UIBarButtonItemStylePlain target:self action:@selector(reloadItems)] autorelease];
    if (!_fixedItems) {
        _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
        _searchBar.delegate = self;
        _searchBar.placeholder = @"Search YouTube";
        _searchBar.autocorrectionType = UITextAutocorrectionTypeNo;
        self.tableView.tableHeaderView = _searchBar;
        [self reloadItems];
    }
}

- (void)openSettings {
    NPSettingsController *settings = [[NPSettingsController alloc] initWithStyle:UITableViewStyleGrouped];
    [self.navigationController pushViewController:settings animated:YES];
    [settings release];
}

- (void)reloadItems {
    if (_fixedItems || _busy) return;
    _busy = YES;
    self.navigationItem.leftBarButtonItem.enabled = NO;
    [self performSelectorInBackground:@selector(loadItemsThread) withObject:nil];
}

- (void)loadItemsThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSArray *result = nil;
    if ([_query length] > 0) result = [[NPAPIClient sharedClient] searchVideos:_query];
    else result = [[NPAPIClient sharedClient] popularVideos];
    NSArray *safeResult = (result == nil ? [[NSArray alloc] init] : [result copy]);
    [self performSelectorOnMainThread:@selector(installItems:) withObject:safeResult waitUntilDone:NO];
    [safeResult release];
    [pool drain];
}

- (void)installItems:(NSArray *)items {
    [_items removeAllObjects];
    if (items != nil) [_items addObjectsFromArray:items];
    _busy = NO;
    self.navigationItem.leftBarButtonItem.enabled = YES;
    [self.tableView reloadData];
    if ([_items count] == 0) {
        self.title = ([_query length] > 0 ? @"No results" : @"notPipe");
    } else {
        self.title = ([_query length] > 0 ? @"Search results" : @"Popular");
    }
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [_query release];
    _query = [[searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] copy];
    [searchBar resignFirstResponder];
    [self reloadItems];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return [_items count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *reuse = @"NPVideoCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuse];
    if (cell == nil) cell = [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuse] autorelease];
    NSDictionary *item = [_items objectAtIndex:indexPath.row];
    cell.textLabel.text = [item objectForKey:@"title"];
    NSString *channel = [item objectForKey:@"channel"];
    NSString *duration = [item objectForKey:@"duration"];
    NSString *views = [item objectForKey:@"views"];
    NSMutableArray *parts = [NSMutableArray array];
    if ([channel length] > 0) [parts addObject:channel];
    if ([duration length] > 0) [parts addObject:duration];
    if ([views length] > 0) [parts addObject:[NSString stringWithFormat:@"%@ views", views]];
    cell.detailTextLabel.text = [parts componentsJoinedByString:@" · "];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:11.0];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *item = [_items objectAtIndex:indexPath.row];
    NPVideoController *video = [[NPVideoController alloc] initWithVideo:item];
    [self.navigationController pushViewController:video animated:YES];
    [video release];
}

- (void)dealloc {
    [_items release];
    [_searchBar release];
    [_query release];
    [super dealloc];
}
@end
