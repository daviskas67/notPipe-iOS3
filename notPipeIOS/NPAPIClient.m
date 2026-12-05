#import "NPAPIClient.h"
#import "NPJSON.h"

static NSString *NPString(id value) {
    if (value == nil || value == [NSNull null]) return nil;
    if ([value isKindOfClass:[NSString class]]) return value;
    if ([value respondsToSelector:@selector(stringValue)]) return [value stringValue];
    return [value description];
}

static NSArray *NPArray(id value, NSArray *keys) {
    if ([value isKindOfClass:[NSArray class]]) return value;
    if ([value isKindOfClass:[NSDictionary class]]) {
        NSUInteger i;
        for (i = 0; i < [keys count]; i++) {
            id candidate = [value objectForKey:[keys objectAtIndex:i]];
            if ([candidate isKindOfClass:[NSArray class]]) return candidate;
        }
    }
    return [NSArray array];
}

static NSString *NPFirstString(NSDictionary *dictionary, NSArray *keys) {
    NSUInteger i;
    for (i = 0; i < [keys count]; i++) {
        NSString *s = NPString([dictionary objectForKey:[keys objectAtIndex:i]]);
        if ([s length] > 0) return s;
    }
    return nil;
}

static NSString *NPEncode(NSString *value) {
    if (value == nil) return @"";
    return [value stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
}

static NSString *NPCleanBase(NSString *base) {
    if (base == nil) return @"";
    NSString *value = [base stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([value hasSuffix:@"/"]) value = [value substringToIndex:[value length] - 1];
    return value;
}

static NSString *NPBaseURL(NSString *base, NSString *path) {
    NSString *clean = NPCleanBase(base);
    if ([path hasPrefix:@"/"]) return [clean stringByAppendingString:path];
    return [NSString stringWithFormat:@"%@/%@", clean, path];
}

static NSString *NPParseOnBase(NSString *base, NSString *raw) {
    if ([raw length] == 0) return nil;
    if ([raw hasPrefix:@"//"]) raw = [@"https:" stringByAppendingString:raw];
    if ([raw hasPrefix:@"/"]) return NPBaseURL(base, raw);
    NSRange scheme = [raw rangeOfString:@"://"];
    if (scheme.location != NSNotFound) {
        NSUInteger start = scheme.location + scheme.length;
        NSRange slash = [raw rangeOfString:@"/" options:0 range:NSMakeRange(start, [raw length] - start)];
        if (slash.location != NSNotFound) return NPBaseURL(base, [raw substringFromIndex:slash.location]);
        return NPCleanBase(base);
    }
    return raw;
}

static NSString *NPExtractID(NSString *raw) {
    if ([raw length] == 0) return nil;
    NSRange v = [raw rangeOfString:@"v="];
    if (v.location != NSNotFound) {
        NSString *part = [raw substringFromIndex:v.location + 2];
        NSRange amp = [part rangeOfString:@"&"];
        if (amp.location != NSNotFound) part = [part substringToIndex:amp.location];
        NSRange hash = [part rangeOfString:@"#"];
        if (hash.location != NSNotFound) part = [part substringToIndex:hash.location];
        return part;
    }
    NSRange shortPath = [raw rangeOfString:@"youtu.be/"];
    if (shortPath.location != NSNotFound) {
        NSString *part = [raw substringFromIndex:shortPath.location + 9];
        NSRange cut = [part rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"?&#/"]];
        if (cut.location != NSNotFound) part = [part substringToIndex:cut.location];
        return part;
    }
    NSArray *parts = [raw componentsSeparatedByString:@"/"];
    NSString *last = [parts lastObject];
    if ([last length] == 0 && [parts count] > 1) last = [parts objectAtIndex:[parts count] - 2];
    if ([last hasPrefix:@"v="]) last = [last substringFromIndex:2];
    return last;
}

static NSString *NPFormatDuration(id raw) {
    NSString *value = NPString(raw);
    if ([value length] == 0) return @"";
    if ([value rangeOfString:@":"].location != NSNotFound) return value;
    NSInteger seconds = [value intValue];
    if (seconds <= 0) return value;
    NSInteger hours = seconds / 3600;
    NSInteger minutes = (seconds % 3600) / 60;
    NSInteger remainder = seconds % 60;
    if (hours > 0) return [NSString stringWithFormat:@"%ld:%02ld:%02ld", (long)hours, (long)minutes, (long)remainder];
    return [NSString stringWithFormat:@"%ld:%02ld", (long)minutes, (long)remainder];
}

static NSString *NPFormatViews(id value) {
    NSString *raw = NPString(value);
    if ([raw length] == 0 || [raw isEqualToString:@"-1"]) return @"";
    long long n = [raw longLongValue];
    if (n <= 0) return raw;
    if (n >= 1000000000LL) return [NSString stringWithFormat:@"%.1fB", (double)n / 1000000000.0];
    if (n >= 1000000LL) return [NSString stringWithFormat:@"%.1fM", (double)n / 1000000.0];
    if (n >= 1000LL) return [NSString stringWithFormat:@"%.1fK", (double)n / 1000.0];
    return raw;
}

static NSString *NPDateText(id value) {
    NSString *raw = NPString(value);
    if ([raw length] == 0) return @"";
    long long timestamp = [raw longLongValue];
    if (timestamp > 100000000000LL) timestamp /= 1000LL;
    if (timestamp > 1000000000LL) {
        NSDate *date = [NSDate dateWithTimeIntervalSince1970:(NSTimeInterval)timestamp];
        NSDateFormatter *formatter = [[[NSDateFormatter alloc] init] autorelease];
        [formatter setDateStyle:NSDateFormatterMediumStyle];
        [formatter setTimeStyle:NSDateFormatterNoStyle];
        return [formatter stringFromDate:date];
    }
    return raw;
}

static NSString *NPHTMLClean(NSString *text) {
    if ([text length] == 0) return @"";
    NSString *s = [text stringByReplacingOccurrencesOfString:@"<br>" withString:@"\n"];
    s = [s stringByReplacingOccurrencesOfString:@"<br/>" withString:@"\n"];
    s = [s stringByReplacingOccurrencesOfString:@"<br />" withString:@"\n"];
    NSArray *entities = [NSArray arrayWithObjects:
        [NSArray arrayWithObjects:@"&amp;", @"&", nil],
        [NSArray arrayWithObjects:@"&quot;", @"\"", nil],
        [NSArray arrayWithObjects:@"&#39;", @"'", nil],
        [NSArray arrayWithObjects:@"&lt;", @"<", nil],
        [NSArray arrayWithObjects:@"&gt;", @">", nil],
        [NSArray arrayWithObjects:@"&nbsp;", @" ", nil], nil];
    NSUInteger i;
    for (i = 0; i < [entities count]; i++) {
        NSArray *pair = [entities objectAtIndex:i];
        s = [s stringByReplacingOccurrencesOfString:[pair objectAtIndex:0] withString:[pair objectAtIndex:1]];
    }
    return s;
}

static NSString *NPThumbFromArray(id value, NSUInteger preferred) {
    if (![value isKindOfClass:[NSArray class]] || [value count] == 0) return nil;
    NSUInteger index = (preferred < [value count] ? preferred : 0);
    id item = [value objectAtIndex:index];
    if ([item isKindOfClass:[NSDictionary class]]) return NPString([item objectForKey:@"url"]);
    return NPString(item);
}

static NSString *NPProxyURL(NSString *base, NSString *url) {
    if ([url length] == 0) return nil;
    return NPBaseURL(base, [NSString stringWithFormat:@"/api/proxy?url=%@", NPEncode(url)]);
}

static NSDictionary *NPVideoFromRaw(NSDictionary *raw, NSString *provider, NSString *base, NSString *proxy) {
    if (![raw isKindOfClass:[NSDictionary class]]) return nil;
    NSString *videoID = nil;
    NSString *title = nil;
    NSString *thumb = nil;
    NSString *channel = nil;
    NSString *channelID = nil;
    NSString *channelThumb = nil;
    NSString *duration = nil;
    NSString *views = nil;
    NSString *published = nil;

    if ([provider isEqualToString:@"invidious"]) {
        videoID = NPFirstString(raw, [NSArray arrayWithObjects:@"videoId", @"video_id", @"id", nil]);
        title = NPFirstString(raw, [NSArray arrayWithObjects:@"title", nil]);
        thumb = NPThumbFromArray([raw objectForKey:@"videoThumbnails"], 4);
        if (thumb == nil) thumb = NPFirstString(raw, [NSArray arrayWithObjects:@"thumbnail", @"thumbnailUrl", nil]);
        thumb = NPParseOnBase(base, thumb);
        channel = NPFirstString(raw, [NSArray arrayWithObjects:@"author", nil]);
        channelID = NPFirstString(raw, [NSArray arrayWithObjects:@"authorId", nil]);
        channelThumb = NPParseOnBase([base stringByAppendingString:@"/ggpht"], NPThumbFromArray([raw objectForKey:@"authorThumbnails"], 2));
        duration = NPFormatDuration([raw objectForKey:@"lengthSeconds"]);
        views = NPFormatViews([raw objectForKey:@"viewCount"]);
        published = NPDateText([raw objectForKey:@"published"]);
    } else if ([provider isEqualToString:@"piped"]) {
        videoID = NPExtractID(NPFirstString(raw, [NSArray arrayWithObjects:@"url", @"videoId", @"id", nil]));
        title = NPFirstString(raw, [NSArray arrayWithObjects:@"title", nil]);
        channel = NPFirstString(raw, [NSArray arrayWithObjects:@"uploaderName", @"uploader", @"author", nil]);
        channelID = NPExtractID(NPFirstString(raw, [NSArray arrayWithObjects:@"uploaderUrl", @"channelUrl", @"channelId", nil]));
        channelThumb = NPFirstString(raw, [NSArray arrayWithObjects:@"uploaderAvatar", @"avatarUrl", nil]);
        if (channelThumb != nil) {
            channelThumb = [channelThumb stringByReplacingOccurrencesOfString:@"-no-rw?host=" withString:@"-no-rj?host="];
            if (proxy != nil) channelThumb = NPParseOnBase(proxy, [channelThumb stringByAppendingString:@"&rewrite=false"]);
        }
        thumb = NPFirstString(raw, [NSArray arrayWithObjects:@"thumbnail", @"thumbnailUrl", nil]);
        if ([videoID length] > 0 && proxy != nil)
            thumb = NPBaseURL(proxy, [NSString stringWithFormat:@"/vi/%@/mqdefault.jpg?host=i.ytimg.com&rewrite=false", videoID]);
        duration = NPFormatDuration([raw objectForKey:@"duration"]);
        views = NPFormatViews([raw objectForKey:@"views"]);
        published = NPDateText([raw objectForKey:@"uploaded"]);
    } else if ([provider isEqualToString:@"typetype"]) {
        videoID = NPExtractID(NPFirstString(raw, [NSArray arrayWithObjects:@"id", @"videoId", nil]));
        title = NPFirstString(raw, [NSArray arrayWithObjects:@"title", nil]);
        channel = NPFirstString(raw, [NSArray arrayWithObjects:@"uploaderName", @"author", nil]);
        channelID = NPExtractID(NPFirstString(raw, [NSArray arrayWithObjects:@"uploaderUrl", @"channelId", nil]));
        thumb = NPFirstString(raw, [NSArray arrayWithObjects:@"thumbnailUrl", @"thumbnail", nil]);
        channelThumb = NPFirstString(raw, [NSArray arrayWithObjects:@"uploaderAvatarUrl", @"avatarUrl", nil]);
        if (thumb != nil) thumb = NPProxyURL(base, thumb);
        if (channelThumb != nil) channelThumb = NPProxyURL(base, channelThumb);
        duration = NPFormatDuration([raw objectForKey:@"duration"]);
        views = NPFormatViews([raw objectForKey:@"viewCount"]);
        published = NPDateText([raw objectForKey:@"uploaded"]);
    } else if ([provider isEqualToString:@"ytapilegacy"]) {
        videoID = NPFirstString(raw, [NSArray arrayWithObjects:@"video_id", @"videoId", @"id", nil]);
        title = NPFirstString(raw, [NSArray arrayWithObjects:@"title", nil]);
        thumb = NPParseOnBase(base, NPFirstString(raw, [NSArray arrayWithObjects:@"thumbnail", nil]));
        channel = NPFirstString(raw, [NSArray arrayWithObjects:@"author", @"channel", nil]);
        channelID = NPFirstString(raw, [NSArray arrayWithObjects:@"channel_id", @"channelId", @"channel_custom_url", nil]);
        channelThumb = NPParseOnBase(base, NPFirstString(raw, [NSArray arrayWithObjects:@"channel_thumbnail", @"author_thumbnail", nil]));
        duration = NPFormatDuration(NPFirstString(raw, [NSArray arrayWithObjects:@"duration", @"length_seconds", nil]));
        views = NPFormatViews(NPFirstString(raw, [NSArray arrayWithObjects:@"views", @"view_count", nil]));
        published = NPDateText(NPFirstString(raw, [NSArray arrayWithObjects:@"published_at", @"published", nil]));
    } else if ([provider isEqualToString:@"yt2009"]) {
        videoID = NPFirstString(raw, [NSArray arrayWithObjects:@"id", @"video_id", nil]);
        title = NPFirstString(raw, [NSArray arrayWithObjects:@"title", nil]);
        thumb = NPParseOnBase(base, NPFirstString(raw, [NSArray arrayWithObjects:@"thumbnail", nil]));
        channel = NPFirstString(raw, [NSArray arrayWithObjects:@"channel", @"author", nil]);
        channelID = NPFirstString(raw, [NSArray arrayWithObjects:@"channelID", @"channel_id", nil]);
        channelThumb = NPParseOnBase(base, NPFirstString(raw, [NSArray arrayWithObjects:@"channelThumbnail", nil]));
        duration = NPFormatDuration([raw objectForKey:@"duration"]);
        views = NPFormatViews([raw objectForKey:@"views"]);
        published = NPDateText([raw objectForKey:@"published"]);
    }

    videoID = NPExtractID(videoID);
    if ([videoID length] == 0 || [title length] == 0) return nil;
    if ([thumb length] == 0) thumb = [NSString stringWithFormat:@"https://i.ytimg.com/vi/%@/mqdefault.jpg", videoID];
    if ([channel length] == 0) channel = @"";
    if ([channelID length] == 0) channelID = @"";
    if ([channelThumb length] == 0) channelThumb = @"";

    return [NSDictionary dictionaryWithObjectsAndKeys:
        videoID, @"id", title, @"title", thumb, @"thumbnail",
        channel, @"channel", channelID, @"channelID",
        channelThumb, @"channelThumbnail",
        (duration == nil ? @"" : duration), @"duration",
        (views == nil ? @"" : views), @"views",
        (published == nil ? @"" : published), @"published",
        provider, @"provider", base, @"instance", nil];
}

static NSString *NPHTMLValue(NSString *source, NSString *marker, NSString *endMarker) {
    if ([source length] == 0 || [marker length] == 0) return nil;
    NSRange start = [source rangeOfString:marker];
    if (start.location == NSNotFound) return nil;
    NSUInteger after = start.location + start.length;
    NSRange end = [source rangeOfString:endMarker options:0 range:NSMakeRange(after, [source length] - after)];
    if (end.location == NSNotFound) return nil;
    return [source substringWithRange:NSMakeRange(after, end.location - after)];
}

static NSArray *NPParseYt2009VideoCells(NSString *html, NSString *base) {
    NSMutableArray *result = [NSMutableArray array];
    if ([html length] == 0) return result;
    NSUInteger cursor = 0;
    while (cursor < [html length]) {
        NSRange start = [html rangeOfString:@"<div class=\"video-cell" options:0 range:NSMakeRange(cursor, [html length] - cursor)];
        if (start.location == NSNotFound) break;
        NSRange next = [html rangeOfString:@"<div class=\"video-cell" options:0 range:NSMakeRange(start.location + 10, [html length] - start.location - 10)];
        NSUInteger end = (next.location == NSNotFound ? [html length] : next.location);
        NSString *block = [html substringWithRange:NSMakeRange(start.location, end - start.location)];
        NSString *videoID = NPHTMLValue(block, @"data-id=\"", @"\"");
        NSString *duration = NPHTMLValue(block, @"class=\"video-time\"", @"</a>");
        if (duration != nil) {
            NSRange gt = [duration rangeOfString:@">" options:NSBackwardsSearch];
            if (gt.location != NSNotFound) duration = [duration substringFromIndex:gt.location + 1];
        }
        NSString *title = NPHTMLValue(block, @"class=\"video-short-title\"", @"</a>");
        if (title != nil) {
            NSRange gt = [title rangeOfString:@">" options:NSBackwardsSearch];
            if (gt.location != NSNotFound) title = [title substringFromIndex:gt.location + 1];
        }
        NSString *views = NPHTMLValue(block, @"class=\"video-view-count\">", @"</span>");
        NSString *channelHref = NPHTMLValue(block, @"video-username", @">");
        NSString *channel = NPHTMLValue(block, @"video-username", @"</a>");
        if (channel != nil) {
            NSRange gt = [channel rangeOfString:@">" options:NSBackwardsSearch];
            if (gt.location != NSNotFound) channel = [channel substringFromIndex:gt.location + 1];
        }
        videoID = NPHTMLClean(videoID);
        title = NPHTMLClean(title);
        channel = NPHTMLClean(channel);
        channelHref = NPHTMLClean(channelHref);
        if ([videoID length] > 0 && [title length] > 0) {
            NSString *channelID = NPExtractID(channelHref);
            NSDictionary *video = [NSDictionary dictionaryWithObjectsAndKeys:
                videoID, @"id", title, @"title",
                NPBaseURL(base, [NSString stringWithFormat:@"/thumb_proxy?v=%@", videoID]), @"thumbnail",
                (channel == nil ? @"" : channel), @"channel",
                (channelID == nil ? @"" : channelID), @"channelID",
                NPBaseURL(base, [NSString stringWithFormat:@"/minipicty?channel=%@", (channelID == nil ? @"" : channelID)]), @"channelThumbnail",
                NPFormatDuration(duration), @"duration",
                NPFormatViews(views), @"views",
                @"yt2009", @"provider", base, @"instance", nil];
            [result addObject:video];
        }
        cursor = end;
    }
    return result;
}

@implementation NPAPIClient

+ (NPAPIClient *)sharedClient {
    static NPAPIClient *client = nil;
    if (client == nil) client = [[NPAPIClient alloc] init];
    return client;
}

- (id)init {
    if ((self = [super init])) {
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        _invidious = [[defaults arrayForKey:@"np_invidious"] retain];
        _piped = [[defaults arrayForKey:@"np_piped"] retain];
        _typetype = [[defaults arrayForKey:@"np_typetype"] retain];
        _ytapi = [[defaults arrayForKey:@"np_ytapilegacy"] retain];
        _yt2009 = [[defaults arrayForKey:@"np_yt2009"] retain];
        if (_invidious == nil) _invidious = [[NSArray alloc] init];
        if (_piped == nil) _piped = [[NSArray alloc] init];
        if (_typetype == nil) _typetype = [[NSArray alloc] init];
        if (_yt2009 == nil) _yt2009 = [[NSArray alloc] init];
        if (_ytapi == nil || [_ytapi count] == 0) {
            [_ytapi release];
            _ytapi = [[NSArray alloc] initWithObjects:@"http://45.132.96.44:2823", nil];
        }
        _instancesURL = [[defaults stringForKey:@"np_instances_url"] retain];
        if (_instancesURL == nil || [_instancesURL isEqualToString:@"http://144.31.189.129/notPipe.json"]) {
            [_instancesURL release];
            _instancesURL = [@"http://85.113.51.159/notPipe.json" retain];
            [defaults setObject:_instancesURL forKey:@"np_instances_url"];
            [defaults synchronize];
        }
        _preferredQuality = [[defaults stringForKey:@"np_quality"] retain];
        if (_preferredQuality == nil) _preferredQuality = [@"360" retain];
    }
    return self;
}

- (void)dealloc {
    [_invidious release]; [_piped release]; [_typetype release];
    [_ytapi release]; [_yt2009 release];
    [_instancesURL release]; [_preferredQuality release];
    [super dealloc];
}

- (NSData *)dataFromURL:(NSString *)url method:(NSString *)method body:(NSData *)body headers:(NSDictionary *)headers timeout:(NSTimeInterval)timeout status:(NSInteger *)statusOut {
    if ([url length] == 0) return nil;
    NSURL *nsurl = [NSURL URLWithString:url];
    if (nsurl == nil) return nil;
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:nsurl
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:timeout];
    [request setHTTPMethod:(method == nil ? @"GET" : method)];
    [request setValue:@"notPipe-iOS/0.2 (iPhone OS 3; ARMv6/ARMv7)" forHTTPHeaderField:@"User-Agent"];
    [request setValue:@"application/json, text/plain, text/html, */*" forHTTPHeaderField:@"Accept"];
    if (body != nil && [method isEqualToString:@"POST"])
        [request setValue:@"application/json; charset=utf-8" forHTTPHeaderField:@"Content-Type"];
    if (headers != nil) {
        NSEnumerator *enumerator = [headers keyEnumerator];
        id key;
        while ((key = [enumerator nextObject]) != nil)
            [request setValue:[headers objectForKey:key] forHTTPHeaderField:key];
    }
    if (body != nil) [request setHTTPBody:body];
    NSURLResponse *response = nil;
    NSError *error = nil;
    NSData *data = [NSURLConnection sendSynchronousRequest:request returningResponse:&response error:&error];
    NSInteger status = 0;
    if ([response isKindOfClass:[NSHTTPURLResponse class]]) status = [(NSHTTPURLResponse *)response statusCode];
    if (statusOut != NULL) *statusOut = status;
    if (error != nil && status == 0) return nil;
    if (status >= 400) return nil;
    return data;
}

