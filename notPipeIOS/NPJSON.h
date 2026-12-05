#import <Foundation/Foundation.h>

@interface NPJSONParser : NSObject {
    NSString *_source;
    NSUInteger _position;
}
+ (id)objectFromData:(NSData *)data;
@end
