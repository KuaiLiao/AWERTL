#import "UIView+AWERTL.h"
#import "AWERTLManager.h"
#import "AWERTLWhiteListManager.h"

@interface UIWindow (AWERTLInternal)
/// 物理右侧与左侧安全区之差，不包括业务额外边距。
@property (nonatomic, readonly) CGFloat awertl_horizontalInsetDelta;
/// 将应用目标方向应用到窗口；恢复系统模式时归还原有覆盖。
- (void)awertl_updateWindowLayoutDirection;
@end

@interface UILabel (AWERTLInternal)
/// 返回第三方显示适配器处理前的文本对齐方式。
///
/// 绕过适配器对 Natural 的物理对齐映射。
///
/// - Returns: 尚未适配的文本对齐方式。
- (NSTextAlignment)awertl_unadaptedTextAlignment;
@end

@interface AWERTLWhiteListManager (Internal)
/// 从具体类向父类查询最近的类规则。
///
/// - Parameter viewClass: 开始查询的视图类。
/// - Returns: 最近的类规则；无规则时返回 Auto。
+ (AWERTLViewType)awertl_ruleForClass:(Class)viewClass;
@end

@interface UIView (AWERTLInternal)
/// 返回实例或类配置的镜像策略。
///
/// 不执行图片代理等自动判断。
///
/// - Returns: 实例策略、最近的类规则或 Auto。
- (AWERTLViewType)awertl_configuredViewType;

/// 更新缓存方向；供 UIImageView 在父类解析前计算图片策略。
- (void)awertl_updateCalculatedViewType;

/// 返回配置仍为 Auto 时的默认策略。
///
/// - Returns: 默认镜像策略；UIImageView 可返回自动图片策略。
- (AWERTLViewType)awertl_defaultViewType;

/// 从文本控件保存的业务输入刷新显示值。
///
/// - Parameter rtl: 是否应用 RTL 文本适配；原生子树传入 NO。
- (void)awertl_applyTextDirection:(BOOL)rtl;

/// 标记导航容器以管理手势方向，并登记到全局刷新路径。
- (void)awertl_manageNavigationSemantics;
@end

/// 返回视图是否需要应用 RTL 文本适配。
///
/// Normal 只取消内容反射，仍需文本适配；只有原生整棵子树退出适配。
///
/// - Parameter view: 要查询的视图。
/// - Returns: 已开启 RTL 且视图不处于原生子树时返回 YES，否则返回 NO。
static inline BOOL AWERTLShouldAdapt(UIView *view) {
    return AWERTLManager.sharedInstance.enableRTL &&
           view.awertl_calculatedViewType != AWERTLViewTypeNormalWithAllDescendants;
}

/// 返回当前方向下的文本对齐方式。
///
/// - Parameter alignment: 业务设置的原始对齐方式。
/// - Parameter rtl: 是否交换 Left 与 Right；其他对齐方式保持原值。
/// - Returns: 适配后的文本对齐方式。
static inline NSTextAlignment AWERTLTextAlignment(NSTextAlignment alignment, BOOL rtl) {
    if (!rtl) return alignment;
    switch (alignment) {
        case NSTextAlignmentLeft: return NSTextAlignmentRight;
        case NSTextAlignmentRight: return NSTextAlignmentLeft;
        default: return alignment;
    }
}

/// 阿语启动后，部分 UIKit 文本控件的 Natural 仍使用进程方向；只在显式 LTR 时补偿。
static inline BOOL AWERTLNeedsNaturalLTR(UIView *view) {
    UISemanticContentAttribute semantic = view.semanticContentAttribute;
    return AWERTLManager.sharedInstance.targetLayoutDirection == AWERTLLayoutDirectionLeftToRight &&
           (semantic == UISemanticContentAttributeUnspecified || semantic == UISemanticContentAttributeForceLeftToRight) &&
           UIApplication.sharedApplication.userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
}

/// 仅更改显示值，保留业务传入的 Natural，以便下次切换时恢复。
static inline NSTextAlignment AWERTLTextAlignmentForView(UIView *view, NSTextAlignment alignment, BOOL rtl) {
    if (alignment == NSTextAlignmentNatural && AWERTLNeedsNaturalLTR(view)) {
        return NSTextAlignmentLeft;
    }
    return AWERTLTextAlignment(alignment, rtl);
}
