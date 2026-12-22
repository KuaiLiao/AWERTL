//
//  CALayer+AWERTL.h
//  AWERTL
//
//  Created by ByteDance on 2018/9/10.
//

#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

@interface CALayer (AWERTL)

/// 框架维护的基础变换，默认 Identity。
///
/// 普通业务请通过 UIView.awertl_viewType 配置镜像。
/// 实际 transform = 基础变换与业务变换的组合，切换基础变换不会累计反射。
/// affineTransform getter 返回业务值，transform getter 返回含反射的实际矩阵。
/// 业务应保存原始 3D 矩阵再增量修改，避免对实际矩阵再次叠加镜像。
@property (nonatomic, assign) CGAffineTransform awertl_basicTransform;

/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;

@end

NS_ASSUME_NONNULL_END