- (id)jsonFromURL:(NSString *)url method:(NSString *)method body:(NSString *)body headers:(NSDictionary *)headers timeout:(NSTimeInterval)timeout {
    NSData *bodyData = (body == nil ? nil : [body dataUsingEncoding:NSUTF8StringEncoding]);
    NSData *data = [self dataFromURL:url method:method body:bodyData headers:headers timeout:timeout status:NULL];
    return [NPJSONParser objectFromData:data];
}

- (NSString *)textFromURL:(NSString *)url method:(NSString *)method body:(NSString *)body headers:(NSDictionary *)headers timeout:(NSTimeInterval)timeout {
    NSData *bodyData = (body == nil ? nil : [body dataUsingEncoding:NSUTF8StringEncoding]);
    NSData *data = [self dataFromURL:url method:method body:bodyData headers:headers timeout:timeout status:NULL];
    if (data == nil) return nil;
    return [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease];
}

- (NSArray *)providers {
    NSMutableArray *result = [NSMutableArray array];
    NSArray *types = [NSArray arrayWithObjects:@"invidious", @"piped", @"typetype", @"ytapilegacy", @"yt2009", nil];
    NSArray *lists = [NSArray arrayWithObjects:_invidious, _piped, _typetype, _ytapi, _yt2009, nil];
    NSUInteger i, j;
    for (i = 0; i < [types count]; i++) {
        NSArray *list = [lists objectAtIndex:i];
        for (j = 0; j < [list count]; j++) {
            NSString *raw = NPString([list objectAtIndex:j]);
            if ([raw length] == 0) continue;
            NSArray *parts = [raw componentsSeparatedByString:@","];
            NSString *base = NPCleanBase([parts objectAtIndex:0]);
            NSString *proxy = (i == 1 && [parts count] > 1 ? NPCleanBase([parts objectAtIndex:1]) : base);
            if ([base length] == 0) continue;
            [result addObject:[NSDictionary dictionaryWithObjectsAndKeys:
                [types objectAtIndex:i], @"type", base, @"base",
                (proxy == nil ? base : proxy), @"proxy", nil]];
        }
    }
    return result;
}

