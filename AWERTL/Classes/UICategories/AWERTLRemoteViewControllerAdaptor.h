//
//  UIWebView+AWERTL.h
//  AWERTL
//
//  Created by ByteDance on 2018/10/9.
//

#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import <SafariServices/SafariServices.h>
#import <StoreKit/StoreKit.h>


@interface SFSafariViewController (AWERTL)
/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;
@end

@interface SKCloudServiceSetupViewController (AWERTL)
/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;
@end

@interface UIActivityViewController (AWERTL)
/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;
@end

@interface UIImagePickerController (AWERTL)
/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;
@end

@interface SKStoreProductViewController (AWERTL)
/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;
@end

@interface UINavigationController (AWERTL)
/// 由 AWERTLAutoLoad 自动安装适配；业务无需手动调用。
+ (void)awertl_load;
@end
