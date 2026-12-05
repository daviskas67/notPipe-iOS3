#import <UIKit/UIKit.h>

@interface NPCommentCell : UITableViewCell {
    UIImageView *_avatar;
    UILabel *_author;
    UILabel *_date;
    UILabel *_body;
}
+ (CGFloat)heightForWidth:(CGFloat)width text:(NSString *)text;
- (void)setComment:(NSDictionary *)comment;
@end
