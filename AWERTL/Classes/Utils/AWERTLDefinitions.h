//
//  AWERTLDefinitions.h
//  Pods
//
//  Created by Xiong Dian on 2018/10/9.
//

#ifndef AWERTLDefinitions_h
#define AWERTLDefinitions_h

#import <Foundation/Foundation.h>
#import <objc/runtime.h>

#ifndef btd_keywordify
#if DEBUG
#define btd_keywordify autoreleasepool {}
#else
#define btd_keywordify try {} @catch (...) {}
#endif
#endif

#ifndef weakify
#if __has_feature(objc_arc)
#define weakify(object) btd_keywordify __weak __typeof__(object) weak##_##object = object;
#else
#define weakify(object) btd_keywordify __block __typeof__(object) block##_##object = object;
#endif
#endif

#ifndef strongify
#if __has_feature(objc_arc)
#define strongify(object) btd_keywordify __typeof__(object) object = weak##_##object;
#else
#define strongify(object) btd_keywordify __typeof__(object) object = block##_##object;
#endif
#endif

// Implementation entry point for the legacy macros. Class methods use the metaclass.
FOUNDATION_EXPORT void AWERTLSwizzleSelectors(Class target, SEL original, SEL replacement);

// The replacement selector calls the original implementation after installation.
#define ALPSwizzle(class, oriMethod, newMethod) { \
    AWERTLSwizzleSelectors((class), @selector(oriMethod), @selector(newMethod)); \
}

#define ALPSwizzleClass(class, oriMethod, newMethod) { \
    AWERTLSwizzleSelectors(object_getClass(class), @selector(oriMethod), @selector(newMethod)); \
}

#define ALPBase64Decode(str) [[NSString alloc] initWithData:[[NSData alloc] initWithBase64EncodedString:str options:0] encoding:NSUTF8StringEncoding]

#endif /* AWERTLDefinitions_h */
