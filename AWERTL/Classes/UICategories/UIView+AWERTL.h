//
//  UIView+AWERTL.h
//  AWERTL
//
//  Created by ByteDance on 2018/9/10.
//

#import <UIKit/UIKit.h>

/// enableRTL 开启时相对于屏幕的最终内容方向，不是当前 layer 上是否存在反射矩阵。
///
/// 父级 WithAllDescendants 策略优先于后代的实例设置；关闭 RTL 时不应用镜像。
typedef enum : NSUInteger {
    /// 使用类规则、图片策略或内置默认行为。
    AWERTLViewTypeAuto,

    /// 继承父视图方向；没有父视图时按 Normal 处理。
    AWERTLViewTypeInherit,

    /// 内容保持正向；不禁止后代自行镜像。
    AWERTLViewTypeNormal,

    /// 内容镜像；普通容器以 LTR 布局避免二次翻转。
    AWERTLViewTypeFlip,

    /// 整棵子树保持正向，停止文本适配，按原生方向布局。
    AWERTLViewTypeNormalWithAllDescendants,

    /// 整棵子树镜像，包括文本和图片；谨慎使用。
    AWERTLViewTypeFlipWithAllDescendants,
} AWERTLViewType;

NS_ASSUME_NONNULL_BEGIN

@interface UIView (AWERTL)

/// 当前视图的镜像策略，默认 Auto。
///
/// 在主线程设置，会立即更新自身及受影响的后代。设置 Auto 可清除实例覆盖，恢复类规则和自动策略。
/// getter 返回配置/自动图片策略，不代表最终方向；最终方向请读 awertl_calculatedViewType。
/// Normal 保持内容正向，但布局位置仍可能随祖先镜像；原生 RTL 区域用 NormalWithAllDescendants。
/// 显式 semanticContentAttribute 建议在开启 RTL 前配置；接管后的同值写入无法识别为业务覆盖。
@property (nonatomic, assign) AWERTLViewType awertl_viewType;

/// 综合父级 WithAllDescendants、实例/类规则和内置策略得到的方向。
///
/// 该值描述策略，实际镜像是否启用还取决于 enableRTL；未解析的离屏视图回退为 Normal。
@property (nonatomic, assign, readonly) AWERTLViewType awertl_calculatedViewType;

/// 是否在 RTL 下强制当前层使用反射矩阵，默认 NO。
///
/// 在主线程设置，跳过父子抵消计算。
/// 父级 WithAllDescendants 仍优先。此值可能与祖先反射抵消，不等于保证屏幕上的内容反向。
/// 普通业务应优先设置 awertl_viewType；保留此属性供旧扩展兼容。
@property (nonatomic, assign) BOOL lm_awt_forceFlip_no_calculate;

/// 重新计算当前视图及受影响后代的策略、变换和文本方向。
///
/// 在主线程调用；不会执行 reload block，也不会重建约束。
/// 类规则或图片代理内部状态变化后，可在根视图调用本方法。
///
/// - Parameter forceRecursively: YES 无条件遍历全部后代；NO 仅在类型或相关原生语义变化时继续遍历。
- (void)awertl_renewLayerTransformForceRecursively:(BOOL)forceRecursively;

/// 返回 Auto 策略下的默认行为，供子类覆盖。
///
/// 普通 UIView 继承父视图，根视图为 Normal；窗口默认 Flip。
/// 显式实例设置、类规则及父级 WithAllDescendants 优先于此默认值。
///
/// - Returns: 当前视图的默认镜像策略。
- (AWERTLViewType)awertl_automaticViewType;

/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;

@end

NS_ASSUME_NONNULL_END
