//
//  NSObject+AWERTLReloadBlock.h
//  AWERTL
//
//  Created by Xiong Dian on 2018/12/6.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface NSObject (AWERTLReloadBlock)

/// 在调用线程执行当前注册的刷新回调。
///
/// 执行当前回调快照，顺序不保证；更新 UI 时须在主线程调用。
- (void)awertl_performReload;

/// 按指定键保存并立即执行刷新回调。
///
/// 同 key 替换旧回调。对象自动弱注册到管理器，方向切换时再次执行。
/// 对象强持有 block，请弱捕获自身。首次执行在调用线程，管理器触发的执行在主线程。
///
/// - Parameter key: 标识回调的键；用于替换或移除回调。
/// - Parameter reloadBlock: 更新内容的回调；更新 UI 时须在主线程注册。
- (void)awertl_addReloadBlockForKey:(NSString *)key andExecuteIt:(void (^)(void))reloadBlock;

/// 移除指定键对应的刷新回调。
///
/// 不会撤销已经执行的 UI 更新。
///
/// - Parameter key: 注册回调时使用的键。
- (void)awertl_removeReloadBlockForKey:(NSString *)key;

@end

NS_ASSUME_NONNULL_END
