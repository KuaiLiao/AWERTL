//
//  AWERTLWhiteListManager.m
//  AWERTL
//
//  Created by ByteDanceon 2018/12/6.
//

#import "AWERTLWhiteListManager.h"
#import <objc/runtime.h>
#import "AWERTLInternal.h"

static NSMapTable<Class, NSNumber *> *classRules;

static AWERTLViewType AWERTLNormalView(id view, SEL selector) {
    return AWERTLViewTypeNormal;
}

@implementation AWERTLWhiteListManager

+ (void)setAutomaticViewType:(AWERTLViewType)type forViewClass:(Class)viewClass
{
    NSParameterAssert([NSThread isMainThread]);
    NSParameterAssert([viewClass isSubclassOfClass:UIView.class]);
    if (type == AWERTLViewTypeAuto) {
        [classRules removeObjectForKey:viewClass];
    } else {
        if (!classRules) classRules = [NSMapTable strongToStrongObjectsMapTable];
        [classRules setObject:@(type) forKey:viewClass];
    }
}

+ (AWERTLViewType)awertl_ruleForClass:(Class)viewClass
{
    if (!classRules.count) return AWERTLViewTypeAuto;
    for (Class cls = viewClass; cls != Nil; cls = class_getSuperclass(cls)) {
        NSNumber *rule = [classRules objectForKey:cls];
        if (rule) return rule.unsignedIntegerValue;
    }
    return AWERTLViewTypeAuto;
}

// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load
{
    NSArray *names = @[@"UILabel", @"UITextView", @"UITextField", @"WKWebView", @"UIImageView",
                       @"UISearchBar", @"PUPhotosSectionHeaderContentView", @"UITableViewIndex",
                       @"YYLabel", @"LOTAnimationView", @"LottieAnimationView", @"Lottie.LottieAnimationView",
                       @"_UIRemoteView", @"UIAutocorrectTextView", @"RCTRootView"];
    SEL selector = @selector(awertl_automaticViewType);
    const char *encoding = method_getTypeEncoding(class_getInstanceMethod(UIView.class, selector));
    for (NSString *name in names) {
        Class cls = NSClassFromString(name);
        // Existing class implementations, including app-supplied overrides, win.
        if (cls) class_addMethod(cls, selector, (IMP)AWERTLNormalView, encoding);
    }
}

@end
