///
///  UIView+AWERTL.m
///  AWERTL
///
///  Created by ByteDance on 2018/9/10.
///

#import "UIView+AWERTL.h"
#import "CALayer+AWERTL.h"
#import <objc/runtime.h>
#import "AWERTLDefinitions.h"
#import "AWERTLManager.h"
#import "AWERTLInternal.h"

static char AWERTLPageInsetDeltaKey;

static BOOL AWERTLIsBarContainer(UIViewController *controller) {
    return [controller isKindOfClass:UINavigationController.class] ||
           [controller isKindOfClass:UITabBarController.class];
}

// 只保留实际显示的系统栏的物理方向，隐藏栏不能抵消其自定义兄弟视图的镜像。
static BOOL AWERTLShowsSystemBar(UIViewController *controller) {
    if ([controller isKindOfClass:UINavigationController.class]) {
        UINavigationController *navigation = (UINavigationController *)controller;
        return !navigation.navigationBarHidden && !navigation.navigationBar.hidden;
    }
    if ([controller isKindOfClass:UITabBarController.class]) {
        UITabBarController *tabs = (UITabBarController *)controller;
        // 新系统可通过控制器 API 隐藏栏，栏本身的 hidden 不一定同步。
        if (@available(iOS 18.0, *)) {
            if (tabs.isTabBarHidden) {
                return NO;
            }
        }
        return !tabs.tabBar.hidden;
    }
    return NO;
}

// 栏容器的物理方向不传给内容页。跳过连续的自动/继承容器，保留显式方向。
static AWERTLViewType AWERTLBarContentType(UIViewController *container) {
    UIView *source = nil;
    while (AWERTLShowsSystemBar(container)) {
        UIView *view = container.viewIfLoaded;
        AWERTLViewType type = view.awertl_viewType;
        if (type != AWERTLViewTypeAuto && type != AWERTLViewTypeInherit) {
            return view.awertl_calculatedViewType;
        }
        source = view.superview;
        container = container.parentViewController;
    }
    return source ? source.awertl_calculatedViewType : AWERTLViewTypeInherit;
}

static BOOL AWERTLIsOwnedBar(UIView *view) {
    if (![view isKindOfClass:UINavigationBar.class] && ![view isKindOfClass:UITabBar.class]) {
        return NO;
    }
    // 新系统的栏可能包在中间容器里，沿父视图找到所属的控制器。
    for (UIView *ancestor = view.superview; ancestor; ancestor = ancestor.superview) {
        UIViewController *owner = (id)ancestor.nextResponder;
        if ([owner isKindOfClass:UINavigationController.class]) {
            return ((UINavigationController *)owner).navigationBar == view;
        }
        if ([owner isKindOfClass:UITabBarController.class]) {
            return ((UITabBarController *)owner).tabBar == view && AWERTLShowsSystemBar(owner);
        }
        if ([owner isKindOfClass:UIViewController.class]) {
            return NO;
        }
    }
    return NO;
}

@implementation UIViewController (AWERTLSafeArea)

/// 该控制器视图的安全区应处于的方向：镜像为 delta，物理方向为 0。
/// 非全宽的视图不换算，沿用父控制器的方向。
- (CGFloat)awertl_targetInsetOrientationWithDelta:(CGFloat)delta window:(UIWindow *)window {
    UIView *view = self.viewIfLoaded;
    if (!view || view.window != window ||
        CGRectGetWidth(view.bounds) != CGRectGetWidth(window.bounds)) {
        return [self.parentViewController awertl_targetInsetOrientationWithDelta:delta
                                                                          window:window];
    }
    AWERTLViewType type = view.awertl_calculatedViewType;
    return type == AWERTLViewTypeFlip || type == AWERTLViewTypeFlipWithAllDescendants ? delta : 0;
}

- (void)awertl_updatePageSafeArea {
    UIWindow *window = self.viewIfLoaded.window;
    CGFloat previous = [objc_getAssociatedObject(self, &AWERTLPageInsetDeltaKey) doubleValue];
    CGFloat delta = AWERTLManager.sharedInstance.enableRTL ? window.awertl_horizontalInsetDelta : 0;
    if (!delta && !previous) {
        return;
    }

    // UIKit 把父控制器换算后的安全区继承给子控制器，所以只补偿与父级方向的差值：
    // 内容页相对导航容器 +delta，导航容器相对已镜像的父容器 -delta，同向的子控制器为 0。
    if (delta) {
        delta = [self awertl_targetInsetOrientationWithDelta:delta window:window] -
                [self.parentViewController awertl_targetInsetOrientationWithDelta:delta
                                                                           window:window];
    }
    if (previous == delta) {
        return;
    }

    UIEdgeInsets insets = self.additionalSafeAreaInsets;
    insets.left += delta - previous;
    insets.right -= delta - previous;
    objc_setAssociatedObject(
        self, &AWERTLPageInsetDeltaKey, delta ? @(delta) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self awertl_setAdditionalSafeAreaInsets:insets];
}

