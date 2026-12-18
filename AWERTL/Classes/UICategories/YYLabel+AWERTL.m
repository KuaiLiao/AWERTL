//
//  AWERTLYYTextAdaption.m
//  Pods
//
//  Created by ByteDance on 2018/12/9.
//

#import "YYLabel+AWERTL.h"
#import "RSSwizzle.h"
#import "AWERTLDefinitions.h"
#import "AWERTLManager.h"
#import "NSObject+AWERTLReloadBlock.h"
#import "AWERTLInternal.h"

@implementation AWERTLYYTextAdaption

// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load
{
    Class class = NSClassFromString(@"YYLabel");
    if (!class) {
        return;
    }
    RSSwizzleInstanceMethod(class, NSSelectorFromString(@"setTextAlignment:"), RSSWReturnType(void), RSSWArguments(NSTextAlignment textAlignment), RSSWReplacement({
        @weakify(self);
        [self awertl_addReloadBlockForKey:@"awertl.yyAlignment" andExecuteIt:^{
            @strongify(self);
            if (!self) return;
            RSSWCallOriginal(AWERTLTextAlignment(textAlignment, AWERTLShouldAdapt(self)));
        }];
    }), 0, NULL);
}

@end
