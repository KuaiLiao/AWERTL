//
//  UIWindow+AWERTL.m
//  AWERTL
//
//  Created by ByteDance on 2018/9/10.
//

#import "UIWindow+AWERTL.h"
#import "UIView+AWERTL.h"
#import "AWERTLDefinitions.h"
#import "AWERTLManager.h"

@implementation UIWindow (AWERTL)

// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load
{
    ALPSwizzle(self, initWithFrame:, initAWERTLWithFrame:);
    ALPSwizzle(self, initWithWindowScene:, initAWERTLWithWindowScene:);
    [[NSNotificationCenter defaultCenter] addObserverForName:UIWindowDidBecomeVisibleNotification
                                                     object:nil queue:nil usingBlock:^(NSNotification *note) {
        [(UIWindow *)note.object awertl_registerWindow];
    }];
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
    [self awertl_renewLayerTransformForceRecursively:NO];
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
