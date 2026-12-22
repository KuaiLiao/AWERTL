//
//  ALPMasonryAdaption.h
//  AWELocalizations-iOS
//
//  Created by ByteDance on 2018/2/11.
//

#import <Foundation/Foundation.h>

@interface AWERTLMasonryAdaption : NSObject

/// Called by AWERTLAutoLoad during +load. Safe to repeat if Masonry loads later.
/// Physical edges apply process-wide, including when RTL is disabled.
+ (void)awertl_load;

@end
