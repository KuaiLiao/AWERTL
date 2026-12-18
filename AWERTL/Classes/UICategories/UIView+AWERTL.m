//
//  UIView+AWERTL.m
//  AWERTL
//
//  Created by ByteDance on 2018/9/10.
//

#import "UIView+AWERTL.h"
#import "CALayer+AWERTL.h"
#import <objc/runtime.h>
#import "AWERTLDefinitions.h"
#import "AWERTLManager.h"
#import "AWERTLInternal.h"

@interface UIView ()

@property (nonatomic, assign) AWERTLViewType awertl_lastType;
@property (nonatomic, assign) AWERTLViewType awertl_calculatedViewType;

@end

@implementation UIView (AWERTL)

#pragma mark - Swizzle
// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load
{
    ALPSwizzle(self, didMoveToSuperview, awertl_didMoveToSuperview);
    ALPSwizzle(self, didMoveToWindow, awertl_didMoveToWindow);
    ALPSwizzle(self, snapshotViewAfterScreenUpdates:, alp_snapshotViewAfterScreenUpdates:);
}

- (void)awertl_didMoveToSuperview
{
    [self awertl_didMoveToSuperview];
    [self awertl_renewLayerTransformForceRecursively:NO];
}

- (void)awertl_didMoveToWindow
{
    [self awertl_didMoveToWindow];
    // A window covers its attached subtree. Detached roots must still be restorable.
    if (!self.window && !self.superview) {
        [[AWERTLManager sharedInstance] registerUIElement:self];
    }
}

- (UIView *)alp_snapshotViewAfterScreenUpdates:(BOOL)afterUpdates
{
    UIView *res = [self alp_snapshotViewAfterScreenUpdates:afterUpdates];
    res.awertl_viewType = self.awertl_calculatedViewType;
    return res;
}


#pragma mark - Additional Properties
- (void)setAwertl_viewType:(AWERTLViewType)awertl_viewType
{
    if ([objc_getAssociatedObject(self, @selector(awertl_viewType)) integerValue] == awertl_viewType) {
        return;
    }
    objc_setAssociatedObject(self, @selector(awertl_viewType), @(awertl_viewType), OBJC_ASSOCIATION_RETAIN);
    if (!self.window) [[AWERTLManager sharedInstance] registerUIElement:self];
    [self awertl_renewLayerTransformForceRecursively:NO];
}

- (AWERTLViewType)awertl_viewType
{
    AWERTLViewType type = [self awertl_configuredViewType];
    return type == AWERTLViewTypeAuto ? [self awertl_defaultViewType] : type;
}

- (AWERTLViewType)awertl_configuredViewType
{
    AWERTLViewType type = [objc_getAssociatedObject(self, @selector(awertl_viewType)) integerValue];
    return type == AWERTLViewTypeAuto ? [AWERTLWhiteListManager awertl_ruleForClass:self.class] : type;
}

- (AWERTLViewType)awertl_defaultViewType
{
    return AWERTLViewTypeAuto;
}

- (void)setAwertl_lastType:(AWERTLViewType)awertl_lastType
{
    objc_setAssociatedObject(self, @selector(awertl_lastType), @(awertl_lastType), OBJC_ASSOCIATION_RETAIN);
}

- (AWERTLViewType)awertl_lastType
{
    return [objc_getAssociatedObject(self, _cmd) integerValue];
}

- (void)setAwertl_calculatedViewType:(AWERTLViewType)awertl_calculatedViewType
{
    objc_setAssociatedObject(self, @selector(awertl_calculatedViewType), @(awertl_calculatedViewType), OBJC_ASSOCIATION_RETAIN);
}

- (AWERTLViewType)awertl_calculatedViewType
{
    AWERTLViewType type = [objc_getAssociatedObject(self, _cmd) integerValue];
    if (type == AWERTLViewTypeAuto) {
        if (self.window) {
            [self awertl_updateCalculatedViewType];
            type = [objc_getAssociatedObject(self, _cmd) integerValue];
        } else {
            type = AWERTLViewTypeNormal;
        }
    }
    return type;
}

// Explicitly bypass parent-child mirroring cancellation; retain the extension library property name for caller compatibility.
- (void)setLm_awt_forceFlip_no_calculate:(BOOL)lm_awt_forceFlip_no_calculate {
    objc_setAssociatedObject(self, @selector(lm_awt_forceFlip_no_calculate), @(lm_awt_forceFlip_no_calculate), OBJC_ASSOCIATION_RETAIN);
    if (!self.window) [[AWERTLManager sharedInstance] registerUIElement:self];
    [self awertl_renewLayerTransformForceRecursively:NO];
}

- (BOOL)lm_awt_forceFlip_no_calculate {
    return [objc_getAssociatedObject(self, _cmd) boolValue];
}

