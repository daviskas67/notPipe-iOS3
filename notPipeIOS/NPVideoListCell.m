#import "NPVideoListCell.h"
#import "NPAsyncImageView.h"

@implementation NPVideoListCell

+ (CGFloat)heightForWidth:(CGFloat)width {
    CGFloat thumbWidth = width - 24.0;
    return 8.0 + thumbWidth * 0.5625 + 8.0 + 44.0 + 10.0;
}

- (id)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) {
        self.backgroundColor = [UIColor colorWithRed:0.105 green:0.117 blue:0.125 alpha:1.0];
        self.contentView.backgroundColor = self.backgroundColor;
        self.selectionStyle = UITableViewCellSelectionStyleGray;

        _thumbnail = [[NPAsyncImageView alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
        _thumbnail.contentMode = UIViewContentModeScaleAspectFill;
        _thumbnail.clipsToBounds = YES;
        _thumbnail.backgroundColor = [UIColor colorWithWhite:0.16 alpha:1.0];
        [self.contentView addSubview:_thumbnail];

        _durationLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
        _durationLabel.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.78];
        _durationLabel.textColor = [UIColor whiteColor];
        _durationLabel.font = [UIFont boldSystemFontOfSize:11.0];
        _durationLabel.textAlignment = UITextAlignmentRight;
        _durationLabel.text = @"";
        [self.contentView addSubview:_durationLabel];

        _channelImage = [[NPAsyncImageView alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
        _channelImage.contentMode = UIViewContentModeScaleAspectFill;
        _channelImage.clipsToBounds = YES;
        _channelImage.backgroundColor = [UIColor colorWithWhite:0.22 alpha:1.0];
        [self.contentView addSubview:_channelImage];

        _titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.textColor = [UIColor colorWithWhite:0.94 alpha:1.0];
        _titleLabel.font = [UIFont boldSystemFontOfSize:14.5];
        _titleLabel.numberOfLines = 2;
        [self.contentView addSubview:_titleLabel];

        _channelLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
        _channelLabel.backgroundColor = [UIColor clearColor];
        _channelLabel.textColor = [UIColor colorWithWhite:0.72 alpha:1.0];
        _channelLabel.font = [UIFont systemFontOfSize:12.0];
        _channelLabel.numberOfLines = 1;
        [self.contentView addSubview:_channelLabel];

        _metaLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 0, 0)];
        _metaLabel.backgroundColor = [UIColor clearColor];
        _metaLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
        _metaLabel.font = [UIFont systemFontOfSize:10.0];
        _metaLabel.numberOfLines = 1;
        [self.contentView addSubview:_metaLabel];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    CGFloat thumbWidth = width - 24.0;
    CGFloat thumbHeight = thumbWidth * 0.5625;
    _thumbnail.frame = CGRectMake(12.0, 8.0, thumbWidth, thumbHeight);
    CGSize durationSize = [_durationLabel.text sizeWithFont:_durationLabel.font];
    _durationLabel.frame = CGRectMake(width - durationSize.width - 26.0,
        8.0 + thumbHeight - 22.0, durationSize.width + 10.0, 18.0);
    CGFloat infoY = 8.0 + thumbHeight + 8.0;
    _channelImage.frame = CGRectMake(12.0, infoY, 42.0, 42.0);
    _titleLabel.frame = CGRectMake(64.0, infoY, width - 76.0, 30.0);
    _channelLabel.frame = CGRectMake(64.0, infoY + 29.0, width - 76.0, 15.0);
    _metaLabel.frame = CGRectMake(64.0, infoY + 43.0, width - 76.0, 12.0);
}

- (void)setVideo:(NSDictionary *)video {
    _titleLabel.text = [video objectForKey:@"title"];
    _channelLabel.text = [video objectForKey:@"channel"];
    NSMutableArray *meta = [NSMutableArray array];
    NSString *views = [video objectForKey:@"views"];
    NSString *duration = [video objectForKey:@"duration"];
    if ([views length] > 0) [meta addObject:[NSString stringWithFormat:@"%@ views", views]];
    if ([duration length] > 0) [meta addObject:duration];
    _metaLabel.text = [meta componentsJoinedByString:@"  ·  "];
    _durationLabel.text = ([duration length] > 0 ? [NSString stringWithFormat:@" %@ ", duration] : @"");
    [_thumbnail setImageURL:[video objectForKey:@"thumbnail"]];
    [_channelImage setImageURL:[video objectForKey:@"channelThumbnail"]];
    [self setNeedsLayout];
}

- (void)dealloc {
    [_thumbnail release];
    [_channelImage release];
    [_durationLabel release];
    [_titleLabel release];
    [_channelLabel release];
    [_metaLabel release];
    [super dealloc];
}
@end
