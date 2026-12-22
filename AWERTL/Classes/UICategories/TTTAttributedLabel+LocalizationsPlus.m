//
//  TTTAttributedLabel+LocalizationsPlus.m
//  AWELocalizations-iOS
//
//  Created by ByteDance on 2018/2/22.
//

#import "TTTAttributedLabel+LocalizationsPlus.h"
#import "AWERTLSwizzle.h"
#import "AWERTLInternal.h"

@implementation AWERTLTTTAttributedLabel

// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load
{
    Class cls = NSClassFromString(@"TTTAttributedLabel");
    if (![cls isSubclassOfClass:UILabel.class]) return;
    SEL selector = @selector(textAlignment);
    typedef NSTextAlignment (*Getter)(id, SEL);
    AWERTLSwizzle(cls, selector, class_getInstanceMethod(UILabel.class, selector), ^id(AWERTLOriginalIMP original) {
        // Decoding and refresh must read the underlying alignment, not the display value.
        SEL raw = @selector(awertl_unadaptedTextAlignment);
        Method prototype = class_getInstanceMethod(UILabel.class, raw);
        AWERTLSwizzle(cls, raw, prototype, ^id(AWERTLOriginalIMP unused) {
            return ^NSTextAlignment(UIView *view) {
                return ((Getter)original())(view, selector);
            };
        });
        return ^NSTextAlignment(UIView *view) {
            NSTextAlignment alignment = ((Getter)original())(view, selector);
            return alignment == NSTextAlignmentNatural && AWERTLShouldAdapt(view) ? NSTextAlignmentRight : alignment;
        };
    });
}

@end
