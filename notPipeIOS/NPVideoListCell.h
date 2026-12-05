#import <UIKit/UIKit.h>
#import "NPAsyncImageView.h"

@interface NPVideoListCell : UITableViewCell {
    NPAsyncImageView *_thumbnail;
    NPAsyncImageView *_channelImage;
    UILabel *_durationLabel;
    UILabel *_titleLabel;
    UILabel *_channelLabel;
    UILabel *_metaLabel;
}
+ (CGFloat)heightForWidth:(CGFloat)width;
- (void)setVideo:(NSDictionary *)video;
@end
