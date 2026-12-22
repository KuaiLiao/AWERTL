//
//  CALayer+AWERTL.m
//  AWERTL
//
//  Created by ByteDance on 2018/9/10.
//

#import "CALayer+AWERTL.h"
#import "AWERTLDefinitions.h"
#import "AWERTLManager.h"

static char AWERTLLogicalTransformKey;

static NSNumber *AWERTLNegatedNumber(NSNumber *value) {
    return value ? @(-value.doubleValue) : nil;
}

// Horizontal reflection is its own inverse. Copy only the affected branches of a group.
static CAAnimation *AWERTLReflectAnimation(CAAnimation *animation) {
    if ([animation isKindOfClass:CAAnimationGroup.class]) {
        CAAnimationGroup *group = (id)animation;
        CAPropertyAnimation *uniform = [group valueForKey:@"awertl_uniformScale"];
        if (uniform) {
            CAPropertyAnimation *restored = [uniform copy];
            restored.beginTime = group.beginTime;
            return restored;
        }
        NSMutableArray *children = nil;
        NSArray *animations = group.animations;
        for (NSUInteger i = 0; i < animations.count; i++) {
            CAAnimation *child = AWERTLReflectAnimation(animations[i]);
            if (child == animations[i]) continue;
            if (!children) children = [animations mutableCopy];
            children[i] = child;
        }
        if (!children) return animation;
        CAAnimationGroup *copy = [group copy];
        copy.animations = children;
        return copy;
    }
    if (![animation isKindOfClass:CAPropertyAnimation.class]) return animation;
    CAPropertyAnimation *scale = (id)animation;
    BOOL uniform = [scale.keyPath isEqualToString:@"transform.scale"];
    if (!uniform && ![scale.keyPath isEqualToString:@"transform.scale.x"]) return animation;
    CAPropertyAnimation *x;
    if ([scale isKindOfClass:CABasicAnimation.class]) {
        CABasicAnimation *basic = [scale copy];
        basic.fromValue = AWERTLNegatedNumber(basic.fromValue);
        basic.toValue = AWERTLNegatedNumber(basic.toValue);
        basic.byValue = AWERTLNegatedNumber(basic.byValue);
        x = basic;
    } else if ([scale isKindOfClass:CAKeyframeAnimation.class]) {
        CAKeyframeAnimation *keyframes = (id)scale;
        if (keyframes.path || !keyframes.values.count) return animation;
        NSMutableArray *values = [NSMutableArray arrayWithCapacity:keyframes.values.count];
        for (id value in keyframes.values) {
            if (![value isKindOfClass:NSNumber.class]) return animation;
            [values addObject:AWERTLNegatedNumber(value)];
        }
        keyframes = [keyframes copy];
        keyframes.values = values;
        x = keyframes;
    } else {
        return animation;
    }
    if (!uniform) return x;

    // A scalar cannot express a negative X scale and a positive Y scale simultaneously.
    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.beginTime = scale.beginTime;
    group.duration = scale.duration;
    group.speed = scale.speed;
    group.timeOffset = scale.timeOffset;
    group.repeatCount = scale.repeatCount;
    group.repeatDuration = scale.repeatDuration;
    group.autoreverses = scale.autoreverses;
    group.fillMode = scale.fillMode;
    group.removedOnCompletion = scale.removedOnCompletion;
    group.delegate = scale.delegate;
    [group setValue:[scale copy] forKey:@"awertl_uniformScale"];
    CAPropertyAnimation *y = [scale copy];
    CAPropertyAnimation *z = [scale copy];
    x.keyPath = @"transform.scale.x";
    y.keyPath = @"transform.scale.y";
    z.keyPath = @"transform.scale.z";
    for (CAPropertyAnimation *axis in @[x, y, z]) {
        axis.beginTime = 0;
        axis.speed = 1;
        axis.timeOffset = 0;
        axis.repeatCount = 0;
        axis.repeatDuration = 0;
        axis.autoreverses = NO;
        axis.delegate = nil;
    }
    group.animations = @[x, y, z];
    return group;
}

@implementation CALayer (AWERTL)

// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load
{
    ALPSwizzle(self, setAffineTransform:, awertl_setAffineTransform:);
    ALPSwizzle(self, setTransform:, awertl_setTransform:);
    ALPSwizzle(self, affineTransform, awertl_affineTransform);
    ALPSwizzle(self, addAnimation:forKey:, awertl_addAnimation:forKey:);
    ALPSwizzle(self, renderInContext:, awertl_renderInContext:);
}

