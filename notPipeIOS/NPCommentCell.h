#import <UIKit/UIKit.h>
#import "NPAsyncImageView.h"

@interface NPCommentCell : UITableViewCell {
    NPAsyncImageView *_avatar;
    UILabel *_author;
    UILabel *_date;
    UILabel *_body;
}
+ (CGFloat)heightForWidth:(CGFloat)width text:(NSString *)text;
- (void)setComment:(NSDictionary *)comment;
@end
