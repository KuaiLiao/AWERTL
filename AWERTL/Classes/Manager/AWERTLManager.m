///
///  AWERTLManager.m
///  AWERTL
///
///  Created by ByteDance on 2018/9/10.
///

#import "AWERTLManager.h"
#import "UIView+AWERTL.h"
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
    /// 序号先于同值判断递增：主线程重复写入也能取消更早排队的后台请求。
    NSUInteger request;
    @synchronized (self) {
        request = ++_directionRequest;
    }
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            @synchronized (self) {
                if (request != self->_directionRequest) return;
            }
            [self awertl_applyDirection:enableRTL];
        });
        return;
    }
    [self awertl_applyDirection:enableRTL];
}

- (void)awertl_applyDirection:(BOOL)enableRTL
{
    if (enableRTL == _enableRTL) {
        return;
    }
    _enableRTL = enableRTL;
    /// 回调可能注册新对象，先取快照；先 reload，再按根去重递归刷新，使用回调更新后的视图树。
    NSArray *elements = [self registeredElementsSnapshot];
    NSHashTable<UIView *> *rootViews = [NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];
    for (id object in elements) {
        [object awertl_performReload];
        if (![object isKindOfClass:[UIView class]]) {
            continue;
        }
        [rootViews addObject:[self rootViewForView:object]];
    }
    
    for (UIView *obj in rootViews) {
        [obj awertl_renewLayerTransformForceRecursively:YES];
        // 安全区左右会随镜像改写，方向切换后必须让窗口重新布局，否则仍沿用旧的 safeAreaLayoutGuide。
        UIWindow *window = obj.window ?: ([obj isKindOfClass:UIWindow.class] ? (UIWindow *)obj : nil);
        [window setNeedsLayout];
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
