///
///  UILabel+AWERTL.m
///  AWERTL
///
///  Created by ByteDance on 2018/12/6.
///

#import "UILabel+AWERTL.h"
#import "AWERTLDefinitions.h"
#import "AWERTLInternal.h"

@implementation UILabel (AWERTL)

+ (void)awertl_load
{
    ALPSwizzle(self, setTextAlignment:, awertl_setTextAlignment:);
    ALPSwizzle(self, initWithCoder:, initAWERTLWithCoder:);
}

- (instancetype)initAWERTLWithCoder:(NSCoder *)coder
{
    self = [self initAWERTLWithCoder:coder];
    if (self && !objc_getAssociatedObject(self, @selector(awertl_setTextAlignment:))) {
        /// 第三方适配器可能把 Natural 显示为 Right；归档恢复时必须记录其未适配值。
        self.textAlignment = [self awertl_unadaptedTextAlignment];
    }
    return self;
}

- (NSTextAlignment)awertl_unadaptedTextAlignment
{
    return self.textAlignment;
}

- (void)awertl_setTextAlignment:(NSTextAlignment)alignment
{
    /// 保存业务输入，显示值单独换算；方向切换不能再次翻转已经适配过的值。
    if (!objc_getAssociatedObject(self, @selector(awertl_setTextAlignment:))) [AWERTLManager.sharedInstance registerUIElement:self];
    objc_setAssociatedObject(self, @selector(awertl_setTextAlignment:), @(alignment), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self awertl_setTextAlignment:AWERTLTextAlignmentForView(self, alignment, AWERTLShouldAdapt(self) && [self shouldUseFlippedTextAlignment])];
}

- (void)awertl_applyTextDirection:(BOOL)rtl
{
    NSNumber *original = objc_getAssociatedObject(self, @selector(awertl_setTextAlignment:));
    // 新挂载的控件也可能仍使用 UIKit 默认 Natural，先保存原值供后续恢复。
    if (!original && AWERTLNeedsNaturalLTR(self) && [self awertl_unadaptedTextAlignment] == NSTextAlignmentNatural) {
        original = @(NSTextAlignmentNatural);
        objc_setAssociatedObject(self, @selector(awertl_setTextAlignment:), original, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (original) {
        NSTextAlignment target = AWERTLTextAlignmentForView(self, original.integerValue, rtl && [self shouldUseFlippedTextAlignment]);
        if ([self awertl_unadaptedTextAlignment] != target) [self awertl_setTextAlignment:target];
    }
}

- (BOOL)shouldUseFlippedTextAlignment
{
    static dispatch_once_t onceToken;
    static NSArray<NSString *> *whiteListClasses;
    static NSArray<NSString *> *superviewWhiteListClasses;
    dispatch_once(&onceToken, ^{
        /// UITextFieldLabel
        whiteListClasses = @[ALPBase64Decode(@"VUlUZXh0RmllbGRMYWJlbA==")];
        /// UIDatePickerContentView
        superviewWhiteListClasses = @[ALPBase64Decode(@"VUlEYXRlUGlja2VyQ29udGVudFZpZXc=")];
    });
    for (NSString *className in whiteListClasses) {
        if ([self isKindOfClass:NSClassFromString(className)]) {
            return NO;
        }
    }
    for (NSString *className in superviewWhiteListClasses) {
        if ([self.superview isKindOfClass:NSClassFromString(className)]) {
            return NO;
        }
    }
    return YES;
}

@end
