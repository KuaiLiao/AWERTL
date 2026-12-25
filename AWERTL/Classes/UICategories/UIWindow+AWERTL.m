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
    // 窗口创建或首次显示时可能晚于语言设置，直接读取已保存的目标方向。
    [self awertl_updateWindowLayoutDirection];
    BOOL changed = [self awertl_updateHorizontalInsetDelta];
    [self awertl_renewLayerTransformForceRecursively:changed];
}

- (void)awertl_updateWindowLayoutDirection
{
    if (@available(iOS 17.0, *)) {
        if ([self awertl_automaticViewType] != AWERTLViewTypeFlip) {
            return;
        }
        id<UITraitOverrides> traits = self.traitOverrides;
        BOOL hasOverride = [traits containsTrait:UITraitLayoutDirection.class];
        NSArray *saved = objc_getAssociatedObject(self, _cmd);
        if (saved && (!hasOverride || traits.layoutDirection != [saved.lastObject integerValue])) {
            // UIKit 或接入方已替换覆盖，恢复系统模式时不回写过期值。
            saved = nil;
            objc_setAssociatedObject(self, _cmd, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        AWERTLLayoutDirection direction = AWERTLManager.sharedInstance.targetLayoutDirection;
        if (direction == AWERTLLayoutDirectionSystem) {
            if (saved) {
                id original = saved.firstObject;
                objc_setAssociatedObject(self, _cmd, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (original == NSNull.null) {
                    [traits removeTrait:UITraitLayoutDirection.class];
                } else {
                    traits.layoutDirection = [original integerValue];
                }
            }
            return;
        }
        UITraitEnvironmentLayoutDirection target = direction == AWERTLLayoutDirectionRightToLeft
            ? UITraitEnvironmentLayoutDirectionRightToLeft : UITraitEnvironmentLayoutDirectionLeftToRight;
        if (hasOverride && traits.layoutDirection == target) {
            return;
        }
        // 只覆盖窗口，保留 scene 与其余 trait；退出显式模式时归还窗口原来的覆盖。
        id original = saved.firstObject ?: (hasOverride ? @(traits.layoutDirection) : NSNull.null);
        objc_setAssociatedObject(self, _cmd, @[original, @(target)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        traits.layoutDirection = target;
    }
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
