#import <UIKit/UIKit.h>

@interface NPVideoListCell : UITableViewCell {
    UIImageView *_thumbnail;
    UIImageView *_channelImage;
    UILabel *_durationLabel;
    UILabel *_titleLabel;
    UILabel *_channelLabel;
    UILabel *_metaLabel;
}
+ (CGFloat)heightForWidth:(CGFloat)width;
- (void)setVideo:(NSDictionary *)video;
@end