- (void)setAwertl_basicTransform:(CGAffineTransform)awertl_basicTransform
{
    // Rebuild existing scale animations only when the base mirroring changes to avoid modifying animation values repeatedly.
    NSValue *value = objc_getAssociatedObject(self, @selector(awertl_basicTransform));
    if (!value && CGAffineTransformIsIdentity(awertl_basicTransform)) {
        return;
    }
    CGAffineTransform originTransform = value ? [value CGAffineTransformValue] : CGAffineTransformIdentity;
    if (CGAffineTransformEqualToTransform(originTransform , awertl_basicTransform)) {
        return;
    }
    NSValue *logical = objc_getAssociatedObject(self, &AWERTLLogicalTransformKey);
    CATransform3D transform = logical ? logical.CATransform3DValue : self.transform;
    NSValue *base = CGAffineTransformIsIdentity(awertl_basicTransform) ? nil : [NSValue valueWithCGAffineTransform:awertl_basicTransform];
    objc_setAssociatedObject(self, @selector(awertl_basicTransform), base, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!base) objc_setAssociatedObject(self, &AWERTLLogicalTransformKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [self awertl_applyLogicalTransform:transform base:base];
    [CATransaction commit];
    if ((originTransform.a == -1) == (awertl_basicTransform.a == -1)) return;
    for (NSString *key in self.animationKeys) {
        CAAnimation *current = [self animationForKey:key];
        CAAnimation *updated = AWERTLReflectAnimation(current);
        if (updated != current) [self awertl_addAnimation:updated forKey:key];
    }
}

- (CGAffineTransform)awertl_basicTransform
{
    NSValue *value = objc_getAssociatedObject(self, _cmd);
    return value ? [value CGAffineTransformValue] : CGAffineTransformIdentity;
}

- (void)setAwertl_isRenderStartLayer:(BOOL)awertl_isRenderStartLayer
{
    objc_setAssociatedObject(self, @selector(awertl_isRenderStartLayer), @(awertl_isRenderStartLayer), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (BOOL)awertl_isRenderStartLayer
{
    return [objc_getAssociatedObject(self, _cmd) boolValue];
}

- (void)awertl_setTransform:(CATransform3D)transform
{
    NSValue *base = objc_getAssociatedObject(self, @selector(awertl_basicTransform));
    // Unlike affineTransform, the public 3D getter exposes the physical model matrix.
    if (base && CATransform3DEqualToTransform(transform, self.transform)) return;
    [self awertl_applyLogicalTransform:transform base:base];
}

- (void)awertl_applyLogicalTransform:(CATransform3D)transform base:(NSValue *)base
{
    if (base) {
        objc_setAssociatedObject(self, &AWERTLLogicalTransformKey, [NSValue valueWithCATransform3D:transform], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        transform = CATransform3DConcat(CATransform3DMakeAffineTransform(base.CGAffineTransformValue), transform);
    }
    [self awertl_setTransform:transform];
}

- (void)awertl_setAffineTransform:(CGAffineTransform)m
{
    NSValue *base = objc_getAssociatedObject(self, @selector(awertl_basicTransform));
    if (base) {
        [self awertl_applyLogicalTransform:CATransform3DMakeAffineTransform(m) base:base];
    } else {
        [self awertl_setAffineTransform:m];
    }
}

- (CGAffineTransform)awertl_affineTransform
{
    NSValue *logical = objc_getAssociatedObject(self, &AWERTLLogicalTransformKey);
    return logical ? CATransform3DGetAffineTransform(logical.CATransform3DValue) : [self awertl_affineTransform];
}

- (void)awertl_addAnimation:(CAAnimation *)anim forKey:(NSString *)key
{
    if (self.awertl_basicTransform.a == -1) anim = AWERTLReflectAnimation(anim);
    [self awertl_addAnimation:anim forKey:key];
}

- (void)awertl_renderInContext:(CGContextRef)ctx
{
    if ([AWERTLManager sharedInstance].enableRTL) {
        BOOL isRenderStartLayer = YES;
        CGAffineTransform allSuperLayerTransform = self.awertl_basicTransform;
        CALayer *layer = self;
        while (layer.superlayer) {
            layer = layer.superlayer;
            if ([layer awertl_isRenderStartLayer]) {
                isRenderStartLayer = NO;
                break;
            }
            allSuperLayerTransform = CGAffineTransformConcat(layer.awertl_basicTransform, allSuperLayerTransform);
        }
        if (isRenderStartLayer) {
            [self setAwertl_isRenderStartLayer:YES];
            if (allSuperLayerTransform.a == -1) {
                CGContextSaveGState(ctx);
                CGContextConcatCTM(ctx, CGAffineTransformMakeScale(-1, 1));
                CGContextTranslateCTM(ctx, -self.bounds.size.width, 0);
            }
        }
        [self awertl_renderInContext:ctx];
        if (isRenderStartLayer) {
            [self setAwertl_isRenderStartLayer:NO];
            if (allSuperLayerTransform.a == -1) {
                CGContextRestoreGState(ctx);
            }
        }
    } else {
        [self awertl_renderInContext:ctx];
    }
}

@end
