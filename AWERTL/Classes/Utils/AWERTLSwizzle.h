#import <Foundation/Foundation.h>
#import <objc/runtime.h>

typedef IMP (^AWERTLOriginalIMP)(void);
typedef id (^AWERTLHookFactory)(AWERTLOriginalIMP original);

/// Install once per class and selector. The factory returns a block matching the prototype,
/// with receiver as its first argument and no _cmd. Pass a metaclass for a class method.
FOUNDATION_EXPORT BOOL AWERTLSwizzle(Class target, SEL selector, Method prototype, AWERTLHookFactory factory);
