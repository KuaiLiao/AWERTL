//
//  AWERTLYYTextAdaption.m
//  Pods
//
//  Created by ByteDance on 2018/12/9.
//

#import "YYLabel+AWERTL.h"
#import "AWERTLSwizzle.h"
#import "AWERTLInternal.h"

@protocol AWERTLLabelProperties <NSObject>
@property (nonatomic) NSTextAlignment textAlignment;
@property (nonatomic, readonly) BOOL ignoreCommonProperties;
@property (nonatomic, readonly) NSAttributedString *attributedText;
@end

static BOOL AWERTLIgnoresLabelProperties(id<AWERTLLabelProperties> label) {
    return [label respondsToSelector:@selector(ignoreCommonProperties)] && label.ignoreCommonProperties;
}

static BOOL AWERTLHasMixedParagraphStyles(NSAttributedString *text) {
    if (!text.length) return NO;
    NSRange range;
    [text attribute:NSParagraphStyleAttributeName atIndex:0 longestEffectiveRange:&range inRange:NSMakeRange(0, text.length)];
    return range.length != text.length;
}

@implementation AWERTLYYTextAdaption

// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load
{
    Class cls = NSClassFromString(@"YYLabel");
    if (![cls isSubclassOfClass:UIView.class] || [cls isSubclassOfClass:UILabel.class]) return;
    SEL selector = @selector(setTextAlignment:);
    typedef void (*Setter)(id, SEL, NSTextAlignment);
    BOOL installed = AWERTLSwizzle(cls, selector, class_getInstanceMethod(UILabel.class, selector), ^id(AWERTLOriginalIMP original) {
        return ^(UIView<AWERTLLabelProperties> *view, NSTextAlignment alignment) {
            if (AWERTLIgnoresLabelProperties(view)) {
                ((Setter)original())(view, selector, alignment);
                return;
            }
            void (^apply)(UIView *, BOOL) = ^(UIView *receiver, BOOL rtl) {
                if (AWERTLIgnoresLabelProperties((id)receiver)) return;
                ((Setter)original())(receiver, selector, AWERTLTextAlignment(alignment, rtl));
            };
            if (!objc_getAssociatedObject(view, @selector(awertl_applyTextDirection:))) {
                [AWERTLManager.sharedInstance registerUIElement:view];
            }
            objc_setAssociatedObject(view, @selector(awertl_applyTextDirection:), apply, OBJC_ASSOCIATION_COPY_NONATOMIC);
            apply(view, AWERTLShouldAdapt(view));
        };
    });
    if (!installed) return;

    // Both content setters can change the alignment ivar without calling setTextAlignment:.
    Method getter = class_getInstanceMethod(cls, @selector(textAlignment));
    Method prototype = class_getInstanceMethod(UILabel.class, @selector(textAlignment));
    if (!getter || strcmp(method_getTypeEncoding(getter), method_getTypeEncoding(prototype)) != 0) return;
    Method contentSetter = class_getInstanceMethod(UILabel.class, @selector(setAttributedText:));
    for (NSString *name in @[@"setTextLayout:", @"setAttributedText:"]) {
        SEL content = NSSelectorFromString(name);
        AWERTLSwizzle(cls, content, contentSetter, ^id(AWERTLOriginalIMP original) {
            return ^(UIView<AWERTLLabelProperties> *view, id value) {
                ((void (*)(id, SEL, id))original())(view, content, value);
                NSAttributedString *text = [value isKindOfClass:NSAttributedString.class] ? value : nil;
                if (!text && [view respondsToSelector:@selector(attributedText)]) text = view.attributedText;
                if (AWERTLIgnoresLabelProperties(view) || !value || AWERTLHasMixedParagraphStyles(text)) {
                    objc_setAssociatedObject(view, @selector(awertl_applyTextDirection:), nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
                    return;
                }
                view.textAlignment = view.textAlignment;
            };
        });
    }
}

@end
