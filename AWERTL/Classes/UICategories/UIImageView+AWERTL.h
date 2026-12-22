//
//  UIImageView+AWERTL.h
//  AWERTL
//
//  Created by ByteDance on 2018/12/6.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface UIImageView (AWERTL)

/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;

/// 最近一次赋给 image 的原始对象。
///
/// image = nil 时自动清空，不记录 highlightedImage。
/// 直接写此属性只更新记录，不改变显示图片；业务通常只需读取，修改显示请使用 image。
@property (nonatomic, strong, nullable) UIImage *awerl_origin_image;

@end

NS_ASSUME_NONNULL_END
