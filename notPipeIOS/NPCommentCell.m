#import "NPCommentCell.h"
#import "NPAsyncImageView.h"

@implementation NPCommentCell

+ (CGFloat)heightForWidth:(CGFloat)width text:(NSString *)text {
    CGFloat textWidth = width - 76.0;
    CGSize size = [text sizeWithFont:[UIFont systemFontOfSize:13.0]
                   constrainedToSize:CGSizeMake(textWidth, 1000)
                       lineBreakMode:UILineBreakModeWordWrap];
    return MAX(68.0, size.height + 38.0);
}

- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) {
        self.backgroundColor = [UIColor colorWithRed:27.0/255.0 green:30.0/255.0 blue:33.0/255.0 alpha:1.0];
        self.contentView.backgroundColor = self.backgroundColor;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _avatar = [[NPAsyncImageView alloc] initWithFrame:CGRectMake(12, 12, 42, 42)];
        _avatar.contentMode = UIViewContentModeScaleAspectFill;
        _avatar.clipsToBounds = YES;
        [self.contentView addSubview:_avatar];

        _author = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
        _author.backgroundColor = [UIColor clearColor];
        _author.textColor = [UIColor whiteColor];
        _author.font = [UIFont boldSystemFontOfSize:12.0];
        [self.contentView addSubview:_author];

        _date = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
        _date.backgroundColor = [UIColor clearColor];
        _date.textColor = [UIColor colorWithWhite:0.58 alpha:1.0];
        _date.font = [UIFont systemFontOfSize:10.0];
        [self.contentView addSubview:_date];

        _body = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
        _body.backgroundColor = [UIColor clearColor];
        _body.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
        _body.font = [UIFont systemFontOfSize:13.0];
        _body.numberOfLines = 0;
        [self.contentView addSubview:_body];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    _avatar.frame = CGRectMake(12, 12, 42, 42);
    _author.frame = CGRectMake(66, 10, width - 78, 17);
    _date.frame = CGRectMake(66, 28, width - 78, 14);
    CGSize bodySize = [_body.text sizeWithFont:_body.font constrainedToSize:CGSizeMake(width - 78, 1000) lineBreakMode:UILineBreakModeWordWrap];
    _body.frame = CGRectMake(66, 45, width - 78, MAX(18, bodySize.height));
}

- (void)setComment:(NSDictionary *)comment {
    [_avatar setImageURL:[comment objectForKey:@"avatar"]];
    _author.text = [comment objectForKey:@"author"];
    _date.text = [comment objectForKey:@"date"];
    _body.text = [comment objectForKey:@"text"];
    [self setNeedsLayout];
}

- (void)dealloc {
    [_avatar release];
    [_author release];
    [_date release];
    [_body release];
    [super dealloc];
}
@end
