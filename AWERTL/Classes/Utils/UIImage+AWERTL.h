//
//  UIImage+AWERTL.h
//  AWERTL
//
//  Created by Xiong Dian on 2018/12/6.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface UIImage (AWERTL)

/// 图片策略使用的资源名。
///
/// imageNamed: 自动记录；其他来源的图片可在赋给 UIImageView 前手动设置。
/// UIImageView 在赋值时复制该名称；共享图片改名后需重新赋值才生效。
@property (nonatomic, strong) NSString *awertl_imageName;

/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;

@end

NS_ASSUME_NONNULL_END
