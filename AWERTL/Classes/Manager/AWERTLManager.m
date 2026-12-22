//
//  AWERTLManager.m
//  AWERTL
//
//  Created by ByteDance on 2018/9/10.
//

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
        // Use weak references and deduplicate by object identity to avoid duplicate notifications from repeated attachment or multiple reload blocks.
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
    // Enabling RTL already re-evaluates every image. Policy changes during RTL
    // only need the image views, without invoking unrelated reload blocks.
    if (!self.enableRTL) return;
    for (id element in [self registeredElementsSnapshot]) {
        if ([element isKindOfClass:UIImageView.class]) {
            [element awertl_renewLayerTransformForceRecursively:NO];
        }
    }
}

- (BOOL)shouldFlipImageWithName:(NSString *)name
{
    // Check the current delegate each time to avoid using stale selector support information after it is replaced or deallocated.
    id<AWERTLManagerDelegate> delegate = self.delegate;
    if ([delegate respondsToSelector:@selector(AWERTLManager:shouldFlipImageWithName:)]) {
        return [delegate AWERTLManager:self shouldFlipImageWithName:name];
    }
    return [self.flipImageNames containsObject:name];
}

- (void)setEnableRTL:(BOOL)enableRTL
{
    // Even a main-thread no-op supersedes an earlier queued request.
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
    // Take a snapshot before reloading so callbacks can register new objects.
    NSArray *elements = [self registeredElementsSnapshot];
    NSHashTable<UIView *> *rootViews = [NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];
    for (id object in elements) {
        [object awertl_performReload];
        // Reload blocks also support non-view objects; only UIView instances participate in root view mirroring updates.
        if (![object isKindOfClass:[UIView class]]) {
            continue;
        }
        [rootViews addObject:[self rootViewForView:object]];
    }
    
    for (UIView *obj in rootViews) {
        [obj awertl_renewLayerTransformForceRecursively:YES];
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
