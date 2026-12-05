#import "NPAPIClient.h"
#import "NPJSON.h"

static NSString *NPEncode(NSString *value) {
    if (value == nil) return @"";
    return [value stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
}

static NSString *NPString(id value) {
    if (value == nil || value == [NSNull null]) return nil;
    if ([value isKindOfClass:[NSString class]]) return value;
    if ([value respondsToSelector:@selector(stringValue)]) return [value stringValue];
    return [value description];
}

static NSString *NPFirstString(NSDictionary *dictionary, NSArray *keys) {
    NSUInteger i;
    for (i = 0; i < [keys count]; i++) {
        id value = [dictionary objectForKey:[keys objectAtIndex:i]];
        NSString *string = NPString(value);
        if ([string length] > 0) return string;
    }
    return nil;
}

static NSArray *NPArrayFromObject(id object, NSArray *keys) {
    if ([object isKindOfClass:[NSArray class]]) return object;
    if (![object isKindOfClass:[NSDictionary class]]) return [NSArray array];
    NSUInteger i;
    for (i = 0; i < [keys count]; i++) {
        id value = [object objectForKey:[keys objectAtIndex:i]];
        if ([value isKindOfClass:[NSArray class]]) return value;
    }
    return [NSArray array];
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
        if (_instancesURL == nil) _instancesURL = [@"http://144.31.189.129/notPipe.json" retain];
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

- (NSString *)preferredQuality { return _preferredQuality; }

- (void)setPreferredQuality:(NSString *)quality {
    if ([quality length] == 0) return;
    [_preferredQuality release];
    _preferredQuality = [quality copy];
    [[NSUserDefaults standardUserDefaults] setObject:quality forKey:@"np_quality"];
}

- (NSString *)cleanBase:(NSString *)base {
    NSString *value = [base stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([value hasSuffix:@"/"]) value = [value substringToIndex:[value length] - 1];
    return value;
}

- (NSString *)urlForBase:(NSString *)base path:(NSString *)path {
    NSString *clean = [self cleanBase:base];
    if ([path hasPrefix:@"/"]) return [clean stringByAppendingString:path];
    return [NSString stringWithFormat:@"%@/%@", clean, path];
}

- (NSData *)dataFromURL:(NSString *)url method:(NSString *)method body:(NSData *)body headers:(NSDictionary *)headers timeout:(NSTimeInterval)timeout {
    if ([url length] == 0) return nil;
    NSURL *nsurl = [NSURL URLWithString:url];
    if (nsurl == nil) return nil;
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:nsurl
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:timeout];
    [request setHTTPMethod:(method == nil ? @"GET" : method)];
    [request setValue:@"notPipe-iOS/0.1 (iOS 3; ARM)" forHTTPHeaderField:@"User-Agent"];
    [request setValue:@"application/json, text/plain, */*" forHTTPHeaderField:@"Accept"];
    if (headers != nil) {
        NSEnumerator *enumerator = [headers keyEnumerator];
        id key;
        while ((key = [enumerator nextObject]) != nil) {
            [request setValue:[headers objectForKey:key] forHTTPHeaderField:key];
        }
    }
    if (body != nil) [request setHTTPBody:body];
    NSURLResponse *response = nil;
    NSError *error = nil;
    NSData *data = [NSURLConnection sendSynchronousRequest:request returningResponse:&response error:&error];
    if (error != nil || data == nil) return nil;
    if ([response isKindOfClass:[NSHTTPURLResponse class]]) {
        NSInteger status = [(NSHTTPURLResponse *)response statusCode];
        if (status < 200 || status >= 300) return nil;
    }
    return data;
}

- (id)jsonFromURL:(NSString *)url method:(NSString *)method body:(NSString *)body headers:(NSDictionary *)headers {
    NSData *bodyData = nil;
    if (body != nil) bodyData = [body dataUsingEncoding:NSUTF8StringEncoding];
    NSData *data = [self dataFromURL:url method:method body:bodyData headers:headers timeout:18.0];
    return [NPJSONParser objectFromData:data];
}

- (NSString *)textFromURL:(NSString *)url headers:(NSDictionary *)headers timeout:(NSTimeInterval)timeout {
    NSData *data = [self dataFromURL:url method:@"GET" body:nil headers:headers timeout:timeout];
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
            NSString *base = [self cleanBase:[list objectAtIndex:j]];
            if ([base length] > 0) {
                [result addObject:[NSDictionary dictionaryWithObjectsAndKeys:
                    [types objectAtIndex:i], @"type", base, @"base", nil]];
            }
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
            (base == nil || [[provider objectForKey:@"base"] isEqualToString:base])) {
            [ordered addObject:provider];
        }
    }
    for (i = 0; i < [all count]; i++) {
        NSDictionary *provider = [all objectAtIndex:i];
        if (![ordered containsObject:provider]) [ordered addObject:provider];
    }
    return ordered;
}

