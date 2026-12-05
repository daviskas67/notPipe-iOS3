#import "NPAsyncImageView.h"

static NSMutableDictionary *NPImageCache = nil;

@implementation NPAsyncImageView

+ (void)initialize {
    if (self == [NPAsyncImageView class]) {
        NPImageCache = [[NSMutableDictionary alloc] init];
    }
}

- (void)setImageURL:(NSString *)url {
    if ((_imageURL == url) || [_imageURL isEqualToString:url]) return;
    [_imageURL release];
    _imageURL = [url copy];
    self.image = nil;
    if ([_imageURL length] == 0) return;

    UIImage *cached = nil;
    @synchronized(NPImageCache) {
        cached = [[NPImageCache objectForKey:_imageURL] retain];
    }
    if (cached != nil) {
        self.image = cached;
        [cached release];
        return;
    }
    [self performSelectorInBackground:@selector(loadImageThread) withObject:nil];
}

- (void)loadImageThread {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSString *urlString = [_imageURL copy];
    UIImage *image = nil;
    NSURL *url = [NSURL URLWithString:urlString];
    if (url != nil) {
        NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
            cachePolicy:NSURLRequestReturnCacheDataElseLoad timeoutInterval:18.0];
        [request setValue:@"notPipe-iOS/0.2 (iPhone OS 3)" forHTTPHeaderField:@"User-Agent"];
        NSURLResponse *response = nil;
        NSError *error = nil;
        NSData *data = [NSURLConnection sendSynchronousRequest:request returningResponse:&response error:&error];
        if (error == nil && [data length] > 0) image = [UIImage imageWithData:data];
    }
    if (image != nil) {
        @synchronized(NPImageCache) {
            [NPImageCache setObject:image forKey:urlString];
            if ([NPImageCache count] > 80) {
                NSArray *keys = [NPImageCache allKeys];
                NSUInteger i;
                for (i = 0; i < [keys count] / 3; i++) [NPImageCache removeObjectForKey:[keys objectAtIndex:i]];
            }
        }
    }
    NSDictionary *payload = [NSDictionary dictionaryWithObjectsAndKeys:
        (image == nil ? (id)[NSNull null] : (id)image), @"image", urlString, @"url", nil];
    [self performSelectorOnMainThread:@selector(installImage:) withObject:payload waitUntilDone:NO];
    [urlString release];
    [pool drain];
}

- (void)installImage:(NSDictionary *)payload {
    NSString *url = [payload objectForKey:@"url"];
    if (![_imageURL isEqualToString:url]) return;
    id image = [payload objectForKey:@"image"];
    if (image != [NSNull null]) self.image = image;
}

- (void)dealloc {
    [_imageURL release];
    [super dealloc];
}
@end
