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

@interface UIView ()

@property (nonatomic, assign) AWERTLViewType awertl_lastType;
@property (nonatomic, assign) AWERTLViewType awertl_calculatedViewType;

@end

@implementation UIView (AWERTL)

#pragma mark - Swizzle
/// 读取未经镜像改写的安全区。计算期间关闭改写，避免子视图继承到已对调的父级数值。
static BOOL AWERTLReadingOriginalSafeArea = NO;

static BOOL AWERTLViewIsFlippedRelativeToScreen(UIView *view)
{
    CGFloat scale = 1;
    CALayer *layer = view.layer;
    while (layer) {
        // transform getter 会还原业务矩阵，屏幕方向只看 AWERTL 写入的基础反射。
        scale *= layer.awertl_basicTransform.a < 0 ? -1.0 : 1.0;
        layer = layer.superlayer;
    }
    return scale < 0;
}

static UIEdgeInsets AWERTLOriginalSafeAreaInsets(UIView *view)
{
    BOOL previous = AWERTLReadingOriginalSafeArea;
    AWERTLReadingOriginalSafeArea = YES;
    UIEdgeInsets insets = view.safeAreaInsets;
    AWERTLReadingOriginalSafeArea = previous;
    return insets;
}

/// 窗口安全区按物理左右计算，图层翻转不会改写它。翻转后的本地左侧对应屏幕右侧，要把左右对调后再交给布局。
static UIEdgeInsets AWERTLMirroredSafeAreaInsets(UIView *view, UIEdgeInsets original)
{
    UIWindow *window = view.window;
    if (!window || CGRectIsEmpty(view.bounds) || CGRectIsEmpty(window.bounds)) {
        return original;
    }
    UIEdgeInsets windowInsets = AWERTLOriginalSafeAreaInsets(window);
    CGRect safeRect = UIEdgeInsetsInsetRect(window.bounds, windowInsets);
    // convertRect 不计入 AWERTL 的图层反射，得到的是未翻转的 bounds 几何。
    CGRect viewInWindow = [view convertRect:view.bounds toView:window];
    CGRect visible = CGRectIntersection(viewInWindow, safeRect);
    UIEdgeInsets mapped = original;
    if (CGRectIsNull(visible) || CGRectIsEmpty(visible)) {
        mapped.left = CGRectGetWidth(view.bounds);
        mapped.right = 0;
    } else {
        mapped.left = MAX(0, CGRectGetMinX(visible) - CGRectGetMinX(viewInWindow));
        mapped.right = MAX(0, CGRectGetMaxX(viewInWindow) - CGRectGetMaxX(visible));
    }
    CGFloat physicalLeft = mapped.left;
    mapped.left = mapped.right;
    mapped.right = physicalLeft;
    // 上下没有随水平镜像改变，继续使用视图自己的原始值，保留导航栏和底栏补偿。
    mapped.top = original.top;
    mapped.bottom = original.bottom;
    return mapped;
}

+ (void)awertl_load
{
    ALPSwizzle(self, didMoveToSuperview, awertl_didMoveToSuperview);
    ALPSwizzle(self, didMoveToWindow, awertl_didMoveToWindow);
    ALPSwizzle(self, snapshotViewAfterScreenUpdates:, alp_snapshotViewAfterScreenUpdates:);
    ALPSwizzle(self, safeAreaInsets, awertl_safeAreaInsets);
}

- (UIEdgeInsets)awertl_safeAreaInsets
{
    UIEdgeInsets insets = [self awertl_safeAreaInsets];
    if (AWERTLReadingOriginalSafeArea || !AWERTLManager.sharedInstance.enableRTL) {
        return insets;
    }
    if (!self.window || !AWERTLViewIsFlippedRelativeToScreen(self)) {
        return insets;
    }
    return AWERTLMirroredSafeAreaInsets(self, insets);
}

- (void)awertl_didMoveToSuperview
{
    [self awertl_didMoveToSuperview];
    [self awertl_renewLayerTransformForceRecursively:NO];
}

- (void)awertl_didMoveToWindow
{
    [self awertl_didMoveToWindow];
    /// 在窗口内由窗口统一刷新；脱离窗口的根视图仍需登记，以便关闭 RTL 时恢复。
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

- (BOOL)awertl_updateSemantics:(BOOL)rtl
{
    /// 只接管 Unspecified，并记录框架写入值。业务改成不同值后让出所有权；同值写入无法区分。
    NSNumber *owned = objc_getAssociatedObject(self, _cmd);
    BOOL native = !rtl && AWERTLManager.sharedInstance.enableRTL &&
        self.awertl_calculatedViewType == AWERTLViewTypeNormalWithAllDescendants;
    if (!rtl && !native && !owned) return NO;
    UISemanticContentAttribute current = self.semanticContentAttribute;
    if (owned && current != owned.integerValue) {
        objc_setAssociatedObject(self, _cmd, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        owned = nil;
    }
    if (!owned && current != UISemanticContentAttributeUnspecified) return NO;
    UISemanticContentAttribute target = UISemanticContentAttributeUnspecified;
    /// 布局方向须逐视图管理，仅在 UIWindow 强制 LTR 不能保证所有后代的方向一致。
    /// 原生子树按 RTL 布局，内部显式 LTR 分支可继续向下传递；镜像容器则先按 LTR 排版。
    if (native) {
        BOOL insideNative = self.superview.awertl_calculatedViewType == AWERTLViewTypeNormalWithAllDescendants;
        target = insideNative && self.superview.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionLeftToRight
            ? UISemanticContentAttributeForceLeftToRight : UISemanticContentAttributeForceRightToLeft;
    } else if (rtl) {
        if ([self isKindOfClass:UILabel.class] || [self isKindOfClass:UITextView.class] ||
            [self isKindOfClass:UITextField.class] || [self isKindOfClass:UIDatePicker.class]) {
            /// 文本的书写方向与外层布局的物理坐标分开管理。
            target = UISemanticContentAttributeForceRightToLeft;
        } else if (self.awertl_calculatedViewType == AWERTLViewTypeFlip ||
                   self.awertl_calculatedViewType == AWERTLViewTypeFlipWithAllDescendants ||
                   [self isKindOfClass:UIWindow.class] || [self isKindOfClass:UICollectionView.class] ||
                   [self isKindOfClass:UISearchBar.class] || objc_getAssociatedObject(self, @selector(awertl_manageNavigationSemantics))) {
            target = UISemanticContentAttributeForceLeftToRight;
        }
    }
    if (current == target) return NO;
    if (!self.window && !owned) [AWERTLManager.sharedInstance registerUIElement:self];
    objc_setAssociatedObject(self, _cmd, target == UISemanticContentAttributeUnspecified ? nil : @(target), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    self.semanticContentAttribute = target;
    return YES;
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
    /// 类型表示相对屏幕的目标方向。父子目标不同时才额外反射；相同则继承祖先已有的反射。
    /// 因而文本/普通图片的位置随容器镜像，内容本身通过一次反射抵消保持正向。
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
    BOOL semanticsChanged = [self awertl_updateSemantics:adapt];
    [self awertl_applyTextDirection:adapt];
    /// 同类型的原生容器也可能有不同方向：移动子树时，语义变化必须继续传给后代。
    BOOL nativeDirectionChanged = semanticsChanged && updatedViewType == AWERTLViewTypeNormalWithAllDescendants;
    if (updatedViewType != self.awertl_lastType || nativeDirectionChanged || forceRecursively) {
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
    /// WithAllDescendants 是整棵子树的边界，覆盖后代实例/类规则；其余情况才单独决定方向。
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