- (void)awertl_viewWillLayoutSubviews {
    [self awertl_viewWillLayoutSubviews];
    if (AWERTLManager.sharedInstance.enableRTL) {
        // 栏可在视图挂载后隐藏；布局时只在容器方向变化时刷新整棵子树。
        UIView *view = self.viewIfLoaded;
        if (AWERTLIsBarContainer(self) && view.window.awertl_horizontalInsetDelta) {
            AWERTLViewType previous = view.awertl_calculatedViewType;
            [view awertl_updateCalculatedViewType];
            if (previous != view.awertl_calculatedViewType) {
                [view awertl_renewLayerTransformForceRecursively:YES];
                return;
            }
        }
        [self awertl_updatePageSafeArea];
    }
}

- (void)awertl_setAdditionalSafeAreaInsets:(UIEdgeInsets)insets {
    CGFloat delta = [objc_getAssociatedObject(self, &AWERTLPageInsetDeltaKey) doubleValue];
    if (delta) {
        // 读取现值后只修改部分边距时，未变的边已包含补偿。
        UIEdgeInsets current = self.additionalSafeAreaInsets;
        if (insets.left != current.left) {
            insets.left += delta;
        }
        if (insets.right != current.right) {
            insets.right -= delta;
        }
    }
    [self awertl_setAdditionalSafeAreaInsets:insets];
}

@end

@interface UIView ()

@property (nonatomic, assign) AWERTLViewType awertl_lastType;
@property (nonatomic, assign) AWERTLViewType awertl_calculatedViewType;

@end

@implementation UIView (AWERTL)

#pragma mark - Swizzle

+ (void)awertl_load {
    ALPSwizzle(self, didMoveToSuperview, awertl_didMoveToSuperview);
    ALPSwizzle(self, didMoveToWindow, awertl_didMoveToWindow);
    ALPSwizzle(self, snapshotViewAfterScreenUpdates:, alp_snapshotViewAfterScreenUpdates:);
    ALPSwizzle(
        UIViewController.class, setAdditionalSafeAreaInsets:, awertl_setAdditionalSafeAreaInsets:);
    ALPSwizzle(UIViewController.class, viewWillLayoutSubviews, awertl_viewWillLayoutSubviews);
}

- (void)awertl_didMoveToSuperview {
    [self awertl_didMoveToSuperview];
    [self awertl_renewLayerTransformForceRecursively:NO];
}

- (void)awertl_didMoveToWindow {
    [self awertl_didMoveToWindow];
    if ([self.nextResponder isKindOfClass:UIViewController.class] &&
        (self.window.awertl_horizontalInsetDelta ||
            objc_getAssociatedObject(self.nextResponder, &AWERTLPageInsetDeltaKey))) {
        [self awertl_renewLayerTransformForceRecursively:NO];
    }
    /// 在窗口内由窗口统一刷新；脱离窗口的根视图仍需登记，以便关闭 RTL 时恢复。
    if (!self.window && !self.superview) {
        [[AWERTLManager sharedInstance] registerUIElement:self];
    }
}

- (UIView *)alp_snapshotViewAfterScreenUpdates:(BOOL)afterUpdates {
    UIView *res = [self alp_snapshotViewAfterScreenUpdates:afterUpdates];
    res.awertl_viewType = self.awertl_calculatedViewType;
    return res;
}

#pragma mark - Additional Properties

- (void)setAwertl_viewType:(AWERTLViewType)awertl_viewType {
    if ([objc_getAssociatedObject(self, @selector(awertl_viewType)) integerValue] ==
        awertl_viewType) {
        return;
    }
    objc_setAssociatedObject(
        self, @selector(awertl_viewType), @(awertl_viewType), OBJC_ASSOCIATION_RETAIN);
    if (!self.window) {
        [[AWERTLManager sharedInstance] registerUIElement:self];
    }
    [self awertl_renewLayerTransformForceRecursively:NO];
}

- (AWERTLViewType)awertl_viewType {
    AWERTLViewType type = [self awertl_configuredViewType];
    return type == AWERTLViewTypeAuto ? [self awertl_defaultViewType] : type;
}

- (AWERTLViewType)awertl_configuredViewType {
    AWERTLViewType type = [objc_getAssociatedObject(self, @selector(awertl_viewType)) integerValue];
    return type == AWERTLViewTypeAuto ? [AWERTLWhiteListManager awertl_ruleForClass:self.class]
                                      : type;
}

- (AWERTLViewType)awertl_defaultViewType {
    return AWERTLViewTypeAuto;
}

- (void)setAwertl_lastType:(AWERTLViewType)awertl_lastType {
    objc_setAssociatedObject(
        self, @selector(awertl_lastType), @(awertl_lastType), OBJC_ASSOCIATION_RETAIN);
}

