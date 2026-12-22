///
///  UITextField+AWERTL.m
///  AWERTL
///
///  Created by ByteDance on 2018/12/6.
///

#import "UITextField+AWERTL.h"
#import "AWERTLDefinitions.h"
#import "AWERTLInternal.h"

@implementation UITextField (AWERTL)

+ (void)awertl_load
{
    ALPSwizzle(self, setTextAlignment:, awertl_setTextAlignment:);
    ALPSwizzle(self, initWithCoder:, initAWERTLWithCoder:);
}

- (instancetype)initAWERTLWithCoder:(NSCoder *)coder
{
    self = [self initAWERTLWithCoder:coder];
    if (self && !objc_getAssociatedObject(self, @selector(awertl_setTextAlignment:))) {
        self.textAlignment = self.textAlignment;
    }
    return self;
}

- (void)awertl_setTextAlignment:(NSTextAlignment)alignment
{
    if (!objc_getAssociatedObject(self, @selector(awertl_setTextAlignment:))) [AWERTLManager.sharedInstance registerUIElement:self];
    objc_setAssociatedObject(self, @selector(awertl_setTextAlignment:), @(alignment), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self awertl_setTextAlignment:AWERTLTextAlignment(alignment, AWERTLShouldAdapt(self))];
}

- (void)awertl_applyTextDirection:(BOOL)rtl
{
    NSNumber *original = objc_getAssociatedObject(self, @selector(awertl_setTextAlignment:));
    if (original) {
        NSTextAlignment target = AWERTLTextAlignment(original.integerValue, rtl);
        if (self.textAlignment != target) [self awertl_setTextAlignment:target];
    }
}

@end
