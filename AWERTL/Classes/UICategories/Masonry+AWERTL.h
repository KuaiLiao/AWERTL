//
//  ALPMasonryAdaption.h
//  AWELocalizations-iOS
//
//  Created by ByteDance on 2018/2/11.
//

#import <Foundation/Foundation.h>

@interface AWERTLMasonryAdaption : NSObject

/// Opt in once at startup only for legacy apps that require physical Masonry edges globally.
+ (void)awertl_load;

@end