- (AWERTLViewType)awertl_lastType {
    return [objc_getAssociatedObject(self, _cmd) integerValue];
}

- (void)setAwertl_calculatedViewType:(AWERTLViewType)awertl_calculatedViewType {
    objc_setAssociatedObject(self, @selector(awertl_calculatedViewType),
        @(awertl_calculatedViewType), OBJC_ASSOCIATION_RETAIN);
}

- (AWERTLViewType)awertl_calculatedViewType {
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

- (void)setLm_awt_forceFlip_no_calculate:(BOOL)lm_awt_forceFlip_no_calculate {
    objc_setAssociatedObject(self, @selector(lm_awt_forceFlip_no_calculate),
        @(lm_awt_forceFlip_no_calculate), OBJC_ASSOCIATION_RETAIN);
    if (!self.window) {
        [[AWERTLManager sharedInstance] registerUIElement:self];
    }
    [self awertl_renewLayerTransformForceRecursively:NO];
}

- (BOOL)lm_awt_forceFlip_no_calculate {
    return [objc_getAssociatedObject(self, _cmd) boolValue];
}

#pragma mark - RTL

- (void)awertl_manageNavigationSemantics {
    objc_setAssociatedObject(self, _cmd, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [[AWERTLManager sharedInstance] registerUIElement:self];
    [self awertl_updateSemantics:AWERTLShouldAdapt(self)];
}

- (BOOL)awertl_updateSemantics:(BOOL)rtl {
    /// 只接管 Unspecified，并记录框架写入值。业务改成不同值后让出所有权；同值写入无法区分。
    NSNumber *owned = objc_getAssociatedObject(self, _cmd);
    BOOL native = !rtl && AWERTLManager.sharedInstance.enableRTL &&
                  self.awertl_calculatedViewType == AWERTLViewTypeNormalWithAllDescendants;
    // iOS 15/16 无窗口 trait 覆盖；逐视图处理未指定的语义，保留接入方显式方向。
    BOOL legacyLTR = AWERTLManager.sharedInstance.targetLayoutDirection == AWERTLLayoutDirectionLeftToRight;
    if (@available(iOS 17.0, *)) {
        legacyLTR = NO;
    }
    if (!rtl && !native && !legacyLTR && !owned) {
        return NO;
    }
    UISemanticContentAttribute current = self.semanticContentAttribute;
    if (owned && current != owned.integerValue) {
        objc_setAssociatedObject(self, _cmd, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        owned = nil;
    }
    if (!owned && current != UISemanticContentAttributeUnspecified) {
        return NO;
    }
    UISemanticContentAttribute target = UISemanticContentAttributeUnspecified;
    /// 布局方向须逐视图管理，仅在 UIWindow 强制 LTR 不能保证所有后代的方向一致。
    /// 原生子树按 RTL 布局，内部显式 LTR 分支可继续向下传递；镜像容器则先按 LTR 排版。
    if (legacyLTR) {
        target = UISemanticContentAttributeForceLeftToRight;
    } else if (native) {
        BOOL insideNative =
            self.superview.awertl_calculatedViewType == AWERTLViewTypeNormalWithAllDescendants;
        target = insideNative && self.superview.effectiveUserInterfaceLayoutDirection ==
                                     UIUserInterfaceLayoutDirectionLeftToRight
                     ? UISemanticContentAttributeForceLeftToRight
                     : UISemanticContentAttributeForceRightToLeft;
    } else if (rtl) {
        if ([self isKindOfClass:UILabel.class] || [self isKindOfClass:UITextView.class] ||
            [self isKindOfClass:UITextField.class] || [self isKindOfClass:UIDatePicker.class]) {
            /// 文本的书写方向与外层布局的物理坐标分开管理。
            target = UISemanticContentAttributeForceRightToLeft;
        } else if (self.awertl_calculatedViewType == AWERTLViewTypeFlip ||
                   self.awertl_calculatedViewType == AWERTLViewTypeFlipWithAllDescendants ||
                   [self isKindOfClass:UIWindow.class] ||
                   [self isKindOfClass:UICollectionView.class] ||
                   [self isKindOfClass:UISearchBar.class] ||
                   objc_getAssociatedObject(self, @selector(awertl_manageNavigationSemantics))) {
            target = UISemanticContentAttributeForceLeftToRight;
        }
    }
    if (current == target) {
        return NO;
    }
    if (!self.window && !owned) {
        [AWERTLManager.sharedInstance registerUIElement:self];
    }
    objc_setAssociatedObject(self, _cmd,
        target == UISemanticContentAttributeUnspecified ? nil : @(target),
        OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    self.semanticContentAttribute = target;
    return YES;
}

- (void)awertl_applyTextDirection:(BOOL)rtl {
    void (^apply)(UIView *, BOOL) = objc_getAssociatedObject(self, _cmd);
    if (apply) {
        apply(self, rtl);
    }
}

- (void)awertl_renewLayerTransformForceRecursively:(BOOL)forceRecursively {
    [self awertl_updateCalculatedViewType];
    AWERTLViewType updatedViewType = [self awertl_calculatedViewType];
    AWERTLViewType superViewCalculatedViewType = [self.superview awertl_calculatedViewType];
    BOOL shouldFlipCurrentView = updatedViewType == AWERTLViewTypeFlip ||
                                 updatedViewType == AWERTLViewTypeFlipWithAllDescendants;
    BOOL shouldFlipSuperview = superViewCalculatedViewType == AWERTLViewTypeFlip ||
                               superViewCalculatedViewType == AWERTLViewTypeFlipWithAllDescendants;
    /// 类型表示相对屏幕的目标方向。父子目标不同时才额外反射；相同则继承祖先已有的反射。
    /// 因而文本/普通图片的位置随容器镜像，内容本身通过一次反射抵消保持正向。
    BOOL shouldSetFlipTransform = shouldFlipSuperview ^ shouldFlipCurrentView;
    if (self.lm_awt_forceFlip_no_calculate &&
        superViewCalculatedViewType != AWERTLViewTypeNormalWithAllDescendants &&
        superViewCalculatedViewType != AWERTLViewTypeFlipWithAllDescendants) {
        shouldSetFlipTransform = YES;
    }
    if (shouldSetFlipTransform && [AWERTLManager sharedInstance].enableRTL) {
        self.layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    } else {
        self.layer.awertl_basicTransform = CGAffineTransformIdentity;
    }

    UIViewController *controller = (id)self.nextResponder;
    if ([controller isKindOfClass:UIViewController.class] && controller.viewIfLoaded == self) {
        [controller awertl_updatePageSafeArea];
        // 栏容器自身仍为 Normal 时，内容方向也可能改变，不能在中间视图提前停止。
        if (!forceRecursively && AWERTLIsBarContainer(controller) &&
            self.window.awertl_horizontalInsetDelta) {
            forceRecursively = YES;
        }
    }
    BOOL adapt = AWERTLShouldAdapt(self);
    BOOL semanticsChanged = [self awertl_updateSemantics:adapt];
    [self awertl_applyTextDirection:adapt];
    /// 同类型的原生容器也可能有不同方向：移动子树时，语义变化必须继续传给后代。
    BOOL nativeDirectionChanged =
        semanticsChanged && updatedViewType == AWERTLViewTypeNormalWithAllDescendants;
    if (updatedViewType != self.awertl_lastType || nativeDirectionChanged || forceRecursively) {
        [self.subviews enumerateObjectsUsingBlock:^(
            __kindof UIView *_Nonnull obj, NSUInteger idx, BOOL *_Nonnull stop) {
            [obj awertl_renewLayerTransformForceRecursively:forceRecursively];
        }];
    }

    self.awertl_lastType = updatedViewType;
}

- (void)awertl_updateCalculatedViewType {
    AWERTLViewType inherited =
        self.superview ? self.superview.awertl_calculatedViewType : AWERTLViewTypeNormal;
    if (inherited == AWERTLViewTypeFlipWithAllDescendants ||
        inherited == AWERTLViewTypeNormalWithAllDescendants) {
        self.awertl_calculatedViewType = inherited;
        return;
    }

    AWERTLViewType rtlType = [self awertl_viewType];
    BOOL automatic = rtlType == AWERTLViewTypeAuto;
    if (automatic) {
        rtlType = [self awertl_automaticViewType];
    }
    UIWindow *window = self.window;
    if (rtlType == AWERTLViewTypeInherit && self != window && window.awertl_horizontalInsetDelta &&
        window.awertl_calculatedViewType == AWERTLViewTypeFlip) {
        UIViewController *vc = (id)self.nextResponder;
        if ([vc isKindOfClass:UIViewController.class] && vc.viewIfLoaded == self) {
            rtlType = AWERTLShowsSystemBar(vc) ? AWERTLViewTypeNormal
                                               : AWERTLBarContentType(vc.parentViewController);
        } else if (automatic && !self.hidden && AWERTLIsOwnedBar(self)) {
            // 容器保持物理方向后，栏按系统原生 RTL 布局，标题和按钮的顺序才与其他设备一致。
            rtlType = AWERTLViewTypeNormalWithAllDescendants;
        }
    }

    self.awertl_calculatedViewType = rtlType == AWERTLViewTypeInherit ? inherited : rtlType;
}

#pragma mark - For Inherit

- (AWERTLViewType)awertl_automaticViewType {
    return self.superview ? AWERTLViewTypeInherit : AWERTLViewTypeNormal;
}

@end
