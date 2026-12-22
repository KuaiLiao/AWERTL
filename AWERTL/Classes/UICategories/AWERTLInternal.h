#import "UIView+AWERTL.h"
#import "AWERTLManager.h"
#import "AWERTLWhiteListManager.h"

@interface UILabel (AWERTLInternal)
- (NSTextAlignment)awertl_unadaptedTextAlignment;
@end

@interface AWERTLWhiteListManager (Internal)
+ (AWERTLViewType)awertl_ruleForClass:(Class)viewClass;
@end

@interface UIView (AWERTLInternal)
- (AWERTLViewType)awertl_configuredViewType;
- (void)awertl_updateCalculatedViewType;
- (AWERTLViewType)awertl_defaultViewType;
- (void)awertl_applyTextDirection:(BOOL)rtl;
- (void)awertl_manageNavigationSemantics;
@end

static inline BOOL AWERTLShouldAdapt(UIView *view) {
    return AWERTLManager.sharedInstance.enableRTL &&
           view.awertl_calculatedViewType != AWERTLViewTypeNormalWithAllDescendants;
}

static inline NSTextAlignment AWERTLTextAlignment(NSTextAlignment alignment, BOOL rtl) {
    if (!rtl) return alignment;
    switch (alignment) {
        case NSTextAlignmentLeft: return NSTextAlignmentRight;
        case NSTextAlignmentRight: return NSTextAlignmentLeft;
        default: return alignment;
    }
}
