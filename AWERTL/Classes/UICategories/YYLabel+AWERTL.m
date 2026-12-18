//
//  AWERTLYYTextAdaption.m
//  Pods
//
//  Created by ByteDance on 2018/12/9.
//

#import "YYLabel+AWERTL.h"
#import "AWERTLSwizzle.h"
#import "AWERTLInternal.h"

@implementation AWERTLYYTextAdaption

// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load
{
    Class cls = NSClassFromString(@"YYLabel");
    if (![cls isSubclassOfClass:UIView.class] || [cls isSubclassOfClass:UILabel.class]) return;
    SEL selector = @selector(setTextAlignment:);
    typedef void (*Setter)(id, SEL, NSTextAlignment);
    AWERTLSwizzle(cls, selector, class_getInstanceMethod(UILabel.class, selector), ^id(AWERTLOriginalIMP original) {
        return ^(UIView *view, NSTextAlignment alignment) {
            void (^apply)(UIView *, BOOL) = ^(UIView *receiver, BOOL rtl) {
                ((Setter)original())(receiver, selector, AWERTLTextAlignment(alignment, rtl));
            };
            if (!objc_getAssociatedObject(view, @selector(awertl_applyTextDirection:))) {
                [AWERTLManager.sharedInstance registerUIElement:view];
            }
            objc_setAssociatedObject(view, @selector(awertl_applyTextDirection:), apply, OBJC_ASSOCIATION_COPY_NONATOMIC);
            apply(view, AWERTLShouldAdapt(view));
        };
    });
}

@end
