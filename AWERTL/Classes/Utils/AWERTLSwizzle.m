#import "AWERTLSwizzle.h"
#import "AWERTLDefinitions.h"

static char AWERTLInstalledHooksKey;

static BOOL AWERTLInstallHook(Class target, SEL selector, SEL alias, Method prototype,
                              BOOL (^install)(Method original, Method replacement)) {
    if (!target || !selector || selector == alias) return NO;
    @synchronized (target) {
        Method method = class_getInstanceMethod(target, selector);
        Method replacement = alias ? class_getInstanceMethod(target, alias) : prototype;
        if (!method || !replacement ||
            strcmp(method_getTypeEncoding(method), method_getTypeEncoding(replacement)) != 0) return NO;

        NSString *name = NSStringFromSelector(selector);
        NSString *aliasName = alias ? NSStringFromSelector(alias) : nil;
        NSMutableSet *installed = objc_getAssociatedObject(target, &AWERTLInstalledHooksKey);
        if ([installed containsObject:name] || (aliasName && [installed containsObject:aliasName])) return NO;

        /// 锁允许重入，调用安装器前先占用 selector；失败或抛异常时撤销占用。
        if (!installed) {
            installed = [NSMutableSet set];
            objc_setAssociatedObject(target, &AWERTLInstalledHooksKey, installed, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [installed addObject:name];
        if (aliasName) [installed addObject:aliasName];
        BOOL success = NO;
        @try {
            success = install(method, replacement);
            return success;
        } @finally {
            if (!success) {
                [installed removeObject:name];
                if (aliasName) [installed removeObject:aliasName];
            }
        }
    }
}

BOOL AWERTLSwizzle(Class target, SEL selector, Method prototype, AWERTLHookFactory factory) {
    if (!factory) return NO;
    return AWERTLInstallHook(target, selector, NULL, prototype, ^BOOL(Method method, Method replacementMethod) {
        /// 替换发布后可能立即被其他线程调用；用独立锁发布旧 IMP，避免读到半初始化状态。
        NSObject *publication = [NSObject new];
        __block IMP previous = NULL;
        Class parent = class_getSuperclass(target);
        AWERTLOriginalIMP original = ^IMP{
            @synchronized (publication) {
                if (previous) return previous;
            }
            /// 没有本类旧实现时，动态查询父类，以兼容稍后安装的父类 Hook。
            return class_getMethodImplementation(parent, selector);
        };
        id block = factory(original);
        if (!block) return NO;
        IMP replacement = imp_implementationWithBlock(block);
        if (!replacement) return NO;
        @synchronized (publication) {
            previous = class_replaceMethod(target, selector, replacement, method_getTypeEncoding(method));
        }
        return YES;
    });
}

void AWERTLSwizzleSelectors(Class target, SEL original, SEL replacement) {
    if (!replacement) return;
    AWERTLInstallHook(target, original, replacement, NULL, ^BOOL(Method originalMethod, Method replacementMethod) {
        /// 先把继承方法实体化到目标类，避免交换 IMP 时误改父类行为。
        class_addMethod(target, original, method_getImplementation(originalMethod), method_getTypeEncoding(originalMethod));
        class_addMethod(target, replacement, method_getImplementation(replacementMethod), method_getTypeEncoding(replacementMethod));
        method_exchangeImplementations(class_getInstanceMethod(target, original), class_getInstanceMethod(target, replacement));
        return YES;
    });
}
