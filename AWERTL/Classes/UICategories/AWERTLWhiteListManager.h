//
//  AWERTLWhiteListManager.h
//  AWERTL
//
//  Created by ByteDance on 2018/12/6.
//

#import "UIView+AWERTL.h"

NS_ASSUME_NONNULL_BEGIN

@interface AWERTLWhiteListManager : NSObject

/// Set before creating views. Auto removes the class rule. Explicit instance settings take precedence.
+ (void)setAutomaticViewType:(AWERTLViewType)type forViewClass:(Class)viewClass;

// Install RTL adaptations in order from a single entry point to avoid relying on category +load execution order.
+ (void)awertl_load;

@end

NS_ASSUME_NONNULL_END
