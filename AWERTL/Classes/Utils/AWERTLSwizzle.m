#import "AWERTLSwizzle.h"

static char AWERTLInstalledHooksKey;

BOOL AWERTLSwizzle(Class target, SEL selector, Method prototype, AWERTLHookFactory factory) {
    if (!target || !selector || !prototype || !factory) return NO;
    @synchronized (target) {
        Method method = class_getInstanceMethod(target, selector);
        if (!method || strcmp(method_getTypeEncoding(method), method_getTypeEncoding(prototype)) != 0) return NO;

        NSString *name = NSStringFromSelector(selector);
        NSMutableSet *installed = objc_getAssociatedObject(target, &AWERTLInstalledHooksKey);
        if ([installed containsObject:name]) return NO;

        // A caller can enter the replacement before class_replaceMethod returns its previous IMP.
        NSObject *publication = [NSObject new];
        __block IMP previous = NULL;
        Class parent = class_getSuperclass(target);
        AWERTLOriginalIMP original = ^IMP{
            @synchronized (publication) {
                if (previous) return previous;
            }
            // An inherited implementation may itself be replaced later. Resolve it at call time.
            return class_getMethodImplementation(parent, selector);
        };
        id block = factory(original);
        if (!block) return NO;
        IMP replacement = imp_implementationWithBlock(block);
        @synchronized (publication) {
            previous = class_replaceMethod(target, selector, replacement, method_getTypeEncoding(method));
        }
        if (!installed) {
            installed = [NSMutableSet set];
            objc_setAssociatedObject(target, &AWERTLInstalledHooksKey, installed, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [installed addObject:name];
        return YES;
    }
}
