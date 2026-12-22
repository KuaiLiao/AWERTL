//
//  ALPMasonryAdaption.m
//  AWELocalizations-iOS
//
//  Created by ByteDance on 2018/2/11.
//

#import "Masonry+AWERTL.h"
#import "AWERTLSwizzle.h"
#import <UIKit/UIKit.h>

@implementation AWERTLMasonryAdaption

+ (void)awertl_load
{
    Class cls = NSClassFromString(@"MASViewAttribute");
    if (!cls) return;

    // Both sides of a constraint, including chained and layout guide attributes,
    // go through this getter. Leave UIKit's own directional constraints alone.
    SEL selector = NSSelectorFromString(@"layoutAttribute");
    Method prototype = class_getInstanceMethod(NSLayoutConstraint.class, @selector(firstAttribute));
    typedef NSLayoutAttribute (*Getter)(id, SEL);
    AWERTLSwizzle(cls, selector, prototype, ^id(AWERTLOriginalIMP original) {
        return ^NSLayoutAttribute(id attribute) {
            NSLayoutAttribute value = ((Getter)original())(attribute, selector);
            switch (value) {
                case NSLayoutAttributeLeading: return NSLayoutAttributeLeft;
                case NSLayoutAttributeTrailing: return NSLayoutAttributeRight;
                case NSLayoutAttributeLeadingMargin: return NSLayoutAttributeLeftMargin;
                case NSLayoutAttributeTrailingMargin: return NSLayoutAttributeRightMargin;
                default: return value;
            }
        };
    });
}

@end
