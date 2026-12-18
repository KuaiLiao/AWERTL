//
//  UIImageView+AWERTL.m
//  AWERTL
//
//  Created by ByteDance on 2018/12/6.
//

#import "UIImageView+AWERTL.h"
#import "UIView+AWERTL.h"
#import "UIImage+AWERTL.h"
#import "AWERTLManager.h"
#import "AWERTLDefinitions.h"
#import "AWERTLInternal.h"

@implementation UIImageView (AWERTL)

// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load
{
    ALPSwizzle(self, setImage:, awertl_setImage:);
    ALPSwizzle(self, setHighlightedImage:, awertl_setHighlightedImage:);
    ALPSwizzle(self, setHighlighted:, awertl_setHighlighted:);
}

- (void)awertl_setImage:(UIImage *)image
{
    // Store the input image so callers can access the original, unmirrored image.
    self.awerl_origin_image = image;
    [self awertl_setImage:image];
    if (!self.window && image) [AWERTLManager.sharedInstance registerUIElement:self];
    [self awertl_renewLayerTransformForceRecursively:NO];
}

- (void)awertl_setHighlightedImage:(UIImage *)image
{
    [self awertl_setHighlightedImage:image];
    if (!self.window && image) [AWERTLManager.sharedInstance registerUIElement:self];
    if (self.highlighted) [self awertl_renewLayerTransformForceRecursively:NO];
}

- (void)awertl_setHighlighted:(BOOL)highlighted
{
    [self awertl_setHighlighted:highlighted];
    if (self.highlightedImage) [self awertl_renewLayerTransformForceRecursively:NO];
}

- (void)setAwerl_origin_image:(UIImage *)awerl_origin_image {
    objc_setAssociatedObject(self, _cmd, awerl_origin_image, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (UIImage *)awerl_origin_image {
    return objc_getAssociatedObject(self, @selector(setAwerl_origin_image:));
}

- (AWERTLViewType)awertl_defaultViewType
{
    return [objc_getAssociatedObject(self, _cmd) boolValue] ? AWERTLViewTypeFlip : AWERTLViewTypeAuto;
}

- (void)awertl_updateCalculatedViewType
{
    // A policy delegate may read awertl_viewType. Keep property reads free of callbacks.
    if (self.awertl_configuredViewType == AWERTLViewTypeAuto) {
        UIImage *image = self.highlighted && self.highlightedImage ? self.highlightedImage : self.image;
        NSString *name = image.awertl_imageName;
        BOOL flip = (name && [AWERTLManager.sharedInstance shouldFlipImageWithName:name]) || image.flipsForRightToLeftLayoutDirection;
        objc_setAssociatedObject(self, @selector(awertl_defaultViewType), flip ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [super awertl_updateCalculatedViewType];
}

@end
