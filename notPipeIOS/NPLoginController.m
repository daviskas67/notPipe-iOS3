#import "NPLoginController.h"
#import "NPAPIClient.h"

static UIColor *NPLoginRGB(CGFloat r, CGFloat g, CGFloat b) {
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
}

@implementation NPLoginController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Login";
    self.view.backgroundColor = [UIColor whiteColor];
    self.navigationController.navigationBar.barStyle = UIBarStyleBlack;
    self.navigationController.navigationBar.tintColor = [UIColor blackColor];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(18, 24, self.view.bounds.size.width - 36, 30)];
    title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    title.backgroundColor = [UIColor clearColor];
    title.textColor = [UIColor blackColor];
    title.font = [UIFont boldSystemFontOfSize:20.0];
    title.text = @"Sign in with yt2009";
    [self.view addSubview:title];
    [title release];

    _instructions = [[UILabel alloc] initWithFrame:CGRectMake(18, 65, self.view.bounds.size.width - 36, 94)];
    _instructions.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _instructions.backgroundColor = [UIColor clearColor];
    _instructions.textColor = NPLoginRGB(85, 85, 85);
    _instructions.font = [UIFont systemFontOfSize:14.0];
    _instructions.numberOfLines = 5;
    _instructions.text = @"This login uses the yt2009 device authorization flow. Start below, then open the authorization page on a computer or another phone.";
    [self.view addSubview:_instructions];

    _startButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _startButton.frame = CGRectMake(18, 174, self.view.bounds.size.width - 36, 42);
    _startButton.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_startButton setTitle:@"Start login" forState:UIControlStateNormal];
    [_startButton addTarget:self action:@selector(startTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_startButton];

    _codeLabel = [[UILabel alloc] initWithFrame:CGRectMake(18, 231, self.view.bounds.size.width - 36, 55)];
    _codeLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _codeLabel.backgroundColor = NPLoginRGB(242, 242, 242);
    _codeLabel.textColor = NPLoginRGB(52, 184, 224);
    _codeLabel.font = [UIFont boldSystemFontOfSize:22.0];
    _codeLabel.textAlignment = UITextAlignmentCenter;
    _codeLabel.text = @"";
    [self.view addSubview:_codeLabel];

    _openButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _openButton.frame = CGRectMake(18, 300, self.view.bounds.size.width - 36, 40);
    _openButton.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_openButton setTitle:@"Open authorization page" forState:UIControlStateNormal];
    [_openButton addTarget:self action:@selector(openTapped) forControlEvents:UIControlEventTouchUpInside];
    _openButton.hidden = YES;
    [self.view addSubview:_openButton];

    _checkButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _checkButton.frame = CGRectMake(18, 348, self.view.bounds.size.width - 36, 40);
    _checkButton.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_checkButton setTitle:@"I've authorized — check" forState:UIControlStateNormal];
    [_checkButton addTarget:self action:@selector(checkTapped) forControlEvents:UIControlEventTouchUpInside];
    _checkButton.hidden = YES;
    [self.view addSubview:_checkButton];

    _activity = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _activity.center = CGPointMake(self.view.bounds.size.width / 2.0, 420);
    _activity.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _activity.hidden = YES;
    [self.view addSubview:_activity];

    UILabel *warning = [[UILabel alloc] initWithFrame:CGRectMake(18, 410, self.view.bounds.size.width - 36, 65)];
    warning.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    warning.backgroundColor = [UIColor clearColor];
    warning.textColor = NPLoginRGB(115, 115, 115);
    warning.font = [UIFont systemFontOfSize:11.0];
    warning.numberOfLines = 3;
    warning.text = @"Only authorize on an instance you trust. The selected yt2009 server receives the account session token.";
    [self.view addSubview:warning];
    [warning release];
}

- (void)startTapped {
    _startButton.enabled = NO;
    _activity.hidden = NO;
    [_activity startAnimating];
    [self performSelectorInBackground:@selector(startLoginThread) withObject:nil];
}

- (void)startLoginThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSDictionary *info = [[NPAPIClient sharedClient] startLogin];
    NSDictionary *safe = (info == nil ? (id)[NSNull null] : (id)[info copy]);
    [self performSelectorOnMainThread:@selector(startLoginFinished:) withObject:safe waitUntilDone:NO];
    if (info != nil) [safe release];
    [pool drain];
}

- (void)startLoginFinished:(id)info {
    [_activity stopAnimating];
    _activity.hidden = YES;
    _startButton.enabled = YES;
    if (info == [NSNull null]) {
        _instructions.text = @"Could not start login. Check the instance list or try updating API instances in Settings.";
        return;
    }
    [_loginInfo release];
    _loginInfo = [info copy];
    _codeLabel.text = [_loginInfo objectForKey:@"code"];
    _openButton.hidden = NO;
    _checkButton.hidden = NO;
    _instructions.text = @"Open the authorization page on a modern device or computer. Enter the device code below, approve access, then return here and check the login status.";
}

- (void)openTapped {
    NSString *url = [_loginInfo objectForKey:@"url"];
    if ([url length] > 0) [[UIApplication sharedApplication] openURL:[NSURL URLWithString:url]];
}

- (void)checkTapped {
    if (_checking) return;
    _checking = YES;
    _checkButton.enabled = NO;
    _activity.hidden = NO;
    [_activity startAnimating];
    [self performSelectorInBackground:@selector(checkLoginThread) withObject:nil];
}

- (void)checkLoginThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    BOOL success = [[NPAPIClient sharedClient] checkLoginStatus];
    [self performSelectorOnMainThread:@selector(checkLoginFinished:) withObject:[NSNumber numberWithBool:success] waitUntilDone:NO];
    [pool drain];
}

- (void)checkLoginFinished:(NSNumber *)success {
    _checking = NO;
    _checkButton.enabled = YES;
    [_activity stopAnimating];
    _activity.hidden = YES;
    if ([success boolValue]) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Login complete"
            message:@"Your yt2009 session has been saved on this device."
            delegate:self cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show];
        [alert release];
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Not authorized yet"
            message:@"The server has not confirmed the device login. Approve the code and try again."
            delegate:nil cancelButtonTitle:@"OK" otherButtonTitles:nil];
        [alert show];
        [alert release];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    (void)alertView; (void)buttonIndex;
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)dealloc {
    [_instructions release];
    [_codeLabel release];
    [_activity release];
    [_loginInfo release];
    [super dealloc];
}
@end