- (NSArray *)providersPrioritizingItem:(NSDictionary *)item {
    NSArray *all = [self providers];
    NSString *type = [item objectForKey:@"provider"];
    NSString *base = [item objectForKey:@"instance"];
    NSMutableArray *ordered = [NSMutableArray array];
    NSUInteger i;
    for (i = 0; i < [all count]; i++) {
        NSDictionary *provider = [all objectAtIndex:i];
        if ([[provider objectForKey:@"type"] isEqualToString:type] &&
            (base == nil || [[provider objectForKey:@"base"] isEqualToString:base]))
            [ordered addObject:provider];
    }
    for (i = 0; i < [all count]; i++) {
        NSDictionary *provider = [all objectAtIndex:i];
        if (![ordered containsObject:provider]) [ordered addObject:provider];
    }
    return ordered;
}

- (void)setInstancesURL:(NSString *)url {
    NSString *clean = [url stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([clean length] == 0) return;
    [_instancesURL release];
    _instancesURL = [clean copy];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:_instancesURL forKey:@"np_instances_url"];
    [defaults synchronize];
}

- (BOOL)refreshInstances {
    NSArray *mirrors = [NSArray arrayWithObjects:
        @"http://85.113.51.159/notPipe.json",
        @"http://femboy.email/notPipe.json",
        @"http://notpipe.dolbaeb.me/notPipe.json",
        @"http://notpipe2.dolbaeb.me/notPipe.json", nil];
    NSMutableArray *attempts = [NSMutableArray array];
    if ([_instancesURL length] > 0) [attempts addObject:_instancesURL];
    NSUInteger m;
    for (m = 0; m < [mirrors count]; m++)
        if (![attempts containsObject:[mirrors objectAtIndex:m]]) [attempts addObject:[mirrors objectAtIndex:m]];

    NSDictionary *object = nil;
    NSString *workingURL = nil;
    NSUInteger i;
    for (i = 0; i < [attempts count]; i++) {
        NSString *candidate = [attempts objectAtIndex:i];
        id response = [self jsonFromURL:candidate method:@"GET" body:nil headers:nil timeout:18.0];
        if (![response isKindOfClass:[NSDictionary class]]) continue;
        id inv = [response objectForKey:@"invidious"];
        id yt = [response objectForKey:@"yt2009"];
        id piped = [response objectForKey:@"piped"];
        id legacy = [response objectForKey:@"ytapilegacy"];
        if (![inv isKindOfClass:[NSArray class]] ||
            ![yt isKindOfClass:[NSArray class]] ||
            ![piped isKindOfClass:[NSArray class]] ||
            ![legacy isKindOfClass:[NSArray class]]) continue;
        object = response;
        workingURL = candidate;
        break;
    }
    if (object == nil) return NO;

    id inv = [object objectForKey:@"invidious"];
    id yt = [object objectForKey:@"yt2009"];
    id piped = [object objectForKey:@"piped"];
    id type = [object objectForKey:@"typetype"];
    id legacy = [object objectForKey:@"ytapilegacy"];

    [_invidious release]; _invidious = [inv copy];
    [_yt2009 release]; _yt2009 = [yt copy];
    [_piped release]; _piped = [piped copy];
    [_ytapi release]; _ytapi = [legacy copy];
    [_typetype release];
    _typetype = ([type isKindOfClass:[NSArray class]] ? [type copy] : [[NSArray alloc] init]);
    if ([_ytapi count] == 0) {
        [_ytapi release];
        _ytapi = [[NSArray alloc] initWithObjects:@"http://45.132.96.44:2823", nil];
    }
    [_instancesURL release];
    _instancesURL = [workingURL copy];

    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:_invidious forKey:@"np_invidious"];
    [defaults setObject:_yt2009 forKey:@"np_yt2009"];
    [defaults setObject:_piped forKey:@"np_piped"];
    [defaults setObject:_ytapi forKey:@"np_ytapilegacy"];
    [defaults setObject:_typetype forKey:@"np_typetype"];
    [defaults setObject:_instancesURL forKey:@"np_instances_url"];
    [defaults setObject:[NSDate date] forKey:@"np_last_update"];
    [defaults synchronize];
    return YES;
}

