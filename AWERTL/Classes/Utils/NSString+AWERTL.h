//
//  NSString+AWERTL.h
//  Pods
//
//  Created by Tang Jian on 2019/5/23.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface NSString (AWERTL)

/// 检查字符串是否以 RLE (U+202B) 开头。
///
/// 不检测文本语言或 Unicode 双向书写方向。
///
/// - Returns: 以 RLE 开头时返回 YES，否则返回 NO。
- (BOOL)isRTLString;

/// 检查字符串是否以 LRE (U+202A) 开头。
///
/// 不检测文本语言或 Unicode 双向书写方向。
///
/// - Returns: 以 LRE 开头时返回 YES，否则返回 NO。
- (BOOL)isLTRString;

/// 返回以 RLE/PDF 包装的字符串。
///
/// 已以 RLE 或 LRE 开头时原样返回，不强制改写已有方向。
///
/// - Returns: 包装后的字符串，或已带方向前缀的原字符串。
- (NSString *)RTLString;

/// 返回以 LRE/PDF 包装的字符串。
///
/// 已以 RLE 或 LRE 开头时原样返回，不强制改写已有方向。
///
/// - Returns: 包装后的字符串，或已带方向前缀的原字符串。
- (NSString *)LTRString;

/// 返回以 FSI/PDI 隔离的字符串。
///
/// 适用于插入的用户名等内容，由其中首个强方向字符决定书写方向，避免干扰周围文案。
/// 每次调用都会包装一层；通常在拼接显示字符串时调用一次，不修改全局 RTL 状态。
///
/// - Returns: 在当前字符串外新增一层 FSI/PDI 包装的字符串。
- (NSString *)awertl_FSIString;

@end

NS_ASSUME_NONNULL_END
