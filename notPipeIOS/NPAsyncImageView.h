#import <UIKit/UIKit.h>

@interface NPAsyncImageView : UIImageView {
    NSString *_imageURL;
}
- (void)setImageURL:(NSString *)url;
@end
