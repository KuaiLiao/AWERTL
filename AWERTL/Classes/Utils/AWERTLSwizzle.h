#import <Foundation/Foundation.h>
#import <objc/runtime.h>

/// 返回被替换的方法实现，在 Hook 调用时获取。
typedef IMP (^AWERTLOriginalIMP)(void);

/// 使用原实现访问器创建替换方法的 block。
///
/// - Parameter original: 获取原实现的访问器。
/// - Returns: 与目标方法签名匹配的 block；首个参数为接收者，不包含 _cmd。
typedef id (^AWERTLHookFactory)(AWERTLOriginalIMP original);

/// 为指定类的方法安装一次替换实现。
///
/// 同一类的同一 selector 不重复安装。
///
/// - Parameter target: 目标类；替换类方法时传入元类。
/// - Parameter selector: 要替换的方法。
/// - Parameter prototype: 用于校验替换实现签名的方法，须与目标方法的类型编码相同。
/// - Parameter factory: 创建替换 block 的工厂；block 首个参数为接收者，不包含 _cmd。
/// - Returns: 安装成功时返回 YES；参数无效、签名不匹配或已安装时返回 NO。
FOUNDATION_EXPORT BOOL AWERTLSwizzle(Class target, SEL selector, Method prototype, AWERTLHookFactory factory);
