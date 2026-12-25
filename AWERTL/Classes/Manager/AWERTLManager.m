///
///  AWERTLManager.m
///  AWERTL
///
///  Created by ByteDance on 2018/9/10.
///

#import "AWERTLManager.h"
#import "AWERTLInternal.h"
#import "NSObject+AWERTLReloadBlock.h"
#import "AWERTLDefinitions.h"

@interface AWERTLManager ()

@property (nonatomic, strong) NSHashTable<id> *registeredUIElements;
@property (nonatomic) NSUInteger directionRequest;

@end

@implementation AWERTLManager

+ (instancetype)sharedInstance
{
    static AWERTLManager *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [[AWERTLManager alloc] init];
        /// 不延长 UI/业务对象的生命周期；同一对象多次注册仍只执行一次 reload。
        manager.registeredUIElements = [NSHashTable hashTableWithOptions:NSPointerFunctionsWeakMemory | NSPointerFunctionsObjectPointerPersonality];
    });
    return manager;
}

- (void)registerUIElement:(id)element
{
    if (element) {
        @synchronized (self.registeredUIElements) {
            [self.registeredUIElements addObject:element];
        }
    }
}

- (NSArray *)registeredElementsSnapshot
{
    @synchronized (self.registeredUIElements) {
        return self.registeredUIElements.allObjects;
    }
}

- (void)setFlipImageNames:(NSArray<NSString *> *)flipImageNames
{
    if ([_flipImageNames isEqualToArray:flipImageNames]) return;
    _flipImageNames = [flipImageNames copy];
    [self refreshImagePolicy];
}

- (void)setDelegate:(id<AWERTLManagerDelegate>)delegate
{
    if (_delegate == delegate) return;
    _delegate = delegate;
    [self refreshImagePolicy];
}

- (void)refreshImagePolicy
{
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self refreshImagePolicy]; });
        return;
    }
    /// 图片策略变化仅刷新图片，不执行无关业务回调；切换总开关会统一刷新整个树。
    if (!self.enableRTL) return;
    for (id element in [self registeredElementsSnapshot]) {
        if ([element isKindOfClass:UIImageView.class]) {
            [element awertl_renewLayerTransformForceRecursively:NO];
        }
    }
}

- (BOOL)shouldFlipImageWithName:(NSString *)name
{
    /// 弱代理可能替换或释放，不缓存其能力，也不缓存查询结果。
    id<AWERTLManagerDelegate> delegate = self.delegate;
    if ([delegate respondsToSelector:@selector(AWERTLManager:shouldFlipImageWithName:)]) {
        return [delegate AWERTLManager:self shouldFlipImageWithName:name];
    }
    return [self.flipImageNames containsObject:name];
}

- (void)setEnableRTL:(BOOL)enableRTL
{
    // 旧入口只控制镜像，显式方向由新入口单独接管。
    [self awertl_requestDirection:AWERTLLayoutDirectionSystem mirror:enableRTL];
}

- (void)setTargetLayoutDirection:(AWERTLLayoutDirection)direction
{
    [self awertl_requestDirection:direction mirror:direction == AWERTLLayoutDirectionRightToLeft];
}

- (void)awertl_requestDirection:(AWERTLLayoutDirection)direction mirror:(BOOL)enableRTL
{
    /// 序号先于同值判断递增：主线程重复写入也能取消更早排队的后台请求。
    NSUInteger request;
    @synchronized (self) {
        request = ++_directionRequest;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            @synchronized (self) {
                if (request != self->_directionRequest) {
                    return;
                }
            }
            [self awertl_applyDirection:direction mirror:enableRTL];
        });
        return;
    }
    [self awertl_applyDirection:direction mirror:enableRTL];
}

- (void)awertl_applyDirection:(AWERTLLayoutDirection)direction mirror:(BOOL)enableRTL
{
    BOOL updatesLayout = direction != _targetLayoutDirection;
    if (enableRTL == _enableRTL && !updatesLayout) {
        return;
    }
    _enableRTL = enableRTL;
    _targetLayoutDirection = direction;
    /// 回调可能注册新对象，先取快照；先 reload，再按根去重递归刷新，使用回调更新后的视图树。
    NSArray *elements = [self registeredElementsSnapshot];
    NSHashTable<UIView *> *rootViews = [NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];
    for (id object in elements) {
        // 先提交现有窗口的目标 trait，reload 中新建的窗口也会读取同一个目标方向。
        if (updatesLayout && [object isKindOfClass:UIWindow.class]) {
            [object awertl_updateWindowLayoutDirection];
        }
    }
    for (id object in elements) {
        [object awertl_performReload];
        if (![object isKindOfClass:[UIView class]]) {
            continue;
        }
        [rootViews addObject:[self rootViewForView:object]];
    }
    
    for (UIView *obj in rootViews) {
        [obj awertl_renewLayerTransformForceRecursively:YES];
        if (updatesLayout && [obj isKindOfClass:UIWindow.class]) {
            // 镜像和语义就绪后更新约束，避免布局过程先用旧方向排版。
            if (@available(iOS 17.0, *)) {
                [obj updateTraitsIfNeeded];
            }
            [obj setNeedsLayout];
            [obj layoutIfNeeded];
        }
    }
}

- (UIView *)rootViewForView:(UIView *)view
{
    if (view.window) {
        return view.window;
    }
    UIView *rootView = view;
    while (rootView.superview) {
        rootView = rootView.superview;
    }
    return rootView;
}

@end
