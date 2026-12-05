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
- (BOOL)refreshInstances;
- (void)setInstancesURL:(NSString *)url;
- (NSArray *)popularVideos;
- (NSArray *)searchVideos:(NSString *)query;
- (NSArray *)searchSuggestions:(NSString *)query;
- (NSDictionary *)videoDetailsForItem:(NSDictionary *)item;
- (NSArray *)relatedVideosForItem:(NSDictionary *)item detail:(NSDictionary **)detailOut;
- (NSArray *)commentsForItem:(NSDictionary *)item;
- (NSDictionary *)channelDetailsForID:(NSString *)channelID provider:(NSString *)provider instance:(NSString *)instance;
- (NSArray *)channelVideosForID:(NSString *)channelID provider:(NSString *)provider instance:(NSString *)instance sort:(NSInteger)sort;
- (NSString *)streamURLForItem:(NSDictionary *)item quality:(NSString *)quality codec:(NSString *)codec;
- (NSString *)preferredQuality;
- (void)setPreferredQuality:(NSString *)quality;
- (NSString *)instanceSummary;
- (BOOL)isLoggedIn;
- (NSDictionary *)startLogin;
- (BOOL)checkLoginStatus;
- (void)logout;
- (NSArray *)subscriptionsVideos;
- (NSArray *)historyVideos;
- (NSArray *)subscribedChannels;
- (NSDictionary *)profileInfo;
- (BOOL)rateVideo:(NSString *)videoID rating:(NSInteger)rating;
- (BOOL)setSubscribed:(BOOL)subscribed channelID:(NSString *)channelID;
@end
