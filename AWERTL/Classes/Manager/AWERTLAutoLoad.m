///
///  AWERTLAutoLoad.m
///  AWERTL
///
///  Created by Anonymous on 2020/6/29.
///

#import "AWERTLAutoLoad.h"
#import "AWERTLRemoteViewControllerAdaptor.h"
#import "AWERTLWhiteListManager.h"
#import "CALayer+AWERTL.h"
#import "TTTAttributedLabel+LocalizationsPlus.h"
#import "UIImageView+AWERTL.h"
#import "UILabel+AWERTL.h"
#import "UITextField+AWERTL.h"
#import "UITextView+AWERTL.h"
#import "UIView+AWERTL.h"
#import "UIWindow+AWERTL.h"
#import "YYLabel+AWERTL.h"
#import "UIImage+AWERTL.h"

@implementation AWERTLAutoLoad

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        /// 所有适配集中安装，避免 category +load 的顺序影响规则和视图更新。
        /// 布局方向由 UIView 管理，实际镜像由 CALayer 完成；不改写第三方框架生成的约束。
        [SFSafariViewController awertl_load];
        [SKCloudServiceSetupViewController awertl_load];
        [UIActivityViewController awertl_load];
        [UIImagePickerController awertl_load];
        [SKStoreProductViewController awertl_load];

        [AWERTLWhiteListManager awertl_load];
        [CALayer awertl_load];
        [AWERTLTTTAttributedLabel awertl_load];
        [UIImageView awertl_load];
        [UILabel awertl_load];
        [UITextField awertl_load];
        [UITextView awertl_load];
        [UIView awertl_load];
        [UIWindow awertl_load];
        [AWERTLYYTextAdaption awertl_load];
        [UIImage awertl_load];
        [UINavigationController awertl_load];
    });
}

@end
