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
    [self awertl_setTextAlignment:AWERTLTextAlignmentForView(self, alignment, AWERTLShouldAdapt(self))];
}

- (void)awertl_applyTextDirection:(BOOL)rtl
{
    NSNumber *original = objc_getAssociatedObject(self, @selector(awertl_setTextAlignment:));
    // 新挂载的控件也可能仍使用 UIKit 默认 Natural，先保存原值供后续恢复。
    if (!original && AWERTLNeedsNaturalLTR(self) && self.textAlignment == NSTextAlignmentNatural) {
        original = @(NSTextAlignmentNatural);
        objc_setAssociatedObject(self, @selector(awertl_setTextAlignment:), original, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (original) {
        NSTextAlignment target = AWERTLTextAlignmentForView(self, original.integerValue, rtl);
        if (self.textAlignment != target) [self awertl_setTextAlignment:target];
    }
}

@end
