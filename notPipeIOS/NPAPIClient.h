#import <Foundation/Foundation.h>

@interface NPAPIClient : NSObject {
    NSArray *_invidious;
    NSArray *_piped;
    NSArray *_typetype;
    NSArray *_ytapi;
    NSArray *_yt2009;
    NSString *_instancesURL;
    NSString *_preferredQuality;
}
+ (NPAPIClient *)sharedClient;
- (NSArray *)popularVideos;
- (NSArray *)searchVideos:(NSString *)query;
- (NSArray *)relatedVideosForItem:(NSDictionary *)item detail:(NSDictionary **)detailOut;
- (NSArray *)commentsForItem:(NSDictionary *)item;
- (NSDictionary *)videoDetailsForItem:(NSDictionary *)item;
- (NSString *)streamURLForItem:(NSDictionary *)item quality:(NSString *)quality codec:(NSString *)codec;
- (NSArray *)channelVideosForID:(NSString *)channelID provider:(NSString *)provider instance:(NSString *)instance;
- (BOOL)refreshInstances;
- (NSString *)instanceSummary;
- (NSString *)preferredQuality;
- (void)setPreferredQuality:(NSString *)quality;
@end