- (NSArray *)normalizedVideosFromObject:(id)object provider:(NSString *)provider base:(NSString *)base proxy:(NSString *)proxy {
    NSArray *items = NPArray(object, [NSArray arrayWithObjects:@"videos", @"items", @"relatedStreams", @"recommendedVideos", @"results", nil]);
    NSMutableArray *videos = [NSMutableArray array];
    NSUInteger i;
    for (i = 0; i < [items count]; i++) {
        NSDictionary *video = NPVideoFromRaw([items objectAtIndex:i], provider, base, proxy);
        if (video != nil) [videos addObject:video];
    }
    return videos;
}

- (NSArray *)popularVideos {
    static NSArray *playlists = nil;
    if (playlists == nil) playlists = [[NSArray alloc] initWithObjects:
        @"OLXuPDPDe3URMWBdmS4_jxdqVF08DAlAXWQ", @"OLd7LoUR1ndxIsyTJ_5pK4tvrWBcvkewBLg",
        @"OLNUaVf-BhE20xpEEdOmnxF6oyKQwpN1tBQ", @"OLUZ2nAWnPVwwoXomaTvbFi1Cje8td4Z0zg",
        @"OLewrgOzMLeOADYzQ1ewNeqtPlJP20RE_Zg", @"OLbXum44nJ19cZmR7GxDm5rF_Nj_coRoO5g",
        @"OLPPB3977IfFUtPW8213fFOsf2lmAWfahDg", @"OLZyZj8vWFMkIOGlFzyKuFlLA2PY42VhRuA", nil];
    NSUInteger selected = (NSUInteger)(([[NSDate date] timeIntervalSince1970] / 60.0)) % [playlists count];
    NSString *playlist = [playlists objectAtIndex:selected];
    NSArray *providers = [self providers];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *proxy = [p objectForKey:@"proxy"];
        NSString *url = nil;
        id object = nil;
        if ([type isEqualToString:@"ytapilegacy"]) {
            url = NPBaseURL(base, @"/get_top_videos.php");
            object = [self jsonFromURL:url method:@"GET" body:nil headers:nil timeout:22.0];
        } else if ([type isEqualToString:@"invidious"]) {
            url = NPBaseURL(base, [NSString stringWithFormat:@"/api/v1/playlists/%@", playlist]);
            object = [self jsonFromURL:url method:@"GET" body:nil headers:nil timeout:22.0];
        } else if ([type isEqualToString:@"piped"]) {
            url = NPBaseURL(base, [NSString stringWithFormat:@"/playlists/%@", playlist]);
            object = [self jsonFromURL:url method:@"GET" body:nil headers:nil timeout:22.0];
        } else {
            continue;
        }
        NSArray *videos = [self normalizedVideosFromObject:object provider:type base:base proxy:proxy];
        if ([videos count] > 0) return videos;
    }
    return [NSArray array];
}