- (NSString *)extractVideoID:(NSString *)raw {
    if ([raw length] == 0) return nil;
    NSRange range = [raw rangeOfString:@"v="];
    if (range.location != NSNotFound) {
        NSString *part = [raw substringFromIndex:range.location + 2];
        NSRange amp = [part rangeOfString:@"&"];
        if (amp.location != NSNotFound) part = [part substringToIndex:amp.location];
        return part;
    }
    NSArray *parts = [raw componentsSeparatedByString:@"/"];
    NSString *last = [parts lastObject];
    if ([last length] == 0 && [parts count] > 1) last = [parts objectAtIndex:[parts count] - 2];
    return last;
}

- (NSDictionary *)normalizedVideo:(NSDictionary *)raw provider:(NSString *)provider base:(NSString *)base {
    if (![raw isKindOfClass:[NSDictionary class]]) return nil;
    NSString *videoID = NPFirstString(raw, [NSArray arrayWithObjects:@"videoId", @"video_id", @"id", @"url", nil]);
    videoID = [self extractVideoID:videoID];
    NSString *title = NPFirstString(raw, [NSArray arrayWithObjects:@"title", @"video_title", @"name", nil]);
    if ([videoID length] == 0 || [title length] == 0) return nil;
    NSString *thumbnail = NPFirstString(raw, [NSArray arrayWithObjects:@"thumbnail", @"thumbnailUrl", @"thumb", nil]);
    id thumbs = [raw objectForKey:@"videoThumbnails"];
    if (thumbnail == nil && [thumbs isKindOfClass:[NSArray class]] && [thumbs count] > 0) {
        id thumb = [thumbs objectAtIndex:([thumbs count] > 4 ? 4 : 0)];
        if ([thumb isKindOfClass:[NSDictionary class]]) thumbnail = [thumb objectForKey:@"url"];
    }
    if (thumbnail == nil) thumbnail = [NSString stringWithFormat:@"https://i.ytimg.com/vi/%@/mqdefault.jpg", videoID];
    NSString *channel = NPFirstString(raw, [NSArray arrayWithObjects:@"author", @"uploaderName", @"uploader", @"channel", nil]);
    NSString *channelID = NPFirstString(raw, [NSArray arrayWithObjects:@"authorId", @"uploaderUrl", @"channelId", @"channel_id", nil]);
    NSString *duration = NPFirstString(raw, [NSArray arrayWithObjects:@"lengthSeconds", @"duration", @"durationSeconds", @"length", nil]);
    NSString *views = NPFirstString(raw, [NSArray arrayWithObjects:@"viewCount", @"views", @"view_count", nil]);
    NSMutableDictionary *video = [NSMutableDictionary dictionaryWithObjectsAndKeys:
        videoID, @"id", title, @"title", thumbnail, @"thumbnail",
        (channel == nil ? @"" : channel), @"channel",
        (channelID == nil ? @"" : channelID), @"channelID",
        (duration == nil ? @"" : duration), @"duration",
        (views == nil ? @"" : views), @"views",
        provider, @"provider", base, @"instance", nil];
    return video;
}

- (NSArray *)normalizedVideosFromObject:(id)object provider:(NSString *)provider base:(NSString *)base {
    NSArray *items = NPArrayFromObject(object, [NSArray arrayWithObjects:@"videos", @"items", @"relatedStreams", @"recommendedVideos", @"results", nil]);
    NSMutableArray *videos = [NSMutableArray array];
    NSUInteger i;
    for (i = 0; i < [items count]; i++) {
        NSDictionary *video = [self normalizedVideo:[items objectAtIndex:i] provider:provider base:base];
        if (video != nil) [videos addObject:video];
    }
    return videos;
}

