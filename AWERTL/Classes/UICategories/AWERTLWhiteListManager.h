//
//  AWERTLWhiteListManager.h
//  AWERTL
//
//  Created by ByteDance on 2018/12/6.
//

#import "UIView+AWERTL.h"

NS_ASSUME_NONNULL_BEGIN

@interface AWERTLWhiteListManager : NSObject

/// 设置 UIView 子类及其后代的默认策略。
///
/// 在主线程调用；更具体的子类规则优先，Auto 移除此类规则。
/// 建议在创建页面前注册；运行时修改后，在现有根视图调用 awertl_renewLayerTransformForceRecursively:YES。
/// 显式实例设置优先于类规则，但祖先的 WithAllDescendants 策略优先于两者。
///
/// - Parameter type: 默认镜像策略；传入 Auto 移除此类的规则。
/// - Parameter viewClass: 要配置的 UIView 子类。
+ (void)setAutomaticViewType:(AWERTLViewType)type forViewClass:(Class)viewClass;

/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;

@end

NS_ASSUME_NONNULL_END
