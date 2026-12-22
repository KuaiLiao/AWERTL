///
///  UIImageView+AWERTL.m
///  AWERTL
///
///  Created by ByteDance on 2018/12/6.
///

#import "UIImageView+AWERTL.h"
#import "UIView+AWERTL.h"
#import "UIImage+AWERTL.h"
#import "AWERTLManager.h"
#import "AWERTLDefinitions.h"
#import "AWERTLInternal.h"

static char AWERTLImageNameKey;
static char AWERTLHighlightedImageNameKey;

@implementation UIImageView (AWERTL)

+ (void)awertl_load
{
    ALPSwizzle(self, setImage:, awertl_setImage:);
    ALPSwizzle(self, setHighlightedImage:, awertl_setHighlightedImage:);
    ALPSwizzle(self, setHighlighted:, awertl_setHighlighted:);
}

- (void)awertl_setImage:(UIImage *)image
{
    self.awerl_origin_image = image;
    /// 名称属于本次赋值；共享 UIImage 后续改名不应改变其他视图已有的策略。
    NSString *name = image.awertl_imageName;
    objc_setAssociatedObject(self, &AWERTLImageNameKey, name, OBJC_ASSOCIATION_COPY_NONATOMIC);
    [self awertl_setImage:image];
    if (name || (image && !self.window)) [AWERTLManager.sharedInstance registerUIElement:self];
    [self awertl_renewLayerTransformForceRecursively:NO];
}

- (void)awertl_setHighlightedImage:(UIImage *)image
{
    NSString *name = image.awertl_imageName;
    objc_setAssociatedObject(self, &AWERTLHighlightedImageNameKey, name, OBJC_ASSOCIATION_COPY_NONATOMIC);
    [self awertl_setHighlightedImage:image];
    if (name || (image && !self.window)) [AWERTLManager.sharedInstance registerUIElement:self];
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
    /// 代理可以读取 awertl_viewType；在更新阶段计算图片策略，避免 getter 调用代理导致递归。
    if (self.awertl_configuredViewType == AWERTLViewTypeAuto) {
        BOOL useHighlighted = self.highlighted && self.highlightedImage != nil;
        UIImage *image = useHighlighted ? self.highlightedImage : self.image;
        NSString *name = objc_getAssociatedObject(self, useHighlighted ? &AWERTLHighlightedImageNameKey : &AWERTLImageNameKey);
        BOOL flip = (name && [AWERTLManager.sharedInstance shouldFlipImageWithName:name]) || image.flipsForRightToLeftLayoutDirection;
        objc_setAssociatedObject(self, @selector(awertl_defaultViewType), flip ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [super awertl_updateCalculatedViewType];
}

@end