- (NSArray *)searchVideos:(NSString *)query {
    if ([query length] == 0) return [self popularVideos];
    NSArray *providers = [self providers];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *proxy = [p objectForKey:@"proxy"];
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/api/v1/search?q=%@&type=video", NPEncode(query)]);
        else if ([type isEqualToString:@"piped"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/search?q=%@&filter=videos", NPEncode(query)]);
        else if ([type isEqualToString:@"typetype"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/api/search?q=%@&service=0", NPEncode(query)]);
        else if ([type isEqualToString:@"ytapilegacy"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/get_search_videos.php?query=%@", NPEncode(query)]);
        else continue;
        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil timeout:25.0];
        NSArray *videos = [self normalizedVideosFromObject:object provider:type base:base proxy:proxy];
        if ([videos count] > 0) return videos;
    }
    return [NSArray array];
}

- (NSArray *)searchSuggestions:(NSString *)query {
    if ([query length] == 0) return [NSArray array];
    NSArray *providers = [self providers];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/api/v1/search/suggestions?q=%@", NPEncode(query)]);
        else if ([type isEqualToString:@"piped"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/suggestions?query=%@", NPEncode(query)]);
        else if ([type isEqualToString:@"typetype"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/api/suggestions?query=%@&service=0", NPEncode(query)]);
        else if ([type isEqualToString:@"ytapilegacy"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/get_search_suggestions.php?query=%@", NPEncode(query)]);
        else continue;
        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil timeout:12.0];
        NSArray *values = nil;
        if ([type isEqualToString:@"invidious"])
            values = NPArray(object, [NSArray arrayWithObject:@"suggestions"]);
        else if ([type isEqualToString:@"piped"] || [type isEqualToString:@"typetype"])
            values = ([object isKindOfClass:[NSArray class]] ? object : NPArray(object, [NSArray arrayWithObject:@"suggestions"]));
        else
            values = NPArray(object, [NSArray arrayWithObject:@"suggestions"]);
        NSMutableArray *result = [NSMutableArray array];
        NSUInteger j;
        for (j = 0; j < [values count]; j++) {
            id item = [values objectAtIndex:j];
            if ([item isKindOfClass:[NSArray class]] && [item count] > 0) item = [item objectAtIndex:0];
            NSString *s = NPString(item);
            if ([s length] > 0) [result addObject:s];
        }
        if ([result count] > 0) return result;
    }
    return [NSArray array];
}

- (NSDictionary *)videoDetailsForItem:(NSDictionary *)item {
    NSString *videoID = NPString([item objectForKey:@"id"]);
    NSArray *providers = [self providersPrioritizingItem:item];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *proxy = [p objectForKey:@"proxy"];
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/api/v1/videos/%@?local=true", NPEncode(videoID)]);
        else if ([type isEqualToString:@"piped"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/streams/%@", NPEncode(videoID)]);
        else if ([type isEqualToString:@"typetype"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/api/streams/youtube/sabr?url=%@", NPEncode([NSString stringWithFormat:@"https://www.youtube.com/watch?v=%@", videoID])]);
        else if ([type isEqualToString:@"ytapilegacy"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/get-ytvideo-info.php?video_id=%@", NPEncode(videoID)]);
        else continue;

        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil timeout:30.0];
        if (![object isKindOfClass:[NSDictionary class]]) continue;
        NSMutableDictionary *detail = [NSMutableDictionary dictionary];
        [detail setObject:type forKey:@"provider"];
        [detail setObject:base forKey:@"instance"];
        [detail setObject:videoID forKey:@"id"];
        [detail setObject:NPString([item objectForKey:@"title"]) == nil ? @"" : NPString([item objectForKey:@"title"]) forKey:@"title"];

        if ([type isEqualToString:@"invidious"]) {
            NSString *thumb = NPParseOnBase(base, NPThumbFromArray([object objectForKey:@"videoThumbnails"], 4));
            NSString *avatar = NPParseOnBase([base stringByAppendingString:@"/ggpht"], NPThumbFromArray([object objectForKey:@"authorThumbnails"], 2));
            [detail setObject:NPFirstString(object, [NSArray arrayWithObject:@"title"]) ?: @"" forKey:@"title"];
            [detail setObject:NPFirstString(object, [NSArray arrayWithObjects:@"author", nil]) ?: @"" forKey:@"author"];
            [detail setObject:NPFirstString(object, [NSArray arrayWithObjects:@"authorId", nil]) ?: @"" forKey:@"channelID"];
            [detail setObject:(avatar == nil ? @"" : avatar) forKey:@"channelThumbnail"];
            [detail setObject:(thumb == nil ? [item objectForKey:@"thumbnail"] : thumb) forKey:@"thumbnail"];
            [detail setObject:NPFormatDuration([object objectForKey:@"lengthSeconds"]) forKey:@"duration"];
            [detail setObject:NPFormatViews([object objectForKey:@"viewCount"]) forKey:@"views"];
            [detail setObject:NPDateText([object objectForKey:@"published"]) ?: @"" forKey:@"published"];
            [detail setObject:NPHTMLClean(NPFirstString(object, [NSArray arrayWithObjects:@"description", @"descriptionHtml", nil])) forKey:@"description"];
            [detail setObject:NPFormatViews([object objectForKey:@"likeCount"]) forKey:@"likes"];
            [detail setObject:NPFormatViews([object objectForKey:@"subCountText"]) forKey:@"subscribers"];
            NSArray *streams = NPArray(object, [NSArray arrayWithObject:@"formatStreams"]);
            if ([streams count] > 0 && [[streams objectAtIndex:0] isKindOfClass:[NSDictionary class]])
                [detail setObject:NPParseOnBase(base, NPString([[streams objectAtIndex:0] objectForKey:@"url"])) ?: @"" forKey:@"streamURL"];
            [detail setObject:[self normalizedVideosFromObject:object provider:type base:base proxy:proxy] forKey:@"related"];
        } else if ([type isEqualToString:@"piped"]) {
            NSString *avatar = NPFirstString(object, [NSArray arrayWithObjects:@"uploaderAvatar", @"avatarUrl", nil]);
            NSString *channelID = NPExtractID(NPFirstString(object, [NSArray arrayWithObjects:@"uploaderUrl", @"channelId", nil]));
            if (avatar != nil) {
                avatar = [avatar stringByReplacingOccurrencesOfString:@"-no-rw?host=" withString:@"-no-rj?host="];
                if (proxy != nil) avatar = NPParseOnBase(proxy, [avatar stringByAppendingString:@"&rewrite=false"]);
            }
            [detail setObject:NPFirstString(object, [NSArray arrayWithObjects:@"title", nil]) ?: @"" forKey:@"title"];
            [detail setObject:NPFirstString(object, [NSArray arrayWithObjects:@"uploader", @"uploaderName", nil]) ?: @"" forKey:@"author"];
            [detail setObject:(channelID == nil ? @"" : channelID) forKey:@"channelID"];
            [detail setObject:(avatar == nil ? @"" : avatar) forKey:@"channelThumbnail"];
            [detail setObject:[NSString stringWithFormat:@"%@/vi/%@/mqdefault.jpg?host=i.ytimg.com&rewrite=false", proxy, videoID] forKey:@"thumbnail"];
            [detail setObject:NPFormatDuration([object objectForKey:@"duration"]) forKey:@"duration"];
            [detail setObject:NPFormatViews([object objectForKey:@"views"]) forKey:@"views"];
            [detail setObject:NPDateText([object objectForKey:@"uploaded"]) ?: @"" forKey:@"published"];
            [detail setObject:NPHTMLClean(NPString([object objectForKey:@"description"])) forKey:@"description"];
            [detail setObject:NPFormatViews([object objectForKey:@"likes"]) forKey:@"likes"];
            [detail setObject:NPFormatViews([object objectForKey:@"uploaderSubscriberCount"]) forKey:@"subscribers"];
            NSArray *streams = NPArray(object, [NSArray arrayWithObject:@"videoStreams"]);
            NSString *streamURL = nil;
            if ([streams count] > 0) {
                NSInteger j;
                for (j = (NSInteger)[streams count] - 1; j >= 0; j--) {
                    id stream = [streams objectAtIndex:(NSUInteger)j];
                    if (![stream isKindOfClass:[NSDictionary class]]) continue;
                    if ([[stream objectForKey:@"videoOnly"] boolValue]) continue;
                    streamURL = NPString([stream objectForKey:@"url"]);
                    if ([streamURL length] > 0) break;
                }
                if (streamURL == nil && [streams count] > 0) streamURL = NPString([[streams lastObject] objectForKey:@"url"]);
            }
            if (streamURL != nil) [detail setObject:streamURL forKey:@"streamURL"];
            [detail setObject:[self normalizedVideosFromObject:object provider:type base:base proxy:proxy] forKey:@"related"];
        } else if ([type isEqualToString:@"typetype"]) {
            NSString *avatar = NPFirstString(object, [NSArray arrayWithObjects:@"uploaderAvatarUrl", @"avatarUrl", nil]);
            NSString *channelID = NPExtractID(NPFirstString(object, [NSArray arrayWithObjects:@"uploaderUrl", @"channelId", nil]));
            [detail setObject:NPFirstString(object, [NSArray arrayWithObjects:@"title", nil]) ?: @"" forKey:@"title"];
            [detail setObject:NPFirstString(object, [NSArray arrayWithObjects:@"uploaderName", nil]) ?: @"" forKey:@"author"];
            [detail setObject:(channelID == nil ? @"" : channelID) forKey:@"channelID"];
            [detail setObject:(avatar == nil ? @"" : NPProxyURL(base, avatar)) forKey:@"channelThumbnail"];
            [detail setObject:NPProxyURL(base, [NSString stringWithFormat:@"https://i.ytimg.com/vi/%@/mqdefault.jpg", videoID]) ?: @"" forKey:@"thumbnail"];
            [detail setObject:NPFormatDuration([object objectForKey:@"duration"]) forKey:@"duration"];
            [detail setObject:NPFormatViews([object objectForKey:@"viewCount"]) forKey:@"views"];
            [detail setObject:NPDateText([object objectForKey:@"uploaded"]) ?: @"" forKey:@"published"];
            [detail setObject:NPHTMLClean(NPString([object objectForKey:@"description"])) forKey:@"description"];
            [detail setObject:NPFormatViews([object objectForKey:@"likeCount"]) forKey:@"likes"];
            [detail setObject:NPFormatViews([object objectForKey:@"uploaderSubscriberCount"]) forKey:@"subscribers"];
            [detail setObject:[self normalizedVideosFromObject:object provider:type base:base proxy:proxy] forKey:@"related"];
        } else if ([type isEqualToString:@"ytapilegacy"]) {
            NSString *channelID = NPFirstString(object, [NSArray arrayWithObjects:@"channel_custom_url", @"channel_id", nil]);
            [detail setObject:NPFirstString(object, [NSArray arrayWithObjects:@"title", nil]) ?: @"" forKey:@"title"];
            [detail setObject:NPFirstString(object, [NSArray arrayWithObjects:@"author", nil]) ?: @"" forKey:@"author"];
            [detail setObject:(channelID == nil ? @"" : channelID) forKey:@"channelID"];
            [detail setObject:NPParseOnBase(base, NPFirstString(object, [NSArray arrayWithObjects:@"channel_thumbnail", nil])) ?: @"" forKey:@"channelThumbnail"];
            [detail setObject:NPParseOnBase(base, NPFirstString(object, [NSArray arrayWithObjects:@"thumbnail", nil])) ?: [item objectForKey:@"thumbnail"] forKey:@"thumbnail"];
            [detail setObject:NPFormatDuration(NPFirstString(object, [NSArray arrayWithObjects:@"duration", @"length_seconds", nil])) forKey:@"duration"];
            [detail setObject:NPFormatViews(NPFirstString(object, [NSArray arrayWithObjects:@"views", nil])) forKey:@"views"];
            [detail setObject:NPDateText(NPFirstString(object, [NSArray arrayWithObjects:@"published_at", nil])) ?: @"" forKey:@"published"];
            [detail setObject:NPHTMLClean(NPString([object objectForKey:@"description"])) forKey:@"description"];
            [detail setObject:NPFormatViews(NPFirstString(object, [NSArray arrayWithObjects:@"likes", nil])) forKey:@"likes"];
            [detail setObject:NPFormatViews(NPFirstString(object, [NSArray arrayWithObjects:@"subscriberCount", nil])) forKey:@"subscribers"];
            [detail setObject:NPBaseURL(base, [NSString stringWithFormat:@"/direct_url?video_id=%@&quality=360", NPEncode(videoID)]) forKey:@"streamURL"];
            [detail setObject:[self normalizedVideosFromObject:[object objectForKey:@"relatedVideos"] provider:type base:base proxy:proxy] forKey:@"related"];
            [detail setObject:[object objectForKey:@"comments"] ?: [NSArray array] forKey:@"rawComments"];
        }
        if ([detail objectForKey:@"title"] == nil || [[detail objectForKey:@"title"] length] == 0)
            [detail setObject:[item objectForKey:@"title"] ?: @"" forKey:@"title"];
        if ([detail objectForKey:@"channel"] == nil)
            [detail setObject:[detail objectForKey:@"author"] ?: @"" forKey:@"channel"];
        return detail;
    }
    return nil;
}

- (NSArray *)relatedVideosForItem:(NSDictionary *)item detail:(NSDictionary **)detailOut {
    NSDictionary *detail = [self videoDetailsForItem:item];
    if (detailOut != NULL) *detailOut = detail;
    NSArray *related = [detail objectForKey:@"related"];
    if ([related isKindOfClass:[NSArray class]] && [related count] > 0) return related;
    NSString *videoID = [item objectForKey:@"id"];
    NSString *type = [detail objectForKey:@"provider"] ?: [item objectForKey:@"provider"];
    NSString *base = [detail objectForKey:@"instance"] ?: [item objectForKey:@"instance"];
    NSString *proxy = base;
    NSString *url = nil;
    if ([type isEqualToString:@"invidious"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/api/v1/videos/%@", NPEncode(videoID)]);
    else if ([type isEqualToString:@"piped"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/streams/%@", NPEncode(videoID)]);
    else if ([type isEqualToString:@"typetype"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/api/streams/youtube/sabr?url=%@", NPEncode([NSString stringWithFormat:@"https://www.youtube.com/watch?v=%@", videoID])]);
    else if ([type isEqualToString:@"ytapilegacy"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/get_related_videos.php?video_id=%@", NPEncode(videoID)]);
    if (url == nil) return [NSArray array];
    id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil timeout:30.0];
    return [self normalizedVideosFromObject:object provider:type base:base proxy:proxy];
}

- (NSArray *)commentsForItem:(NSDictionary *)item {
    NSString *videoID = [item objectForKey:@"id"];
    NSArray *providers = [self providersPrioritizingItem:item];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/api/v1/comments/%@", NPEncode(videoID)]);
        else if ([type isEqualToString:@"piped"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/comments/%@", NPEncode(videoID)]);
        else if ([type isEqualToString:@"typetype"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/api/comments?url=%@", NPEncode([NSString stringWithFormat:@"https://www.youtube.com/watch?v=%@", videoID])]);
        else if ([type isEqualToString:@"ytapilegacy"]) url = NPBaseURL(base, [NSString stringWithFormat:@"/get-ytvideo-info.php?video_id=%@", NPEncode(videoID)]);
        else continue;

        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil timeout:28.0];
        NSArray *raw = NPArray(object, [NSArray arrayWithObjects:@"comments", @"replies", @"items", nil]);
        NSMutableArray *comments = [NSMutableArray array];
        NSUInteger j;
        for (j = 0; j < [raw count]; j++) {
            id itemRaw = [raw objectAtIndex:j];
            if (![itemRaw isKindOfClass:[NSDictionary class]]) continue;
            NSString *author = NPFirstString(itemRaw, [NSArray arrayWithObjects:@"author", @"authorName", @"uploader", nil]);
            NSString *text = NPFirstString(itemRaw, [NSArray arrayWithObjects:@"content", @"commentText", @"text", @"comment", nil]);
            NSString *avatar = NPFirstString(itemRaw, [NSArray arrayWithObjects:@"authorThumbnail", @"thumbnail", @"authorAvatarUrl", @"author_thumbnail", nil]);
            if ([type isEqualToString:@"typetype"] && avatar != nil) avatar = NPProxyURL(base, avatar);
            else if ([type isEqualToString:@"invidious"] && avatar != nil) avatar = NPParseOnBase(base, avatar);
            else if ([type isEqualToString:@"ytapilegacy"] && avatar != nil) avatar = NPParseOnBase(base, avatar);
            NSString *date = NPDateText(NPFirstString(itemRaw, [NSArray arrayWithObjects:@"published", @"publishedAt", @"published_at", @"commentedTime", nil]));
            if ([text length] == 0) continue;
            [comments addObject:[NSDictionary dictionaryWithObjectsAndKeys:
                (author == nil ? @"YouTube user" : NPHTMLClean(author)), @"author",
                NPHTMLClean(text), @"text",
                (avatar == nil ? @"" : avatar), @"avatar",
                (date == nil ? @"" : date), @"date", nil]];
        }
        if ([comments count] > 0) return comments;
    }
    return [NSArray array];
}

- (NSDictionary *)channelDetailsForID:(NSString *)channelID provider:(NSString *)provider instance:(NSString *)instance {
    if ([channelID length] == 0) return nil;
    NSDictionary *hint = [NSDictionary dictionaryWithObjectsAndKeys:
        (provider == nil ? @"" : provider), @"provider",
        (instance == nil ? @"" : instance), @"instance", nil];
    NSArray *providers = [self providersPrioritizingItem:hint];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *proxy = [p objectForKey:@"proxy"];
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/api/v1/channels/%@", NPEncode(channelID)]);
        else if ([type isEqualToString:@"piped"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/channel/%@", NPEncode(channelID)]);
        else if ([type isEqualToString:@"typetype"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/api/channel?url=%@", NPEncode([channelID hasPrefix:@"UC"] ? [NSString stringWithFormat:@"https://www.youtube.com/channel/%@", channelID] : [NSString stringWithFormat:@"https://www.youtube.com/%@", channelID])]);
        else if ([type isEqualToString:@"ytapilegacy"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/get_author_videos_by_id.php?channel_id=%@", NPEncode(channelID)]);
        else continue;

        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil timeout:30.0];
        if (![object isKindOfClass:[NSDictionary class]]) continue;
        NSDictionary *info = object;
        id nested = [object objectForKey:@"channel_info"];
        if ([type isEqualToString:@"ytapilegacy"] && [nested isKindOfClass:[NSDictionary class]])
            info = nested;

        NSString *title = NPFirstString(info, [NSArray arrayWithObjects:@"author", @"name", @"title", nil]);
        NSString *thumb = NPFirstString(info, [NSArray arrayWithObjects:@"avatarUrl", @"thumbnail", @"thumbnailUrl", nil]);
        id authors = [info objectForKey:@"authorThumbnails"];
        if ([authors isKindOfClass:[NSArray class]]) thumb = NPThumbFromArray(authors, 2);

        if ([type isEqualToString:@"invidious"] && thumb != nil)
            thumb = NPParseOnBase([base stringByAppendingString:@"/ggpht"], thumb);
        else if ([type isEqualToString:@"piped"] && thumb != nil) {
            thumb = [thumb stringByReplacingOccurrencesOfString:@"-no-rw?host=" withString:@"-no-rj?host="];
            thumb = NPParseOnBase(proxy, [thumb stringByAppendingString:@"&rewrite=false"]);
        } else if ([type isEqualToString:@"typetype"] && thumb != nil)
            thumb = NPProxyURL(base, thumb);
        else if (thumb != nil)
            thumb = NPParseOnBase(base, thumb);

        NSString *banner = NPFirstString(info, [NSArray arrayWithObjects:@"bannerUrl", @"banner", nil]);
        if (banner != nil && [type isEqualToString:@"typetype"]) banner = NPProxyURL(base, banner);
        else if (banner != nil) banner = NPParseOnBase(base, banner);

        NSString *desc = NPHTMLClean(NPFirstString(info, [NSArray arrayWithObjects:@"description", nil]));
        NSString *subs = NPFormatViews(NPFirstString(info, [NSArray arrayWithObjects:@"subCount", @"subscriberCount", @"subscriber_count", nil]));
        NSArray *videos = nil;
        if ([type isEqualToString:@"ytapilegacy"])
            videos = [self normalizedVideosFromObject:[object objectForKey:@"videos"] provider:type base:base proxy:proxy];
        else
            videos = [self normalizedVideosFromObject:object provider:type base:base proxy:proxy];

        return [NSDictionary dictionaryWithObjectsAndKeys:
            channelID, @"id", (title == nil ? @"" : title), @"title",
            (thumb == nil ? @"" : thumb), @"thumbnail",
            (banner == nil ? @"" : banner), @"banner",
            (desc == nil ? @"" : desc), @"description",
            (subs == nil ? @"" : subs), @"subscribers",
            (videos == nil ? [NSArray array] : videos), @"videos",
            type, @"provider", base, @"instance", nil];
    }
    return nil;
}
- (NSArray *)channelVideosForID:(NSString *)channelID provider:(NSString *)provider instance:(NSString *)instance sort:(NSInteger)sort {
    if ([channelID length] == 0) return [NSArray array];
    NSDictionary *hint = [NSDictionary dictionaryWithObjectsAndKeys:
        (provider == nil ? @"" : provider), @"provider",
        (instance == nil ? @"" : instance), @"instance", nil];
    NSArray *providers = [self providersPrioritizingItem:hint];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *proxy = [p objectForKey:@"proxy"];
        NSString *url = nil;
        NSString *method = @"GET";
        NSString *body = nil;
        if ([type isEqualToString:@"invidious"])
            url = NPBaseURL(base, [NSString stringWithFormat:@"/api/v1/channels/%@/videos?sort_by=%@", NPEncode(channelID), (sort == 1 ? @"popular" : @"newest")]);
        else if ([type isEqualToString:@"piped"]) {
            NSString *playlist = [channelID hasPrefix:@"UC"] && [channelID length] > 2 ? [channelID substringFromIndex:2] : channelID;
            url = NPBaseURL(base, [NSString stringWithFormat:@"/playlists/%@%@", (sort == 1 ? @"UULP" : @"UU"), NPEncode(playlist)]);
        } else if ([type isEqualToString:@"typetype"]) {
            url = NPBaseURL(base, @"/api/channel/page");
            method = @"POST";
            NSString *sortName = (sort == 1 ? @"popular" : @"latest");
            body = [NSString stringWithFormat:@"{\"url\":\"https://www.youtube.com/channel/%@\",\"nextpage\":null,\"sort\":\"%@\"}", channelID, sortName];
        } else if ([type isEqualToString:@"ytapilegacy"]) {
            url = NPBaseURL(base, [NSString stringWithFormat:@"/get_author_videos_by_id.php?channel_id=%@", NPEncode(channelID)]);
        } else continue;
        id object = [self jsonFromURL:url method:method body:body headers:nil timeout:35.0];
        NSArray *videos = [self normalizedVideosFromObject:object provider:type base:base proxy:proxy];
        if ([videos count] > 0) return videos;
    }
    return [NSArray array];
}

- (NSString *)qualityURL:(NSArray *)streams quality:(NSString *)quality {
    NSString *wanted = [NSString stringWithFormat:@"%@p", quality];
    NSString *fallback = nil;
    NSUInteger i;
    for (i = 0; i < [streams count]; i++) {
        id stream = [streams objectAtIndex:i];
        if (![stream isKindOfClass:[NSDictionary class]]) continue;
        NSString *url = NPFirstString(stream, [NSArray arrayWithObjects:@"url", @"videoUrl", @"src", nil]);
        if ([url length] == 0) continue;
        NSString *label = NPFirstString(stream, [NSArray arrayWithObjects:@"qualityLabel", @"quality", @"resolution", @"format", nil]) ?: @"";
        if ([label rangeOfString:wanted options:NSCaseInsensitiveSearch].location != NSNotFound) return url;
        if ([label rangeOfString:@"360p" options:NSCaseInsensitiveSearch].location != NSNotFound) fallback = url;
        if (fallback == nil && ![[stream objectForKey:@"videoOnly"] boolValue]) fallback = url;
    }
    return fallback;
}

- (NSString *)typeTypeStreamURL:(NSString *)base videoID:(NSString *)videoID quality:(NSString *)quality timeout:(NSTimeInterval)timeout {
    NSString *watchURL = NPEncode([NSString stringWithFormat:@"https://www.youtube.com/watch?v=%@", videoID]);
    NSString *bootstrapURL = NPBaseURL(base, [NSString stringWithFormat:@"/api/streams/youtube/sabr/bootstrap?url=%@", watchURL]);
    NSDictionary *bootstrap = [self jsonFromURL:bootstrapURL method:@"GET" body:nil headers:nil timeout:timeout];
    NSArray *streams = NPArray(bootstrap, [NSArray arrayWithObject:@"videoOnlyStreams"]);
    NSString *itag = nil;
    NSString *codec = nil;
    NSInteger height = 0;
    NSInteger fps = 30;
    NSUInteger i;
    NSString *prefix = [NSString stringWithFormat:@"%@p", quality];
    for (i = 0; i < [streams count]; i++) {
        NSDictionary *stream = [streams objectAtIndex:i];
        NSString *c = NPString([stream objectForKey:@"codec"]) ?: @"";
        NSString *resolution = NPString([stream objectForKey:@"resolution"]) ?: @"";
        if (![c hasPrefix:@"avc"] || [resolution rangeOfString:prefix].location != 0) continue;
        itag = NPString([stream objectForKey:@"itag"]);
        codec = c;
        height = [[stream objectForKey:@"height"] intValue];
        NSRange p = [resolution rangeOfString:@"p"];
        if (p.location != NSNotFound && p.location + 1 < [resolution length]) fps = [[resolution substringFromIndex:p.location + 1] intValue];
        if (fps <= 30) break;
    }
    if ([itag length] == 0) {
        if ([quality isEqualToString:@"480"]) { itag = @"135"; codec = @"avc1.4d401f"; height = 480; }
        else if ([quality isEqualToString:@"720"]) { itag = @"136"; codec = @"avc1.4d401f"; height = 720; }
        else if ([quality isEqualToString:@"1080"]) { itag = @"137"; codec = @"avc1.640028"; height = 1080; }
        else { itag = @"134"; codec = @"avc1.4d401e"; height = 360; }
    }
    NSString *body = [NSString stringWithFormat:
        @"{\"url\":\"https://www.youtube.com/watch?v=%@\",\"options\":{\"mode\":\"video\",\"quality\":\"%@\",\"format\":\"mp4\",\"videoItag\":\"%@\",\"height\":%ld,\"fps\":%ld,\"videoCodec\":\"%@\",\"allowQualityFallback\":false,\"sponsorBlock\":false,\"sponsorBlockCategories\":[\"sponsor\",\"intro\"],\"thumbnailOnly\":false,\"subtitles\":{\"enabled\":false,\"auto\":false,\"embed\":false,\"languages\":[\"en\"],\"format\":\"srt\"}}}",
        videoID, quality, itag, (long)height, (long)fps, codec];
    NSDictionary *job = [self jsonFromURL:NPBaseURL(base, @"/api/downloader/jobs") method:@"POST" body:body headers:nil timeout:timeout];
    NSString *jobID = NPString([job objectForKey:@"id"]);
    if ([jobID length] == 0) return nil;
    NSString *eventsURL = NPBaseURL(base, [NSString stringWithFormat:@"/api/downloader/jobs/%@/events", NPEncode(jobID)]);
    NSDictionary *headers = [NSDictionary dictionaryWithObject:@"text/event-stream" forKey:@"Accept"];
    NSString *events = [self textFromURL:eventsURL method:@"GET" body:nil headers:headers timeout:timeout];
    NSArray *lines = [events componentsSeparatedByString:@"\n"];
    for (i = 0; i < [lines count]; i++) {
        NSString *line = [[lines objectAtIndex:i] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (![line hasPrefix:@"data:"]) continue;
        NSString *jsonText = [[line substringFromIndex:5] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        id event = [NPJSONParser objectFromData:[jsonText dataUsingEncoding:NSUTF8StringEncoding]];
        if (! [event isKindOfClass:[NSDictionary class]]) continue;
        NSString *status = NPString([event objectForKey:@"status"]);
        if ([status isEqualToString:@"done"]) return NPParseOnBase(base, NPString([event objectForKey:@"artifactUrl"]));
        if ([status isEqualToString:@"error"] || [status isEqualToString:@"failed"]) return nil;
    }
    return nil;
}

- (NSString *)streamURLForItem:(NSDictionary *)item quality:(NSString *)quality codec:(NSString *)codec {
    NSString *videoID = NPString([item objectForKey:@"id"]);
    NSArray *providers = [self providersPrioritizingItem:item];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *url = nil;
        if ([type isEqualToString:@"ytapilegacy"]) {
            url = NPBaseURL(base, [NSString stringWithFormat:@"/direct_url?video_id=%@&quality=%@", NPEncode(videoID), NPEncode(quality)]);
            if ([codec isEqualToString:@"mpeg4"]) url = [url stringByAppendingString:@"&codec=mpeg4"];
            else if ([codec isEqualToString:@"h263"]) url = [url stringByAppendingString:@"&codec=h263"];
        } else if ([type isEqualToString:@"yt2009"]) {
            NSString *path = nil;
            if ([codec isEqualToString:@"mpeg4"]) path = [NSString stringWithFormat:@"/http_mpeg4?v=%@", NPEncode(videoID)];
            else if ([codec isEqualToString:@"h263"]) path = [NSString stringWithFormat:@"/http_3gp_288?v=%@", NPEncode(videoID)];
            else if ([quality isEqualToString:@"480"]) path = [NSString stringWithFormat:@"/get_480?video_id=%@", NPEncode(videoID)];
            else if ([quality isEqualToString:@"720"]) path = [NSString stringWithFormat:@"/exp_hd?video_id=%@", NPEncode(videoID)];
            else if ([quality isEqualToString:@"1080"]) path = [NSString stringWithFormat:@"/exp_hd?video_id=%@&fhd=1", NPEncode(videoID)];
            else path = [NSString stringWithFormat:@"/channel_fh264_getvideo?v=%@", NPEncode(videoID)];
            url = NPBaseURL(base, path);
        } else if ([type isEqualToString:@"invidious"]) {
            NSDictionary *detail = [self jsonFromURL:NPBaseURL(base, [NSString stringWithFormat:@"/api/v1/videos/%@?local=true", NPEncode(videoID)]) method:@"GET" body:nil headers:nil timeout:35.0];
            NSArray *formatStreams = NPArray(detail, [NSArray arrayWithObject:@"formatStreams"]);
            NSString *firstStreamURL = nil;
            if ([formatStreams count] > 0 && [[formatStreams objectAtIndex:0] isKindOfClass:[NSDictionary class]])
                firstStreamURL = NPString([[formatStreams objectAtIndex:0] objectForKey:@"url"]);
            url = NPParseOnBase(base, firstStreamURL);
        } else if ([type isEqualToString:@"piped"]) {
            NSDictionary *detail = [self jsonFromURL:NPBaseURL(base, [NSString stringWithFormat:@"/streams/%@", NPEncode(videoID)]) method:@"GET" body:nil headers:nil timeout:35.0];
            NSArray *streams = NPArray(detail, [NSArray arrayWithObject:@"videoStreams"]);
            NSInteger j;
            for (j = (NSInteger)[streams count] - 1; j >= 0; j--) {
                NSDictionary *stream = [streams objectAtIndex:(NSUInteger)j];
                if ([[stream objectForKey:@"videoOnly"] boolValue]) continue;
                url = NPString([stream objectForKey:@"url"]);
                if ([url length] > 0) break;
            }
            if (url == nil && [streams count] > 0) url = NPString([[streams lastObject] objectForKey:@"url"]);
        } else if ([type isEqualToString:@"typetype"]) {
            url = [self typeTypeStreamURL:base videoID:videoID quality:quality timeout:150.0];
        }
        if ([url hasPrefix:@"http://"] || [url hasPrefix:@"https://"]) return url;
    }
    return nil;
}

- (NSString *)preferredQuality { return _preferredQuality; }

- (void)setPreferredQuality:(NSString *)quality {
    if ([quality length] == 0) return;
    [_preferredQuality release];
    _preferredQuality = [quality copy];
    [[NSUserDefaults standardUserDefaults] setObject:quality forKey:@"np_quality"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (NSString *)instanceSummary {
    return [NSString stringWithFormat:@"Invidious: %lu\nPiped: %lu\nTypeType: %lu\nyt2009: %lu\nYtAPILegacy: %lu",
        (unsigned long)[_invidious count], (unsigned long)[_piped count],
        (unsigned long)[_typetype count], (unsigned long)[_yt2009 count], (unsigned long)[_ytapi count]];
}

- (BOOL)isLoggedIn {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    return ([[defaults stringForKey:@"np_auth_token"] length] > 0 && [[defaults stringForKey:@"np_auth_instance"] length] > 0);
}

- (NSDictionary *)startLogin {
    if ([_yt2009 count] == 0) return nil;
    NSString *base = NPCleanBase([_yt2009 objectAtIndex:0]);
    NSString *response = [self textFromURL:NPBaseURL(base, @"/create_pchelper") method:@"POST" body:nil headers:nil timeout:25.0];
    NSString *code = nil;
    NSArray *parts = [response componentsSeparatedByString:@"&"];
    NSUInteger i;
    for (i = 0; i < [parts count]; i++) {
        NSArray *pair = [[parts objectAtIndex:i] componentsSeparatedByString:@"="];
        if ([pair count] == 2 && [[pair objectAtIndex:0] isEqualToString:@"pchelper_user"]) {
            code = [[pair objectAtIndex:1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            break;
        }
    }
    if ([code length] == 0) return nil;
    NSDictionary *headers = [NSDictionary dictionaryWithObject:@"Android notPipe compatibility" forKey:@"User-Agent"];
    [self dataFromURL:NPBaseURL(base, [NSString stringWithFormat:@"/gsign?device=%@", NPEncode(code)]) method:@"GET" body:nil headers:headers timeout:18.0 status:NULL];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:code forKey:@"np_pending_auth_token"];
    [defaults setObject:base forKey:@"np_pending_auth_instance"];
    [defaults synchronize];
    return [NSDictionary dictionaryWithObjectsAndKeys:
        code, @"code", NPBaseURL(base, @"/gsign"), @"url", base, @"instance", nil];
}

- (BOOL)checkLoginStatus {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *token = [defaults stringForKey:@"np_pending_auth_token"];
    NSString *base = [defaults stringForKey:@"np_pending_auth_instance"];
    if ([token length] == 0 || [base length] == 0) return NO;
    NSDictionary *headers = [NSDictionary dictionaryWithObject:[NSString stringWithFormat:@"device-id=\"%@\"", token] forKey:@"x-gdata-device"];
    NSInteger status = 0;
    [self dataFromURL:NPBaseURL(base, @"/pull_pchelper") method:@"GET" body:nil headers:headers timeout:20.0 status:&status];
    if (status >= 200 && status < 300) {
        [defaults setObject:token forKey:@"np_auth_token"];
        [defaults setObject:base forKey:@"np_auth_instance"];
        [defaults removeObjectForKey:@"np_pending_auth_token"];
        [defaults removeObjectForKey:@"np_pending_auth_instance"];
        [defaults synchronize];
        return YES;
    }
    return NO;
}

- (void)logout {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults removeObjectForKey:@"np_auth_token"];
    [defaults removeObjectForKey:@"np_auth_instance"];
    [defaults removeObjectForKey:@"np_pending_auth_token"];
    [defaults removeObjectForKey:@"np_pending_auth_instance"];
    [defaults synchronize];
}

- (NSString *)authToken {
    return [[NSUserDefaults standardUserDefaults] stringForKey:@"np_auth_token"];
}

- (NSString *)authInstance {
    return [[NSUserDefaults standardUserDefaults] stringForKey:@"np_auth_instance"];
}

- (NSDictionary *)authHeaders {
    NSString *token = [self authToken];
    if ([token length] == 0) return [NSDictionary dictionary];
    return [NSDictionary dictionaryWithObject:[NSString stringWithFormat:@"device-id=\"%@\"", token] forKey:@"x-gdata-device"];
}

- (NSArray *)subscriptionsVideos {
    if (![self isLoggedIn]) return [NSArray array];
    NSString *base = [self authInstance];
    NSString *html = [self textFromURL:NPBaseURL(base, @"/homepage_subscriptions") method:@"POST" body:nil headers:[self authHeaders] timeout:35.0];
    return NPParseYt2009VideoCells(html, base);
}

- (NSArray *)historyVideos {
    if (![self isLoggedIn]) return [NSArray array];
    NSString *base = [self authInstance];
    NSString *html = [self textFromURL:NPBaseURL(base, @"/my_history") method:@"GET" body:nil
        headers:[NSDictionary dictionaryWithObject:[NSString stringWithFormat:@"pchelper_flags=use_yt_history; pchelper_user=%@", [self authToken]] forKey:@"Cookie"]
        timeout:35.0];
    NSMutableArray *result = [NSMutableArray array];
    if ([html length] == 0) return result;
    NSUInteger cursor = 0;
    while (cursor < [html length]) {
        NSRange start = [html rangeOfString:@"class=\"checkbox\"" options:0 range:NSMakeRange(cursor, [html length] - cursor)];
        if (start.location == NSNotFound) break;
        NSRange valueStart = [html rangeOfString:@"value=\"" options:0 range:NSMakeRange(start.location, [html length] - start.location)];
        if (valueStart.location == NSNotFound) break;
        NSUInteger v = valueStart.location + valueStart.length;
        NSRange valueEnd = [html rangeOfString:@"\"" options:0 range:NSMakeRange(v, [html length] - v)];
        if (valueEnd.location == NSNotFound) break;
        NSString *videoID = [html substringWithRange:NSMakeRange(v, valueEnd.location - v)];
        NSRange next = [html rangeOfString:@"</li>" options:0 range:NSMakeRange(valueEnd.location, [html length] - valueEnd.location)];
        NSUInteger blockEnd = (next.location == NSNotFound ? MIN([html length], valueEnd.location + 1200) : next.location);
        NSString *block = [html substringWithRange:NSMakeRange(valueEnd.location, blockEnd - valueEnd.location)];
        NSString *title = NPHTMLValue(block, @"class=\"title\"", @"</a>");
        if (title != nil) {
            NSRange gt = [title rangeOfString:@">" options:NSBackwardsSearch];
            if (gt.location != NSNotFound) title = [title substringFromIndex:gt.location + 1];
        }
        NSString *views = NPHTMLValue(block, @"class=\"stat-views\">", @"</span>");
        title = NPHTMLClean(title);
        if ([videoID length] > 0 && [title length] > 0) {
            [result addObject:[NSDictionary dictionaryWithObjectsAndKeys:
                videoID, @"id", title, @"title", NPBaseURL(base, [NSString stringWithFormat:@"/thumb_proxy?v=%@", videoID]), @"thumbnail",
                @"", @"channel", @"", @"channelThumbnail", @"yt2009", @"provider", base, @"instance",
                NPFormatViews(views) ?: @"", @"views", nil]];
        }
        cursor = blockEnd + 1;
    }
    return result;
}

- (NSArray *)subscribedChannels {
    if (![self isLoggedIn]) return [NSArray array];
    NSString *base = [self authInstance];
    id object = [self jsonFromURL:NPBaseURL(base, @"/pchelper_subs?format=localstorage") method:@"GET" body:nil headers:[self authHeaders] timeout:25.0];
    NSArray *raw = NPArray(object, nil);
    NSMutableArray *result = [NSMutableArray array];
    NSUInteger i;
    for (i = 0; i < [raw count]; i++) {
        NSDictionary *channel = [raw objectAtIndex:i];
        NSString *url = NPString([channel objectForKey:@"url"]);
        NSString *id = NPExtractID(url);
        NSString *name = NPFirstString(channel, [NSArray arrayWithObjects:@"creator", @"name", nil]);
        if ([id length] > 0) [result addObject:[NSDictionary dictionaryWithObjectsAndKeys:
            id, @"id", (name == nil ? @"" : name), @"title",
            NPBaseURL(base, [NSString stringWithFormat:@"/minipicty?channel=%@", id]), @"thumbnail", nil]];
    }
    return result;
}

- (NSDictionary *)profileInfo {
    if (![self isLoggedIn]) return nil;
    NSString *base = [self authInstance];
    NSString *cookie = [NSString stringWithFormat:@"pchelper_user=%@", [self authToken]];
    NSString *html = [self textFromURL:NPBaseURL(base, @"/gsign_get_devices") method:@"GET" body:nil
        headers:[NSDictionary dictionaryWithObject:cookie forKey:@"Cookie"] timeout:25.0];
    NSString *title = nil;
    NSString *avatar = nil;
    NSRange row = [html rangeOfString:@"class=\"account\""];
    if (row.location != NSNotFound) {
        NSString *part = [html substringFromIndex:row.location];
        title = NPHTMLValue(part, @"id=\"account-name\">", @"</span>");
        avatar = NPHTMLValue(part, @"<img", @">");
        if (avatar != nil) {
            NSRange src = [avatar rangeOfString:@"src=\""];
            if (src.location != NSNotFound) avatar = NPHTMLValue(avatar, @"src=\"", @"\"");
        }
    }
    title = NPHTMLClean(title);
    if ([avatar hasPrefix:@"/"]) avatar = NPBaseURL(base, avatar);
    return [NSDictionary dictionaryWithObjectsAndKeys:
        (title == nil ? @"Logged in" : title), @"title",
        (avatar == nil ? @"" : avatar), @"thumbnail", nil];
}

- (BOOL)rateVideo:(NSString *)videoID rating:(NSInteger)rating {
    if (![self isLoggedIn] || [videoID length] == 0 || rating == 0) return NO;
    NSString *base = [self authInstance];
    NSDictionary *headers = [self authHeaders];
    NSString *body = (rating > 0 ? @"like" : @"dislike");
    NSInteger status = 0;
    [self dataFromURL:NPBaseURL(base, [NSString stringWithFormat:@"/feeds/api/videos/%@/ratings", NPEncode(videoID)])
        method:@"POST" body:[body dataUsingEncoding:NSUTF8StringEncoding] headers:headers timeout:25.0 status:&status];
    return (status >= 200 && status < 300);
}

- (BOOL)setSubscribed:(BOOL)subscribed channelID:(NSString *)channelID {
    if (![self isLoggedIn] || [channelID length] == 0) return NO;
    NSString *base = [self authInstance];
    NSString *body = [NSString stringWithFormat:@"<yt:username>%@</yt:username>\n%@", channelID, (subscribed ? @"" : @"<yt:unsubscribe/>")];
    NSInteger status = 0;
    [self dataFromURL:NPBaseURL(base, @"/feeds/api/users/default/subscriptions") method:@"POST"
        body:[body dataUsingEncoding:NSUTF8StringEncoding] headers:[self authHeaders] timeout:25.0 status:&status];
    return (status >= 200 && status < 300);
}

@end
