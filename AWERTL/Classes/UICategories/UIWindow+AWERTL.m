///
///  UIWindow+AWERTL.m
///  AWERTL
///
///  Created by ByteDance on 2018/9/10.
///

#import "UIWindow+AWERTL.h"
#import "UIView+AWERTL.h"
#import "AWERTLDefinitions.h"
#import "AWERTLManager.h"
#import "AWERTLInternal.h"

@implementation UIWindow (AWERTL)

+ (void)awertl_load
{
    ALPSwizzle(self, initWithFrame:, initAWERTLWithFrame:);
    ALPSwizzle(self, initWithWindowScene:, initAWERTLWithWindowScene:);
    ALPSwizzle(self, safeAreaInsetsDidChange, awertl_windowSafeAreaInsetsDidChange);
    [[NSNotificationCenter defaultCenter] addObserverForName:UIWindowDidBecomeVisibleNotification
                                                     object:nil queue:nil usingBlock:^(NSNotification *note) {
        [(UIWindow *)note.object awertl_registerWindow];
    }];
}

- (void)awertl_windowSafeAreaInsetsDidChange
{
    [self awertl_windowSafeAreaInsetsDidChange];
    if ([self awertl_updateHorizontalInsetDelta] && AWERTLManager.sharedInstance.enableRTL) {
        [self awertl_renewLayerTransformForceRecursively:YES];
    }
}

- (BOOL)awertl_updateHorizontalInsetDelta
{
    UIEdgeInsets insets = self.safeAreaInsets;
    CGFloat delta = insets.right - insets.left;
    if (self.awertl_horizontalInsetDelta == delta) return NO;
    objc_setAssociatedObject(self, @selector(awertl_horizontalInsetDelta), @(delta), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return YES;
}

- (CGFloat)awertl_horizontalInsetDelta
{
    return [objc_getAssociatedObject(self, _cmd) doubleValue];
}

- (instancetype)initAWERTLWithFrame:(CGRect)frame
{
    self = [self initAWERTLWithFrame:frame];
    [self awertl_registerWindow];
    return self;
}

- (instancetype)initAWERTLWithWindowScene:(UIWindowScene *)scene
{
    self = [self initAWERTLWithWindowScene:scene];
    [self awertl_registerWindow];
    return self;
}

- (void)awertl_registerWindow
{
    [[AWERTLManager sharedInstance] registerUIElement:self];
    BOOL changed = [self awertl_updateHorizontalInsetDelta];
    [self awertl_renewLayerTransformForceRecursively:changed];
}

- (AWERTLViewType)awertl_automaticViewType
{
    if ([self isKindOfClass:NSClassFromString(@"UIRemoteKeyboardWindow")]) {
        return AWERTLViewTypeNormal;
    }
    if ([self isKindOfClass:NSClassFromString(@"UIStatusBarWindow")]) {
        return AWERTLViewTypeNormal;
    }
    if ([self isKindOfClass:NSClassFromString(@"UITextEffectsWindow")]) {
        return AWERTLViewTypeNormal;
    }
    return AWERTLViewTypeFlip;
}

@end