#pragma mark - RTL
- (void)awertl_manageNavigationSemantics
{
    objc_setAssociatedObject(self, _cmd, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [[AWERTLManager sharedInstance] registerUIElement:self];
    [self awertl_updateSemantics:AWERTLShouldAdapt(self)];
}

- (void)awertl_updateSemantics:(BOOL)rtl
{
    // Only own unspecified attributes, and relinquish ownership if the app overrides one.
    NSNumber *owned = objc_getAssociatedObject(self, _cmd);
    BOOL nativeRoot = !rtl && AWERTLManager.sharedInstance.enableRTL && self.superview &&
        self.awertl_calculatedViewType == AWERTLViewTypeNormalWithAllDescendants &&
        self.superview.awertl_calculatedViewType != AWERTLViewTypeNormalWithAllDescendants;
    if (!rtl && !nativeRoot && !owned) return;
    UISemanticContentAttribute current = self.semanticContentAttribute;
    if (owned && current != owned.integerValue) {
        objc_setAssociatedObject(self, _cmd, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        owned = nil;
    }
    if (!owned && current != UISemanticContentAttributeUnspecified) return;
    UISemanticContentAttribute target = UISemanticContentAttributeUnspecified;
    if (nativeRoot) {
        // Do not inherit the mirrored window's physical LTR coordinate system.
        target = UISemanticContentAttributeForceRightToLeft;
    } else if (rtl) {
        if ([self isKindOfClass:UILabel.class] || [self isKindOfClass:UITextView.class] ||
            [self isKindOfClass:UITextField.class] || [self isKindOfClass:UIDatePicker.class]) {
            target = UISemanticContentAttributeForceRightToLeft;
        } else if ([self isKindOfClass:UIWindow.class] || [self isKindOfClass:UICollectionView.class] ||
                   [self isKindOfClass:UISearchBar.class] || objc_getAssociatedObject(self, @selector(awertl_manageNavigationSemantics))) {
            target = UISemanticContentAttributeForceLeftToRight;
        }
    }
    if (current == target) return;
    if (!self.window && !owned) [AWERTLManager.sharedInstance registerUIElement:self];
    objc_setAssociatedObject(self, _cmd, target == UISemanticContentAttributeUnspecified ? nil : @(target), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    self.semanticContentAttribute = target;
}

- (void)awertl_applyTextDirection:(BOOL)rtl
{
    void (^apply)(UIView *, BOOL) = objc_getAssociatedObject(self, _cmd);
    if (apply) apply(self, rtl);
}

- (void)awertl_renewLayerTransformForceRecursively:(BOOL)forceRecursively
{
    [self awertl_updateCalculatedViewType];
    AWERTLViewType updatedViewType = [self awertl_calculatedViewType];
    AWERTLViewType superViewCalculatedViewType = [self.superview awertl_calculatedViewType];
    BOOL shouldFlipCurrentView = updatedViewType == AWERTLViewTypeFlip || updatedViewType == AWERTLViewTypeFlipWithAllDescendants;
    BOOL shouldFlipSuperview = superViewCalculatedViewType == AWERTLViewTypeFlip || superViewCalculatedViewType == AWERTLViewTypeFlipWithAllDescendants;
    BOOL shouldSetFlipTransform = shouldFlipSuperview ^ shouldFlipCurrentView;
    if (self.lm_awt_forceFlip_no_calculate && superViewCalculatedViewType != AWERTLViewTypeNormalWithAllDescendants &&
        superViewCalculatedViewType != AWERTLViewTypeFlipWithAllDescendants) {
        shouldSetFlipTransform = YES;
    }
    if (shouldSetFlipTransform && [AWERTLManager sharedInstance].enableRTL) {
        self.layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    } else {
        self.layer.awertl_basicTransform = CGAffineTransformIdentity;
    }
    
    BOOL adapt = AWERTLShouldAdapt(self);
    [self awertl_updateSemantics:adapt];
    [self awertl_applyTextDirection:adapt];
    if (updatedViewType != self.awertl_lastType || forceRecursively) {
        [self.subviews enumerateObjectsUsingBlock:^(__kindof UIView * _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
            [obj awertl_renewLayerTransformForceRecursively:forceRecursively];
        }];
    }
    
    self.awertl_lastType = updatedViewType;
}

- (void)awertl_updateCalculatedViewType
{
    AWERTLViewType rtlType = [self awertl_viewType];
    if (rtlType == AWERTLViewTypeAuto) {
        rtlType = [self awertl_automaticViewType];
    }
    
    AWERTLViewType superViewCalculatedType = self.superview.awertl_calculatedViewType;
    if (superViewCalculatedType == AWERTLViewTypeFlipWithAllDescendants || superViewCalculatedType == AWERTLViewTypeNormalWithAllDescendants || rtlType == AWERTLViewTypeInherit) {
        self.awertl_calculatedViewType = self.superview ? superViewCalculatedType : AWERTLViewTypeNormal;
    } else {
        self.awertl_calculatedViewType = rtlType;
    }
}

#pragma mark - For Inherit
- (AWERTLViewType)awertl_automaticViewType
{
    return self.superview ? AWERTLViewTypeInherit : AWERTLViewTypeNormal;
}

@end
