///
///  NSObject+AWERTLReloadBlock.m
///  AWERTL
///
///  Created by Xiong Dian on 2018/12/6.
///

#import "NSObject+AWERTLReloadBlock.h"
#import <objc/runtime.h>
#import "AWERTLManager.h"

@interface NSObject ()

@property (nonatomic, strong) NSMutableDictionary<NSString *, void (^)(void)> *awertl_reloadBlocks;

@end

@implementation NSObject (AWERTLReloadBlock)

- (void)setAwertl_reloadBlocks:(NSMutableDictionary<NSString *,void (^)(void)> *)awertl_reloadBlocks
{
    objc_setAssociatedObject(self, @selector(awertl_reloadBlocks), awertl_reloadBlocks, OBJC_ASSOCIATION_RETAIN);
}

- (NSMutableDictionary<NSString *,void (^)(void)> *)awertl_reloadBlocks
{
    return objc_getAssociatedObject(self, _cmd);
}

- (void)awertl_addReloadBlockForKey:(NSString *)key andExecuteIt:(void (^)(void))reloadBlock
{
    if (!reloadBlock) return;
    @synchronized (self) {
        if (!self.awertl_reloadBlocks) {
            self.awertl_reloadBlocks = [NSMutableDictionary dictionary];
            [[AWERTLManager sharedInstance] registerUIElement:self];
        }
        self.awertl_reloadBlocks[key] = [reloadBlock copy];
    }
    reloadBlock();
}

- (void)awertl_removeReloadBlockForKey:(NSString *)key
{
    @synchronized (self) {
        [self.awertl_reloadBlocks removeObjectForKey:key];
    }
}

- (void)awertl_performReload
{
    /// 回调可增删其他 key，执行快照而非持锁遍历可变字典。
    NSArray *blocks;
    @synchronized (self) {
        blocks = self.awertl_reloadBlocks.allValues;
    }
    for (void (^block)(void) in blocks) {
        block();
    }
}

@end
