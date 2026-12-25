///
///  UITextView+AWERTL.m
///  AWERTL
///
///  Created by ByteDance on 2018/12/6.
///

#import "UITextView+AWERTL.h"
#import "AWERTLDefinitions.h"
#import "AWERTLInternal.h"

static UIEdgeInsets AWERTLInsets(UIEdgeInsets insets, BOOL rtl) {
    return rtl ? UIEdgeInsetsMake(insets.top, insets.right, insets.bottom, insets.left) : insets;
}

@implementation UITextView (AWERTL)

+ (void)awertl_load
{
    ALPSwizzle(self, setTextAlignment:, awertl_setTextAlignment:);
    ALPSwizzle(self, initWithCoder:, initAWERTLWithCoder:);
    ALPSwizzle(self, setTextContainerInset:, awertl_setTextContainerInset:);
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
    NSValue *value = objc_getAssociatedObject(self, @selector(awertl_setTextContainerInset:));
    if (value) {
        UIEdgeInsets target = AWERTLInsets(value.UIEdgeInsetsValue, rtl);
        if (!UIEdgeInsetsEqualToEdgeInsets(self.textContainerInset, target)) [self awertl_setTextContainerInset:target];
    }
}

- (void)awertl_setTextContainerInset:(UIEdgeInsets)insets
{
    /// 与对齐方式一样，始终从原始边距计算显示值，保证多次切换和进入原生子树时可恢复。
    if (!objc_getAssociatedObject(self, @selector(awertl_setTextContainerInset:))) [AWERTLManager.sharedInstance registerUIElement:self];
    objc_setAssociatedObject(self, @selector(awertl_setTextContainerInset:), [NSValue valueWithUIEdgeInsets:insets], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self awertl_setTextContainerInset:AWERTLInsets(insets, AWERTLShouldAdapt(self))];
}

@end
