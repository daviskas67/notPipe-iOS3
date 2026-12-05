#import "NPJSON.h"

@implementation NPJSONParser

+ (id)objectFromData:(NSData *)data {
    if (data == nil) return nil;
    NSString *source = [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease];
    if (source == nil) return nil;
    NPJSONParser *parser = [[[NPJSONParser alloc] init] autorelease];
    parser->_source = [source retain];
    parser->_position = 0;
    id result = [parser readValue];
    [parser skipWhitespace];
    if (parser->_position != [parser->_source length]) return nil;
    return result;
}

- (void)dealloc {
    [_source release];
    [super dealloc];
}

- (void)skipWhitespace {
    NSUInteger length = [_source length];
    while (_position < length) {
        unichar c = [_source characterAtIndex:_position];
        if (c == ' ' || c == '\n' || c == '\r' || c == '\t') _position++;
        else break;
    }
}

- (BOOL)consume:(unichar)c {
    [self skipWhitespace];
    if (_position < [_source length] && [_source characterAtIndex:_position] == c) {
        _position++;
        return YES;
    }
    return NO;
}

- (NSString *)readString {
    if (![self consume:'"']) return nil;
    NSMutableString *out = [NSMutableString string];
    NSUInteger length = [_source length];
    while (_position < length) {
        unichar c = [_source characterAtIndex:_position++];
        if (c == '"') return out;
        if (c == '\\' && _position < length) {
            unichar e = [_source characterAtIndex:_position++];
            switch (e) {
                case '"': [out appendString:@"\""]; break;
                case '\\': [out appendString:@"\\"]; break;
                case '/': [out appendString:@"/"]; break;
                case 'b': [out appendString:@"\b"]; break;
                case 'f': [out appendString:@"\f"]; break;
                case 'n': [out appendString:@"\n"]; break;
                case 'r': [out appendString:@"\r"]; break;
                case 't': [out appendString:@"\t"]; break;
                case 'u': {
                    if (_position + 4 > length) return nil;
                    NSString *hex = [_source substringWithRange:NSMakeRange(_position, 4)];
                    unsigned int value = 0;
                    NSScanner *scanner = [NSScanner scannerWithString:hex];
                    if (![scanner scanHexInt:&value]) return nil;
                    _position += 4;
                    unichar decoded = (unichar)value;
                    [out appendString:[NSString stringWithCharacters:&decoded length:1]];
                    break;
                }
                default: return nil;
            }
        } else {
            [out appendString:[NSString stringWithCharacters:&c length:1]];
        }
    }
    return nil;
}

- (id)readArray {
    if (![self consume:'[']) return nil;
    NSMutableArray *array = [NSMutableArray array];
    [self skipWhitespace];
    if ([self consume:']']) return array;
    while (_position < [_source length]) {
        id value = [self readValue];
        if (value == nil) return nil;
        [array addObject:value];
        [self skipWhitespace];
        if ([self consume:']']) return array;
        if (![self consume:',']) return nil;
    }
    return nil;
}

- (id)readObject {
    if (![self consume:'{']) return nil;
    NSMutableDictionary *dictionary = [NSMutableDictionary dictionary];
    [self skipWhitespace];
    if ([self consume:'}']) return dictionary;
    while (_position < [_source length]) {
        NSString *key = [self readString];
        if (key == nil || ![self consume:':']) return nil;
        id value = [self readValue];
        if (value == nil) return nil;
        [dictionary setObject:value forKey:key];
        [self skipWhitespace];
        if ([self consume:'}']) return dictionary;
        if (![self consume:',']) return nil;
    }
    return nil;
}

- (id)readNumber {
    NSUInteger start = _position;
    NSUInteger length = [_source length];
    while (_position < length) {
        unichar c = [_source characterAtIndex:_position];
        if ((c >= '0' && c <= '9') || c == '-' || c == '+' || c == '.' || c == 'e' || c == 'E') _position++;
        else break;
    }
    if (_position == start) return nil;
    NSString *number = [_source substringWithRange:NSMakeRange(start, _position - start)];
    if ([number rangeOfString:@"."].location != NSNotFound ||
        [number rangeOfString:@"e" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        return [NSNumber numberWithDouble:[number doubleValue]];
    }
    return [NSNumber numberWithLongLong:[number longLongValue]];
}

- (id)readValue {
    [self skipWhitespace];
    if (_position >= [_source length]) return nil;
    unichar c = [_source characterAtIndex:_position];
    if (c == '{') return [self readObject];
    if (c == '[') return [self readArray];
    if (c == '"') return [self readString];
    if (c == '-' || (c >= '0' && c <= '9')) return [self readNumber];
    if (_position + 4 <= [_source length] &&
        [[_source substringWithRange:NSMakeRange(_position, 4)] isEqualToString:@"true"]) {
        _position += 4; return [NSNumber numberWithBool:YES];
    }
    if (_position + 5 <= [_source length] &&
        [[_source substringWithRange:NSMakeRange(_position, 5)] isEqualToString:@"false"]) {
        _position += 5; return [NSNumber numberWithBool:NO];
    }
    if (_position + 4 <= [_source length] &&
        [[_source substringWithRange:NSMakeRange(_position, 4)] isEqualToString:@"null"]) {
        _position += 4; return [NSNull null];
    }
    return nil;
}
@end
