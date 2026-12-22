//
//  AWERTLManager.h
//  AWERTL
//
//  Created by ByteDance on 2018/9/10.
//

#import <Foundation/Foundation.h>

@class AWERTLManager;

NS_ASSUME_NONNULL_BEGIN

@protocol AWERTLManagerDelegate <NSObject>

@required

/// 询问代理指定名称的图片是否应随界面镜像。
///
/// 此方法优先于 flipImageNames，在 UI 刷新期间同步调用，应避免耗时工作。
///
/// - Parameter manager: 发起查询的 RTL 管理器。
/// - Parameter name: 图片策略使用的资源名。
/// - Returns: 需要镜像时返回 YES，否则返回 NO。
- (BOOL)AWERTLManager:(AWERTLManager *)manager shouldFlipImageWithName:(NSString *)name;

@end

@interface AWERTLManager : NSObject

/// 业务需自行持有代理；主线程赋值会在 RTL 下刷新已注册图片视图。
///
/// 代理内部规则变化或释放后，请在根视图调用 awertl_renewLayerTransformForceRecursively:YES 刷新。
@property (nonatomic, weak, nullable) id<AWERTLManagerDelegate> delegate;

/// 全局镜像开关，默认 NO；不切换应用语言，也不重新生成布局约束。
///
/// 主线程写入同步执行 reload 和视图树更新；后台写入排到主线程，尚未执行的旧请求可被新请求取代。
/// 关闭时撤销框架接管的变换和语义。业务显式语义建议在开启前设置；
/// 接管后仅能识别与框架记录值不同的覆盖，同值写入仍视作框架拥有的值。
@property (nonatomic, assign) BOOL enableRTL;

/// 没有可用代理时使用的图片名称名单。
///
/// 在主线程赋值，内容按 copy 保存；RTL 下刷新现有图片视图。
@property (nonatomic, copy) NSArray<NSString *> *flipImageNames;

/// 返回进程级 RTL 管理器。
///
/// - Returns: 共享的管理器实例。
+ (instancetype)sharedInstance;

/// 注册参与方向切换的对象。
///
/// 弱引用并按对象身份去重，不立即刷新。通常由窗口和 reload block 注册路径自动调用。
/// 自行管理的离屏对象可注册，以参与下次方向切换；非 UIView 只执行其 reload block。
///
/// - Parameter element: 需要参与刷新、由业务或视图树持有的对象。
- (void)registerUIElement:(id)element;

/// 查询当前图片策略是否要求指定名称的图片镜像。
///
/// 使用当前代理或名称名单；不检查 UIImage 自身的 RTL 标记，也不修改任何视图。
///
/// - Parameter name: 图片策略使用的资源名。
/// - Returns: 当前策略要求镜像时返回 YES，否则返回 NO。
- (BOOL)shouldFlipImageWithName:(NSString *)name;

@end

NS_ASSUME_NONNULL_END
