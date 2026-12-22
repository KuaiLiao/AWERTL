//
//  AWERTLAutoLoad.m
//  AWERTL
//
//  Created by Anonymous on 2020/6/29.
//

#import "AWERTLAutoLoad.h"
#import "AWERTLRemoteViewControllerAdaptor.h"
#import "AWERTLWhiteListManager.h"
#import "CALayer+AWERTL.h"
#import "Masonry+AWERTL.h"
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

// Install the legacy constraint mapping before the controller and view hooks.
+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // 先归一化 Masonry 的 leading/trailing 约束方向，避免原生 RTL 布局
        // 与窗口镜像叠加导致同一位置二次翻转。
        [AWERTLMasonryAdaption awertl_load];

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