- (NSArray *)popularVideos {
    NSArray *providers = [self providers];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"]) url = [self urlForBase:base path:@"/api/v1/trending"];
        else if ([type isEqualToString:@"piped"]) url = [self urlForBase:base path:@"/trending?region=US"];
        else if ([type isEqualToString:@"ytapilegacy"]) url = [self urlForBase:base path:@"/get_top_videos.php"];
        else continue;
        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil];
        NSArray *videos = [self normalizedVideosFromObject:object provider:type base:base];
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
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/api/v1/search?q=%@&type=video", NPEncode(query)]];
        else if ([type isEqualToString:@"piped"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/search?q=%@&filter=videos", NPEncode(query)]];
        else if ([type isEqualToString:@"typetype"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/api/search?q=%@&service=0", NPEncode(query)]];
        else if ([type isEqualToString:@"ytapilegacy"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/get_search_videos.php?query=%@", NPEncode(query)]];
        else continue;
        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil];
        NSArray *videos = [self normalizedVideosFromObject:object provider:type base:base];
        if ([videos count] > 0) return videos;
    }
    return [NSArray array];
}

- (NSDictionary *)videoDetailsForItem:(NSDictionary *)item {
    NSString *videoID = [item objectForKey:@"id"];
    NSArray *providers = [self providersPrioritizingItem:item];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/api/v1/videos/%@?local=true", NPEncode(videoID)]];
        else if ([type isEqualToString:@"piped"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/streams/%@", NPEncode(videoID)]];
        else if ([type isEqualToString:@"typetype"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/api/streams/youtube/sabr?url=%@", NPEncode([NSString stringWithFormat:@"https://www.youtube.com/watch?v=%@", videoID])]];
        else if ([type isEqualToString:@"ytapilegacy"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/get-ytvideo-info.php?video_id=%@", NPEncode(videoID)]];
        else continue;
        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil];
        if ([object isKindOfClass:[NSDictionary class]]) {
            NSMutableDictionary *result = [NSMutableDictionary dictionaryWithDictionary:object];
            [result setObject:type forKey:@"_np_provider"];
            [result setObject:base forKey:@"_np_instance"];
            [result setObject:videoID forKey:@"_np_video_id"];
            if ([result objectForKey:@"title"] == nil && [item objectForKey:@"title"] != nil)
                [result setObject:[item objectForKey:@"title"] forKey:@"title"];
            return result;
        }
    }
    return nil;
}

- (NSArray *)relatedVideosForItem:(NSDictionary *)item detail:(NSDictionary **)detailOut {
    NSDictionary *detail = [self videoDetailsForItem:item];
    if (detailOut != NULL) *detailOut = detail;
    if (detail == nil) return [NSArray array];
    NSString *type = [detail objectForKey:@"_np_provider"];
    NSString *base = [detail objectForKey:@"_np_instance"];
    NSArray *videos = [self normalizedVideosFromObject:detail provider:type base:base];
    if ([videos count] > 0) return videos;
    NSString *videoID = [item objectForKey:@"id"];
    NSString *url = nil;
    if ([type isEqualToString:@"invidious"])
        url = [self urlForBase:base path:[NSString stringWithFormat:@"/api/v1/videos/%@", NPEncode(videoID)]];
    else if ([type isEqualToString:@"typetype"])
        url = [self urlForBase:base path:[NSString stringWithFormat:@"/api/streams/youtube/sabr?url=%@", NPEncode([NSString stringWithFormat:@"https://www.youtube.com/watch?v=%@", videoID])]];
    if (url != nil) {
        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil];
        return [self normalizedVideosFromObject:object provider:type base:base];
    }
    return [NSArray array];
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
        if ([type isEqualToString:@"invidious"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/api/v1/comments/%@", NPEncode(videoID)]];
        else if ([type isEqualToString:@"piped"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/comments/%@", NPEncode(videoID)]];
        else if ([type isEqualToString:@"typetype"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/api/comments?url=%@", NPEncode([NSString stringWithFormat:@"https://www.youtube.com/watch?v=%@", videoID])]];
        else if ([type isEqualToString:@"ytapilegacy"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/get-ytvideo-info.php?video_id=%@", NPEncode(videoID)]];
        else continue;
        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil];
        NSArray *comments = NPArrayFromObject(object, [NSArray arrayWithObjects:@"comments", @"replies", @"items", nil]);
        if ([comments count] > 0) {
            NSMutableArray *result = [NSMutableArray array];
            NSUInteger j;
            for (j = 0; j < [comments count]; j++) {
                id raw = [comments objectAtIndex:j];
                if (![raw isKindOfClass:[NSDictionary class]]) continue;
                NSString *author = NPFirstString(raw, [NSArray arrayWithObjects:@"author", @"authorName", @"uploader", nil]);
                NSString *text = NPFirstString(raw, [NSArray arrayWithObjects:@"content", @"text", @"comment", nil]);
                if (text == nil) continue;
                [result addObject:[NSDictionary dictionaryWithObjectsAndKeys:
                    (author == nil ? @"YouTube user" : author), @"author",
                    text, @"text", nil]];
            }
            if ([result count] > 0) return result;
        }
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
        if (url == nil) continue;
        NSString *label = NPFirstString(stream, [NSArray arrayWithObjects:@"qualityLabel", @"quality", @"resolution", @"format", nil]);
        if (label == nil) label = @"";
        if ([label rangeOfString:wanted options:NSCaseInsensitiveSearch].location != NSNotFound) return url;
        if ([label rangeOfString:@"360p" options:NSCaseInsensitiveSearch].location != NSNotFound) fallback = url;
        if (fallback == nil && [[stream objectForKey:@"videoOnly"] boolValue] == NO) fallback = url;
    }
    return fallback;
}

- (NSString *)streamURLForItem:(NSDictionary *)item quality:(NSString *)quality codec:(NSString *)codec {
    NSString *videoID = [item objectForKey:@"id"];
    NSArray *providers = [self providersPrioritizingItem:item];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"]) {
            NSString *detailURL = [self urlForBase:base path:[NSString stringWithFormat:@"/api/v1/videos/%@?local=true", NPEncode(videoID)]];
            NSDictionary *detail = [self jsonFromURL:detailURL method:@"GET" body:nil headers:nil];
            url = [self qualityURL:[detail objectForKey:@"formatStreams"] quality:quality];
        } else if ([type isEqualToString:@"piped"]) {
            NSDictionary *detail = [self jsonFromURL:[self urlForBase:base path:[NSString stringWithFormat:@"/streams/%@", NPEncode(videoID)]] method:@"GET" body:nil headers:nil];
            url = [self qualityURL:[detail objectForKey:@"videoStreams"] quality:quality];
        } else if ([type isEqualToString:@"typetype"]) {
            NSString *watchURL = NPEncode([NSString stringWithFormat:@"https://www.youtube.com/watch?v=%@", videoID]);
            NSDictionary *detail = [self jsonFromURL:[self urlForBase:base path:[NSString stringWithFormat:@"/api/streams/youtube/sabr?url=%@", watchURL]] method:@"GET" body:nil headers:nil];
            url = [self qualityURL:[detail objectForKey:@"videoStreams"] quality:quality];
            if (url == nil) url = [self qualityURL:[detail objectForKey:@"videoOnlyStreams"] quality:quality];
        } else if ([type isEqualToString:@"ytapilegacy"]) {
            NSString *path = [NSString stringWithFormat:@"/direct_url?video_id=%@&quality=%@", NPEncode(videoID), NPEncode(quality)];
            if ([codec isEqualToString:@"mpeg4"]) path = [path stringByAppendingString:@"&codec=mpeg4"];
            else if ([codec isEqualToString:@"h263"]) path = [path stringByAppendingString:@"&codec=h263"];
            url = [self urlForBase:base path:path];
        } else if ([type isEqualToString:@"yt2009"]) {
            NSString *path = nil;
            if ([codec isEqualToString:@"mpeg4"]) path = [NSString stringWithFormat:@"/http_mpeg4?v=%@", NPEncode(videoID)];
            else if ([codec isEqualToString:@"h263"]) path = [NSString stringWithFormat:@"/http_3gp_288?v=%@", NPEncode(videoID)];
            else if ([quality isEqualToString:@"480"]) path = [NSString stringWithFormat:@"/get_480?video_id=%@", NPEncode(videoID)];
            else if ([quality isEqualToString:@"720"]) path = [NSString stringWithFormat:@"/exp_hd?video_id=%@", NPEncode(videoID)];
            else if ([quality isEqualToString:@"1080"]) path = [NSString stringWithFormat:@"/exp_hd?video_id=%@&fhd=1", NPEncode(videoID)];
            else path = [NSString stringWithFormat:@"/channel_fh264_getvideo?v=%@", NPEncode(videoID)];
            url = [self urlForBase:base path:path];
            /* yt2009 responds with an HTTP redirect to the actual media stream.
               Let the media player follow it; do not download the movie into memory here. */
            return url;
        }
        if ([url hasPrefix:@"http://"] || [url hasPrefix:@"https://"]) return url;
    }
    return nil;
}

- (NSArray *)channelVideosForID:(NSString *)channelID provider:(NSString *)provider instance:(NSString *)instance {
    if ([channelID length] == 0) return [NSArray array];
    NSArray *providers = [self providersPrioritizingItem:[NSDictionary dictionaryWithObjectsAndKeys:
        (provider == nil ? @"" : provider), @"provider",
        (instance == nil ? @"" : instance), @"instance", nil]];
    NSUInteger i;
    for (i = 0; i < [providers count]; i++) {
        NSDictionary *p = [providers objectAtIndex:i];
        NSString *type = [p objectForKey:@"type"];
        NSString *base = [p objectForKey:@"base"];
        NSString *url = nil;
        if ([type isEqualToString:@"invidious"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/api/v1/channels/%@/videos?sort_by=newest", NPEncode(channelID)]];
        else if ([type isEqualToString:@"piped"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/channel/%@", NPEncode(channelID)]];
        else if ([type isEqualToString:@"ytapilegacy"])
            url = [self urlForBase:base path:[NSString stringWithFormat:@"/get_author_videos_by_id.php?channel_id=%@", NPEncode(channelID)]];
        else continue;
        id object = [self jsonFromURL:url method:@"GET" body:nil headers:nil];
        NSArray *videos = [self normalizedVideosFromObject:object provider:type base:base];
        if ([videos count] > 0) return videos;
    }
    return [NSArray array];
}

- (BOOL)refreshInstances {
    NSDictionary *object = [self jsonFromURL:_instancesURL method:@"GET" body:nil headers:nil];
    if (![object isKindOfClass:[NSDictionary class]]) return NO;
    NSArray *inv = [object objectForKey:@"invidious"];
    NSArray *yt = [object objectForKey:@"yt2009"];
    NSArray *piped = [object objectForKey:@"piped"];
    NSArray *type = [object objectForKey:@"typetype"];
    NSArray *legacy = [object objectForKey:@"ytapilegacy"];
    if (![inv isKindOfClass:[NSArray class]] || ![yt isKindOfClass:[NSArray class]] ||
        ![piped isKindOfClass:[NSArray class]] || ![legacy isKindOfClass:[NSArray class]]) return NO;
    [_invidious release]; _invidious = [inv copy];
    [_yt2009 release]; _yt2009 = [yt copy];
    [_piped release]; _piped = [piped copy];
    [_ytapi release]; _ytapi = [legacy copy];
    [_typetype release]; _typetype = ([type isKindOfClass:[NSArray class]] ? [type copy] : [[NSArray alloc] init]);
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:_invidious forKey:@"np_invidious"];
    [defaults setObject:_yt2009 forKey:@"np_yt2009"];
    [defaults setObject:_piped forKey:@"np_piped"];
    [defaults setObject:_ytapi forKey:@"np_ytapilegacy"];
    [defaults setObject:_typetype forKey:@"np_typetype"];
    [defaults setObject:[NSDate date] forKey:@"np_last_update"];
    return YES;
}

- (NSString *)instanceSummary {
    return [NSString stringWithFormat:@"Invidious: %lu\nPiped: %lu\nTypeType: %lu\nyt2009: %lu\nYtAPILegacy: %lu",
        (unsigned long)[_invidious count], (unsigned long)[_piped count],
        (unsigned long)[_typetype count], (unsigned long)[_yt2009 count], (unsigned long)[_ytapi count]];
}
@end
