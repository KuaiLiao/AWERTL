//
//  AWERTLTests.m
//  AWERTLTests
//

@import XCTest;
#import <Masonry/Masonry.h>
#import "AWERTLManager.h"
#import "AWERTLDefinitions.h"
#import "NSString+AWERTL.h"
#import "UIImage+AWERTL.h"
#import "UIImageView+AWERTL.h"
#import "CALayer+AWERTL.h"
#import "NSObject+AWERTLReloadBlock.h"
#import "UITextView+AWERTL.h"
#import "UIView+AWERTL.h"
#import "AWERTLWhiteListManager.h"
#import "YYLabel+AWERTL.h"
#import "TTTAttributedLabel+LocalizationsPlus.h"
#import <objc/runtime.h>
#import "../../AWERTL/Classes/Utils/AWERTLSwizzle.h"

@interface AWERTLHookBase : NSObject
- (NSInteger)score;
+ (NSInteger)score;
@end
@implementation AWERTLHookBase

- (NSInteger)score {
    return _cmd == @selector(score) ? 10 : -1;
}

+ (NSInteger)score {
    return 2;
}

@end

@interface AWERTLHookChild : AWERTLHookBase
@end
@implementation AWERTLHookChild
@end

@interface AWERTLReentrantHook : NSObject
- (NSInteger)score;
@end
@implementation AWERTLReentrantHook

- (NSInteger)score {
    return 1;
}

@end

@interface AWERTLLegacyHookBase : NSObject
- (NSInteger)valueForHook;
- (NSInteger)replacementValueForHook;
- (double)mismatchedValueForHook;
+ (NSInteger)valueForHook;
@end
@implementation AWERTLLegacyHookBase

- (NSInteger)valueForHook {
    return 10;
}

- (NSInteger)replacementValueForHook {
    return 20;
}

- (double)mismatchedValueForHook {
    return 0.5;
}

+ (NSInteger)valueForHook {
    return 30;
}

@end

@interface AWERTLLegacyHookChild : AWERTLLegacyHookBase
+ (NSInteger)replacementValueForHook;
@end
@implementation AWERTLLegacyHookChild

+ (NSInteger)replacementValueForHook {
    return [self replacementValueForHook] + 5;
}

@end

@interface AWERTLLegacyHookInvalid : AWERTLLegacyHookBase
@end
@implementation AWERTLLegacyHookInvalid
@end

static BOOL AWERTLAddToScore(Class cls, NSInteger delta) {
    SEL selector = @selector(score);
    typedef NSInteger (*Score)(id, SEL);
    return AWERTLSwizzle(cls, selector, class_getInstanceMethod(AWERTLHookBase.class, selector),
        ^id(AWERTLOriginalIMP original) {
            return ^NSInteger(id receiver) {
                return ((Score)original())(receiver, selector) + delta;
            };
        });
}

// The optional adapters discover these test doubles by class name at runtime.
@interface AWERTLTestLabelBase : UIView
@property (nonatomic) NSTextAlignment textAlignment;
@end
@implementation AWERTLTestLabelBase
@end

@interface YYLabel : AWERTLTestLabelBase
@property (nonatomic) BOOL ignoreCommonProperties;
- (void)setTextLayout:(NSNumber *)alignment;
- (void)setAttributedText:(NSAttributedString *)text;
@end
@implementation YYLabel

// YYLabel refreshes its backing ivar from the content without going through the setter.
- (void)setTextLayout:(NSNumber *)alignment {
    if (!self.ignoreCommonProperties) {
        [super setTextAlignment:alignment.integerValue];
    }
}

- (void)setAttributedText:(NSAttributedString *)text {
    NSParagraphStyle *style = [text attribute:NSParagraphStyleAttributeName atIndex:0
                               effectiveRange:NULL];
    if (!self.ignoreCommonProperties) {
        [super setTextAlignment:style.alignment];
    }
}

@end

@interface TTTAttributedLabel : UILabel
@end
@implementation TTTAttributedLabel
@end

@interface AWERTLTestImageView : UIImageView
@end
@implementation AWERTLTestImageView
@end

// 用可切换的代理验证动态图片决策，以及代理释放后的名单回退。
@interface AWERTLTestImageDelegate : NSObject <AWERTLManagerDelegate>
@property (nonatomic, assign) BOOL shouldFlip;
@property (nonatomic, weak) UIImageView *observedView;
@property (nonatomic) NSUInteger calls;
@end

@implementation AWERTLTestImageDelegate

- (BOOL)AWERTLManager:(AWERTLManager *)manager shouldFlipImageWithName:(NSString *)name {
    if (self.observedView && ++self.calls == 1) {
        (void)self.observedView.awertl_viewType;
    }
    return self.shouldFlip && [name isEqualToString:@"arrow"];
}

@end

@interface AWERTLInsetWindow : UIWindow
@property (nonatomic) UIEdgeInsets testInsets;
@end

@implementation AWERTLInsetWindow

- (UIEdgeInsets)safeAreaInsets {
    return self.testInsets;
}

@end

@interface AWERTLRowsController : UITableViewController
@end

@implementation AWERTLRowsController

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return 3;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell =
        [tableView dequeueReusableCellWithIdentifier:@"cell"]
            ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                      reuseIdentifier:@"cell"];
    cell.textLabel.text = @"Row";
    return cell;
}

@end

@interface Tests : XCTestCase
@end

@implementation Tests

- (void)testMasonryMirrorsOnceAcrossUpdateAndRemake {
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 200, 80)];
    UIView *parent = [[UIView alloc] initWithFrame:window.bounds];
    parent.awertl_viewType = AWERTLViewTypeNormal;
    [window addSubview:parent];
    UIView *container = [[UIView alloc] initWithFrame:parent.bounds];
    container.awertl_viewType = AWERTLViewTypeFlip;
    [parent addSubview:container];
    UIView *item = [UIView new];
    [container addSubview:item];
    [item mas_makeConstraints:^(MASConstraintMaker *make) {
        make.leading.equalTo(container.mas_leading).offset(16);
        make.top.equalTo(container);
        make.width.height.mas_equalTo(40);
    }];
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(CGRectGetMinX(item.frame), 16, 0.01);
    XCTAssertEqualWithAccuracy(
        CGRectGetMinX([item convertRect:item.bounds toView:parent]), 144, 0.01);

    [item mas_updateConstraints:^(MASConstraintMaker *make) {
        make.leading.equalTo(container.mas_leading).offset(28);
    }];
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(
        CGRectGetMinX([item convertRect:item.bounds toView:parent]), 132, 0.01);

    [item mas_remakeConstraints:^(MASConstraintMaker *make) {
        make.edges.equalTo(container).insets(UIEdgeInsetsMake(0, 8, 0, 20));
    }];
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(
        CGRectGetMinX([item convertRect:item.bounds toView:parent]), 20, 0.01);
    AWERTLManager.sharedInstance.enableRTL = NO;
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(
        CGRectGetMinX([item convertRect:item.bounds toView:parent]), 8, 0.01);
}

- (void)testMasonryDirectionalEdgesFollowNativeSubtree {
    AWERTLManager.sharedInstance.enableRTL = YES;
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 200, 80)];
    UIView *container = [[UIView alloc] initWithFrame:window.bounds];
    [window addSubview:container];
    UIView *item = [UIView new];
    [container addSubview:item];
    [item mas_makeConstraints:^(MASConstraintMaker *make) {
        make.leading.equalTo(container.mas_leading).offset(16);
        make.trailing.equalTo(container.mas_trailing).offset(-32);
        make.top.bottom.equalTo(container);
    }];
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(CGRectGetMinX(item.frame), 16, 0.01);
    XCTAssertEqualWithAccuracy(CGRectGetMaxX(item.frame), 168, 0.01);

    container.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(CGRectGetMinX(item.frame), 32, 0.01);
    XCTAssertEqualWithAccuracy(CGRectGetMaxX(item.frame), 184, 0.01);

    container.awertl_viewType = AWERTLViewTypeAuto;
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(CGRectGetMinX(item.frame), 16, 0.01);
}

- (void)testMasonryPreservesDirectionalMarginsWhenDisabled {
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 200, 80)];
    container.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    container.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(0, 12, 0, 24);
    UIView *item = [UIView new];
    [container addSubview:item];
    [item mas_makeConstraints:^(MASConstraintMaker *make) {
        make.leading.equalTo(container.mas_leadingMargin).offset(4);
        make.trailing.equalTo(container.mas_trailingMargin).offset(-10);
        make.top.bottom.equalTo(container);
    }];
    [container layoutIfNeeded];
    XCTAssertEqualWithAccuracy(CGRectGetMinX(item.frame), 34, 0.01);
    XCTAssertEqualWithAccuracy(CGRectGetMaxX(item.frame), 184, 0.01);
}

- (void)testChangingImagePolicyUpdatesExistingViewsWithoutReloadingContent {
    AWERTLManager *manager = AWERTLManager.sharedInstance;
    manager.enableRTL = YES;
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    UIImageView *view = [UIImageView new];
    [window addSubview:view];
    UIImage *image = [UIImage new];
    image.awertl_imageName = @"arrow";
    view.image = image;
    __block NSUInteger count = 0;
    [window awertl_addReloadBlockForKey:@"content" andExecuteIt:^{
        count++;
    }];
    XCTAssertEqual(view.layer.awertl_basicTransform.a, -1);
    manager.flipImageNames = @[@"arrow"];
    XCTAssertEqual(view.layer.awertl_basicTransform.a, 1);
    AWERTLTestImageDelegate *delegate = [AWERTLTestImageDelegate new];
    manager.delegate = delegate;
    XCTAssertEqual(view.layer.awertl_basicTransform.a, -1);
    manager.delegate = nil;
    XCTAssertEqual(view.layer.awertl_basicTransform.a, 1);
    XCTAssertEqual(count, 1u);
}

- (void)testScaleKeyframesPreserveTimingAndRestoreLogicalValues {
    CALayer *layer = [CALayer layer];
    CAKeyframeAnimation *zoom = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
    zoom.values = @[@1, @2, @1];
    zoom.keyTimes = @[@0, @0.3, @1];
    zoom.duration = 10;
    [layer addAnimation:zoom forKey:@"zoom"];
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    CAAnimationGroup *group = (id)[layer animationForKey:@"zoom"];
    XCTAssertTrue([group isKindOfClass:CAAnimationGroup.class]);
    if (![group isKindOfClass:CAAnimationGroup.class]) {
        return;
    }
    CAKeyframeAnimation *x = (id)group.animations.firstObject;
    XCTAssertEqualObjects(x.values, (@[@-1, @-2, @-1]));
    XCTAssertEqualObjects(x.keyTimes, zoom.keyTimes);
    XCTAssertEqualObjects([(CAKeyframeAnimation *)group.animations[1] values], zoom.values);
    zoom.keyPath = @"transform.scale.x";
    [layer addAnimation:zoom forKey:@"x"];
    XCTAssertEqualObjects(
        [(CAKeyframeAnimation *)[layer animationForKey:@"x"] values], (@[@-1, @-2, @-1]));
    layer.awertl_basicTransform = CGAffineTransformIdentity;
    XCTAssertEqualObjects(
        [(CAKeyframeAnimation *)[layer animationForKey:@"zoom"] values], (@[@1, @2, @1]));
    XCTAssertEqualObjects(
        [(CAKeyframeAnimation *)[layer animationForKey:@"x"] values], (@[@1, @2, @1]));
}

- (void)testImageNameBelongsToTheAssignmentAcrossDirectionChanges {
    AWERTLManager.sharedInstance.flipImageNames = @[@"arrow"];
    UIImage *shared = [UIImage new];
    shared.awertl_imageName = @"arrow";
    UIImageView *first = [[UIImageView alloc] initWithImage:shared];
    UIImageView *second = [UIImageView new];
    second.highlightedImage = shared;
    shared.awertl_imageName = @"photo";
    second.image = shared;
    AWERTLManager.sharedInstance.enableRTL = YES;
    XCTAssertEqual(first.awertl_viewType, AWERTLViewTypeFlip);
    XCTAssertEqual(second.awertl_calculatedViewType, AWERTLViewTypeNormal);
    second.highlighted = YES;
    XCTAssertEqual(second.awertl_viewType, AWERTLViewTypeFlip);
    first.image = shared;
    XCTAssertEqual(first.awertl_calculatedViewType, AWERTLViewTypeNormal);
    second.highlightedImage = nil;
    XCTAssertEqual(second.awertl_calculatedViewType, AWERTLViewTypeNormal);
}

- (void)testNestedViewMovesBetweenNativeAndMirroredContainers {
    AWERTLManager.sharedInstance.enableRTL = YES;
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 120, 120)];
    UIView *native = [UIView new];
    native.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;
    [window addSubview:native];
    UIView *branch = [UIView new];
    UILabel *label = [UILabel new];
    label.textAlignment = NSTextAlignmentLeft;
    [branch addSubview:label];
    [native addSubview:branch];
    XCTAssertEqual(label.textAlignment, NSTextAlignmentLeft);
    [window addSubview:branch];
    XCTAssertEqual(label.textAlignment, NSTextAlignmentRight);
    XCTAssertEqual(label.layer.awertl_basicTransform.a, -1);
    branch.awertl_viewType = AWERTLViewTypeNormal;
    XCTAssertEqual(label.layer.awertl_basicTransform.a, 1);
    [native addSubview:branch];
    XCTAssertEqual(label.textAlignment, NSTextAlignmentLeft);
}

- (void)testLabelDecodedWhileRTLIsActiveRestoresLogicalAlignment {
    UILabel *label = [UILabel new];
    label.textAlignment = NSTextAlignmentLeft;
    NSData *data = [NSKeyedArchiver archivedDataWithRootObject:label requiringSecureCoding:NO
                                                         error:NULL];
    AWERTLManager.sharedInstance.enableRTL = YES;
    NSKeyedUnarchiver *decoder = [[NSKeyedUnarchiver alloc] initForReadingFromData:data error:NULL];
    decoder.requiresSecureCoding = NO;
    UILabel *decoded = [decoder decodeObjectForKey:NSKeyedArchiveRootObjectKey];
    [decoder finishDecoding];
    XCTAssertEqual(decoded.textAlignment, NSTextAlignmentRight);
    AWERTLManager.sharedInstance.enableRTL = NO;
    XCTAssertEqual(decoded.textAlignment, NSTextAlignmentLeft);
}

- (void)testDecodedTTTLabelDoesNotStoreTheDisplayedAlignment {
    [AWERTLTTTAttributedLabel awertl_load];
    TTTAttributedLabel *label = [TTTAttributedLabel new];
    label.textAlignment = NSTextAlignmentNatural;
    NSData *data = [NSKeyedArchiver archivedDataWithRootObject:label requiringSecureCoding:NO
                                                         error:NULL];
    AWERTLManager.sharedInstance.enableRTL = YES;
    NSKeyedUnarchiver *decoder = [[NSKeyedUnarchiver alloc] initForReadingFromData:data error:NULL];
    decoder.requiresSecureCoding = NO;
    TTTAttributedLabel *decoded = [decoder decodeObjectForKey:NSKeyedArchiveRootObjectKey];
    [decoder finishDecoding];
    XCTAssertEqual(decoded.textAlignment, NSTextAlignmentRight);
    AWERTLManager.sharedInstance.enableRTL = NO;
    XCTAssertEqual(decoded.textAlignment, NSTextAlignmentNatural);
}

- (void)testDirectionChangesPreserveWindowAndContainerSafeAreas {
    UIWindowScene *scene = (id)UIApplication.sharedApplication.connectedScenes.anyObject;
    XCTSkipUnless([scene isKindOfClass:UIWindowScene.class], @"no window scene");
    UIWindow *window = scene.keyWindow;
    UIView *container = window.rootViewController.view;
    XCTAssertNotNil(container);
    [window layoutIfNeeded];
    UIEdgeInsets windowInsets = window.safeAreaInsets;
    UIEdgeInsets containerInsets = container.safeAreaInsets;
    for (NSNumber *enabled in @[@YES, @NO, @YES, @NO]) {
        AWERTLManager.sharedInstance.enableRTL = enabled.boolValue;
        [window layoutIfNeeded];
        XCTAssertTrue(UIEdgeInsetsEqualToEdgeInsets(window.safeAreaInsets, windowInsets));
        XCTAssertTrue(UIEdgeInsetsEqualToEdgeInsets(container.safeAreaInsets, containerInsets));
    }
}

- (void)testImagePolicyMayReadViewTypeWithoutReenteringDelegate {
    UIImageView *view = [UIImageView new];
    AWERTLTestImageDelegate *delegate = [AWERTLTestImageDelegate new];
    delegate.observedView = view;
    delegate.shouldFlip = YES;
    AWERTLManager.sharedInstance.delegate = delegate;
    UIImage *image = [UIImage new];
    image.awertl_imageName = @"arrow";
    view.image = image;
    XCTAssertEqual(view.awertl_viewType, AWERTLViewTypeFlip);
    XCTAssertEqual(delegate.calls, 1u);
}

- (void)testImageInitializerTracksOriginalAndAutomaticFlip {
    AWERTLManager.sharedInstance.flipImageNames = @[@"arrow"];
    UIImage *image = [UIImage new];
    image.awertl_imageName = @"arrow";
    UIImageView *view = [[UIImageView alloc] initWithImage:image];
    XCTAssertEqual(view.awerl_origin_image, image);
    AWERTLManager.sharedInstance.enableRTL = YES;
    XCTAssertEqual(view.layer.awertl_basicTransform.a, -1);
}

- (void)testLatestMainThreadWriteSupersedesQueuedBackgroundDirection {
    AWERTLManager *manager = AWERTLManager.sharedInstance;
    dispatch_semaphore_t queued = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        manager.enableRTL = YES;
        dispatch_semaphore_signal(queued);
    });
    XCTAssertEqual(
        dispatch_semaphore_wait(queued, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC)), 0);
    manager.enableRTL = NO;
    XCTestExpectation *drained = [self expectationWithDescription:@"main queue drained"];
    dispatch_async(dispatch_get_main_queue(), ^{
        [drained fulfill];
    });
    [self waitForExpectations:@[drained] timeout:3];
    XCTAssertFalse(manager.enableRTL);
}

- (void)testTransformWritebackDoesNotApplyMirrorTwice {
    CALayer *layer = [CALayer layer];
    CATransform3D logical = CATransform3DMakeRotation(0.3, 0, 1, 0);
    layer.transform = logical;
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    CATransform3D physical = layer.transform;
    layer.transform = physical;
    XCTAssertTrue(CATransform3DEqualToTransform(physical, layer.transform));
    layer.awertl_basicTransform = CGAffineTransformIdentity;
    XCTAssertTrue(CATransform3DEqualToTransform(logical, layer.transform));
}

- (void)testOffscreenCollectionRestoresSemanticsWithoutWindow {
    AWERTLManager.sharedInstance.enableRTL = YES;
    UIView *root = [UIView new];
    UICollectionView *view =
        [[UICollectionView alloc] initWithFrame:CGRectZero
                           collectionViewLayout:[UICollectionViewFlowLayout new]];
    [root addSubview:view];
    XCTAssertEqual(view.semanticContentAttribute, UISemanticContentAttributeForceLeftToRight);
    AWERTLManager.sharedInstance.enableRTL = NO;
    XCTAssertEqual(view.semanticContentAttribute, UISemanticContentAttributeUnspecified);
}

- (void)testInheritedHookTracksLaterParentHook {
    XCTAssertTrue(AWERTLAddToScore(AWERTLHookChild.class, 3));
    XCTAssertEqual([AWERTLHookBase new].score, 10);
    XCTAssertEqual([AWERTLHookChild new].score, 13);
    XCTAssertTrue(AWERTLAddToScore(AWERTLHookBase.class, 7));
    XCTAssertEqual([AWERTLHookChild new].score, 20);
    XCTAssertFalse(AWERTLAddToScore(AWERTLHookChild.class, 9));
    XCTAssertEqual([AWERTLHookChild new].score, 20);
}

- (void)testConcurrentClassHookInstallsOnce {
    dispatch_apply(20, dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^(size_t index) {
        AWERTLAddToScore(object_getClass(AWERTLHookChild.class), 5);
    });
    XCTAssertEqual([AWERTLHookChild score], 7);
    XCTAssertEqual([AWERTLHookBase score], 2);
}

- (void)testHookReservesSelectorBeforeCallingFactory {
    Class cls = AWERTLReentrantHook.class;
    SEL sel = @selector(score);
    Method prototype = class_getInstanceMethod(cls, sel);
    XCTAssertFalse(AWERTLSwizzle(cls, sel, prototype, ^id(AWERTLOriginalIMP original) {
        return nil;
    }));
    BOOL installed = AWERTLSwizzle(cls, sel, prototype, ^id(AWERTLOriginalIMP original) {
        XCTAssertFalse(AWERTLAddToScore(cls, 10));
        return ^NSInteger(id receiver) {
            return ((NSInteger (*)(id, SEL))original())(receiver, sel) + 2;
        };
    });
    XCTAssertTrue(installed);
    XCTAssertEqual([AWERTLReentrantHook new].score, 3);
}

- (void)testHookRejectsMissingAndMismatchedMethods {
    Method getter = class_getInstanceMethod(UILabel.class, @selector(textAlignment));
    __block BOOL called = NO;
    AWERTLHookFactory unexpected = ^id(AWERTLOriginalIMP original) {
        called = YES;
        return nil;
    };
    XCTAssertFalse(AWERTLSwizzle(Nil, @selector(textAlignment), getter, unexpected));
    XCTAssertFalse(AWERTLSwizzle(NSObject.class, @selector(textAlignment), getter, unexpected));
    XCTAssertFalse(AWERTLSwizzle(UILabel.class, @selector(setTextAlignment:), getter, unexpected));
    XCTAssertFalse(called);
}

- (void)testLegacyInstanceMacroInstallsInheritedPairOnce {
    ALPSwizzle(AWERTLLegacyHookChild.class, valueForHook, replacementValueForHook);
    ALPSwizzle(AWERTLLegacyHookChild.class, valueForHook, replacementValueForHook);
    XCTAssertEqual([AWERTLLegacyHookChild new].valueForHook, 20);
    XCTAssertEqual([AWERTLLegacyHookChild new].replacementValueForHook, 10);
    XCTAssertEqual([AWERTLLegacyHookBase new].valueForHook, 10);
    XCTAssertEqual([AWERTLLegacyHookBase new].replacementValueForHook, 20);
}

- (void)testLegacyClassMacroCallsOriginalWithoutChangingSuperclass {
    ALPSwizzleClass(AWERTLLegacyHookChild.class, valueForHook, replacementValueForHook);
    XCTAssertEqual([AWERTLLegacyHookChild valueForHook], 35);
    XCTAssertEqual([AWERTLLegacyHookChild replacementValueForHook], 30);
    // Check the IMP before calling it, since a leaked hook would recurse on the base class.
    XCTAssertNotEqual(class_getMethodImplementation(
                          object_getClass(AWERTLLegacyHookBase.class), @selector(valueForHook)),
        class_getMethodImplementation(
            object_getClass(AWERTLLegacyHookChild.class), @selector(valueForHook)));
    ALPSwizzleClass(AWERTLLegacyHookChild.class, valueForHook, replacementValueForHook);
    XCTAssertEqual([AWERTLLegacyHookChild valueForHook], 35);
}

- (void)testLegacyMacroRejectsIncompatibleSelectorsWithoutReservingThem {
    Class target = AWERTLLegacyHookInvalid.class;
    SEL original = @selector(valueForHook);
    IMP before = class_getMethodImplementation(target, original);
    ALPSwizzle(target, valueForHook, mismatchedValueForHook);
    XCTAssertEqual(class_getMethodImplementation(target, original), before);
    ALPSwizzle(target, valueForHook, replacementValueForHook);
    XCTAssertEqual([AWERTLLegacyHookInvalid new].valueForHook, 20);
}

- (void)testOptionalLabelHookInstallsOnceAndDoesNotChangeSuperclass {
    [AWERTLYYTextAdaption awertl_load];
    IMP first = class_getMethodImplementation(YYLabel.class, @selector(setTextAlignment:));
    [AWERTLYYTextAdaption awertl_load];
    XCTAssertEqual(
        first, class_getMethodImplementation(YYLabel.class, @selector(setTextAlignment:)));
    AWERTLManager.sharedInstance.enableRTL = YES;
    AWERTLTestLabelBase *base = [AWERTLTestLabelBase new];
    base.textAlignment = NSTextAlignmentLeft;
    XCTAssertEqual(base.textAlignment, NSTextAlignmentLeft);
    YYLabel *label = [YYLabel new];
    label.textAlignment = NSTextAlignmentLeft;
    XCTAssertEqual(label.textAlignment, NSTextAlignmentRight);
    AWERTLManager.sharedInstance.enableRTL = NO;
    XCTAssertEqual(label.textAlignment, NSTextAlignmentLeft);
}

- (void)testOptionalLabelsRespectNativeSubtree {
    [AWERTLYYTextAdaption awertl_load];
    [AWERTLTTTAttributedLabel awertl_load];
    AWERTLManager.sharedInstance.enableRTL = YES;
    UIView *native = [UIView new];
    native.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;
    YYLabel *yy = [YYLabel new];
    yy.textAlignment = NSTextAlignmentLeft;
    [native addSubview:yy];
    XCTAssertEqual(yy.textAlignment, NSTextAlignmentLeft);
    [yy removeFromSuperview];
    XCTAssertEqual(yy.textAlignment, NSTextAlignmentRight);
    TTTAttributedLabel *ttt = [TTTAttributedLabel new];
    ttt.textAlignment = NSTextAlignmentNatural;
    XCTAssertEqual(ttt.textAlignment, NSTextAlignmentRight);
    [native addSubview:ttt];
    XCTAssertEqual(ttt.textAlignment, NSTextAlignmentNatural);
}

- (void)testOptionalLabelHookDoesNotRetainReceiver {
    [AWERTLYYTextAdaption awertl_load];
    __weak YYLabel *weakLabel;
    @autoreleasepool {
        YYLabel *label = [YYLabel new];
        weakLabel = label;
        label.textAlignment = NSTextAlignmentRight;
    }
    XCTAssertNil(weakLabel);
}

- (void)testOptionalLabelLayoutReplacesPreviousLogicalAlignment {
    [AWERTLYYTextAdaption awertl_load];
    AWERTLManager.sharedInstance.enableRTL = YES;
    YYLabel *label = [YYLabel new];
    label.textAlignment = NSTextAlignmentLeft;
    [label setTextLayout:@(NSTextAlignmentRight)];
    XCTAssertEqual(label.textAlignment, NSTextAlignmentLeft);
    AWERTLManager.sharedInstance.enableRTL = NO;
    XCTAssertEqual(label.textAlignment, NSTextAlignmentRight);
    label.ignoreCommonProperties = YES;
    [label setTextLayout:@(NSTextAlignmentCenter)];
    AWERTLManager.sharedInstance.enableRTL = YES;
    XCTAssertEqual(label.textAlignment, NSTextAlignmentRight);
}

- (void)testOptionalLabelAttributedAlignmentIsNotOverwrittenOnReload {
    [AWERTLYYTextAdaption awertl_load];
    YYLabel *label = [YYLabel new];
    label.textAlignment = NSTextAlignmentLeft;
    NSMutableParagraphStyle *style = [NSMutableParagraphStyle new];
    style.alignment = NSTextAlignmentCenter;
    [label setAttributedText:[[NSAttributedString alloc]
                                 initWithString:@"a"
                                     attributes:@{NSParagraphStyleAttributeName: style}]];
    AWERTLManager.sharedInstance.enableRTL = YES;
    XCTAssertEqual(label.textAlignment, NSTextAlignmentCenter);
}

- (void)testOptionalLabelPreservesMixedParagraphAlignments {
    [AWERTLYYTextAdaption awertl_load];
    AWERTLManager.sharedInstance.enableRTL = YES;
    YYLabel *label = [YYLabel new];
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:@"a\nb"];
    NSMutableParagraphStyle *left = [NSMutableParagraphStyle new];
    left.alignment = NSTextAlignmentLeft;
    NSMutableParagraphStyle *right = [NSMutableParagraphStyle new];
    right.alignment = NSTextAlignmentRight;
    [text addAttribute:NSParagraphStyleAttributeName value:left range:NSMakeRange(0, 2)];
    [text addAttribute:NSParagraphStyleAttributeName value:right range:NSMakeRange(2, 1)];
    [label setAttributedText:text];
    XCTAssertEqual(label.textAlignment, NSTextAlignmentLeft);
}

- (void)testDetachedAutomaticImageFollowsDirectionChanges {
    AWERTLManager.sharedInstance.flipImageNames = @[@"arrow"];
    UIImage *arrow = [UIImage new];
    arrow.awertl_imageName = @"arrow";
    UIImageView *view = [UIImageView new];
    view.image = arrow;
    AWERTLManager.sharedInstance.enableRTL = YES;
    XCTAssertEqual(view.layer.awertl_basicTransform.a, -1);
    AWERTLManager.sharedInstance.enableRTL = NO;
    XCTAssertEqual(view.layer.awertl_basicTransform.a, 1);
}

- (void)testNativeRootOverridesForcedParentSemantics {
    AWERTLManager.sharedInstance.enableRTL = YES;
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    UIView *native = [UIView new];
    native.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;
    [window addSubview:native];
    XCTAssertEqual(
        native.effectiveUserInterfaceLayoutDirection, UIUserInterfaceLayoutDirectionRightToLeft);
    native.semanticContentAttribute = UISemanticContentAttributePlayback;
    AWERTLManager.sharedInstance.enableRTL = NO;
    XCTAssertEqual(native.semanticContentAttribute, UISemanticContentAttributePlayback);
}

- (void)testImagePolicyDoesNotOverrideCustomClassRule {
    AWERTLManager.sharedInstance.flipImageNames = @[@"arrow"];
    UIImage *image = [UIImage new];
    image.awertl_imageName = @"arrow";
    AWERTLTestImageView *view = [AWERTLTestImageView new];
    view.image = image;
    [AWERTLWhiteListManager setAutomaticViewType:AWERTLViewTypeNormal
                                    forViewClass:AWERTLTestImageView.class];
    [view awertl_renewLayerTransformForceRecursively:NO];
    XCTAssertEqual(view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    view.awertl_viewType = AWERTLViewTypeFlip;
    XCTAssertEqual(view.awertl_calculatedViewType, AWERTLViewTypeFlip);
    [AWERTLWhiteListManager setAutomaticViewType:AWERTLViewTypeAuto
                                    forViewClass:AWERTLTestImageView.class];
    view.awertl_viewType = AWERTLViewTypeAuto;
    XCTAssertEqual(view.awertl_calculatedViewType, AWERTLViewTypeFlip);
}

- (void)testBackgroundDirectionWriteReloadsOnMainThread {
    NSObject *observer = [NSObject new];
    XCTestExpectation *changed = [self expectationWithDescription:@"RTL updated on main thread"];
    [observer awertl_addReloadBlockForKey:@"direction" andExecuteIt:^{
        if (AWERTLManager.sharedInstance.enableRTL) {
            XCTAssertTrue(NSThread.isMainThread);
            [changed fulfill];
        }
    }];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        AWERTLManager.sharedInstance.enableRTL = YES;
    });
    [self waitForExpectations:@[changed] timeout:3];
    [observer awertl_removeReloadBlockForKey:@"direction"];
}

- (void)testRemoveReloadBlockKeepsOtherKeys {
    NSObject *object = [NSObject new];
    __block NSInteger count = 0;
    [object awertl_addReloadBlockForKey:@"first" andExecuteIt:^{
        count += 10;
    }];
    [object awertl_addReloadBlockForKey:@"second" andExecuteIt:^{
        count++;
    }];
    [object awertl_removeReloadBlockForKey:@"first"];
    AWERTLManager.sharedInstance.enableRTL = YES;
    XCTAssertEqual(count, 12);
}

- (void)testHighlightedImageFollowsAutomaticPolicy {
    UIImageView *view = [UIImageView new];
    UIImage *photo = [UIImage new];
    UIImage *arrow = [UIImage new];
    arrow.awertl_imageName = @"arrow";
    AWERTLManager.sharedInstance.flipImageNames = @[@"arrow"];
    view.image = photo;
    view.highlightedImage = arrow;
    view.highlighted = YES;
    XCTAssertEqual(view.awertl_calculatedViewType, AWERTLViewTypeFlip);
    view.highlighted = NO;
    XCTAssertEqual(view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    XCTAssertEqual(view.awerl_origin_image, photo);
}

- (void)testUniformScaleOnlyMirrorsHorizontalComponent {
    CALayer *layer = [CALayer layer];
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    CABasicAnimation *uniform = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
    uniform.duration = 100;
    uniform.toValue = @2;
    [layer addAnimation:uniform forKey:@"zoom"];
    CAAnimationGroup *group = (id)[layer animationForKey:@"zoom"];
    XCTAssertTrue([group isKindOfClass:CAAnimationGroup.class]);
    if (![group isKindOfClass:CAAnimationGroup.class]) {
        return;
    }
    XCTAssertEqualObjects([(CABasicAnimation *)group.animations[0] toValue], @-2);
    XCTAssertEqualObjects([(CABasicAnimation *)group.animations[1] toValue], @2);
    layer.awertl_basicTransform = CGAffineTransformIdentity;
    CABasicAnimation *restored = (id)[layer animationForKey:@"zoom"];
    XCTAssertEqualObjects(restored.keyPath, @"transform.scale");
    XCTAssertEqualObjects(restored.toValue, @2);
}

- (void)testNestedScaleGroupPreservesByValueAndTiming {
    CALayer *layer = [CALayer layer];
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform.scale.x"];
    a.byValue = @0.5;
    CAAnimationGroup *child = [CAAnimationGroup animation];
    child.animations = @[a];
    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = @[child];
    group.duration = 100;
    group.beginTime = CACurrentMediaTime() + 5;
    [layer addAnimation:group forKey:@"nested"];
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    CAAnimationGroup *installed = (id)[layer animationForKey:@"nested"];
    CAAnimationGroup *inner = (id)installed.animations.firstObject;
    CABasicAnimation *scale = (id)inner.animations.firstObject;
    XCTAssertNil(scale.fromValue);
    XCTAssertNil(scale.toValue);
    XCTAssertEqualObjects(scale.byValue, @-0.5);
    XCTAssertEqualObjects(a.byValue, @0.5);
    XCTAssertEqual(installed.beginTime, group.beginTime);
}

- (void)testTransformWritesKeepMirrorAndRestoreLatestValue {
    CALayer *layer = [CALayer layer];
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    CGAffineTransform affine = CGAffineTransformMakeScale(2, 3);
    layer.affineTransform = affine;
    XCTAssertEqual(layer.transform.m11, -2);
    XCTAssertTrue(CGAffineTransformEqualToTransform(layer.affineTransform, affine));
    layer.transform = CATransform3DMakeScale(4, 5, 6);
    XCTAssertEqual(layer.transform.m11, -4);
    layer.awertl_basicTransform = CGAffineTransformIdentity;
    XCTAssertEqual(layer.transform.m11, 4);
    XCTAssertEqual(layer.transform.m33, 6);
}

- (void)testExplicitImageFlipAndReturnToAuto {
    UIImageView *view = [UIImageView new];
    view.awertl_viewType = AWERTLViewTypeFlip;
    view.image = [UIImage new];
    XCTAssertEqual(view.awertl_viewType, AWERTLViewTypeFlip);
    view.awertl_viewType = AWERTLViewTypeAuto;
    XCTAssertEqual(view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    UIImage *arrow = [UIImage new];
    arrow.awertl_imageName = @"arrow";
    [AWERTLManager sharedInstance].flipImageNames = @[@"arrow"];
    view.image = arrow;
    view.awertl_viewType = AWERTLViewTypeFlip;
    view.image = nil;
    XCTAssertEqual(view.awertl_viewType, AWERTLViewTypeFlip);
}

- (void)testTextDirectionAndExplicitSemanticsRoundTrip {
    UITextField *field = [UITextField new];
    field.textAlignment = NSTextAlignmentNatural;
    UITextView *text = [UITextView new];
    text.textAlignment = NSTextAlignmentJustified;
    UILabel *label = [UILabel new];
    label.semanticContentAttribute = UISemanticContentAttributeSpatial;
    label.textAlignment = NSTextAlignmentRight;
    AWERTLManager.sharedInstance.enableRTL = YES;
    XCTAssertEqual(field.textAlignment, NSTextAlignmentNatural);
    XCTAssertEqual(text.textAlignment, NSTextAlignmentJustified);
    XCTAssertEqual(label.semanticContentAttribute, UISemanticContentAttributeSpatial);
    XCTAssertEqual(label.textAlignment, NSTextAlignmentLeft);
    AWERTLManager.sharedInstance.enableRTL = NO;
    XCTAssertEqual(label.textAlignment, NSTextAlignmentRight);
}

- (void)testNativeSubtreeRestoresTextAndInsetsWhenReparented {
    AWERTLManager.sharedInstance.enableRTL = YES;
    UIView *native = [UIView new];
    native.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;
    UITextView *text = [UITextView new];
    text.textAlignment = NSTextAlignmentLeft;
    text.textContainerInset = UIEdgeInsetsMake(0, 2, 0, 8);
    [native addSubview:text];
    XCTAssertEqual(text.textAlignment, NSTextAlignmentLeft);
    XCTAssertEqual(text.textContainerInset.left, 2);
    [text removeFromSuperview];
    XCTAssertEqual(text.textAlignment, NSTextAlignmentRight);
    XCTAssertEqual(text.textContainerInset.left, 8);
}

- (void)testDisabledNavigationAndCollectionRestoreSemantics {
    UINavigationController *nav = [UINavigationController new];
    [nav loadViewIfNeeded];
    XCTAssertNotEqual(
        nav.view.semanticContentAttribute, UISemanticContentAttributeForceLeftToRight);
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    UICollectionView *view =
        [[UICollectionView alloc] initWithFrame:CGRectZero
                           collectionViewLayout:[UICollectionViewFlowLayout new]];
    [window addSubview:view];
    UISemanticContentAttribute original = view.semanticContentAttribute;
    AWERTLManager.sharedInstance.enableRTL = YES;
    XCTAssertEqual(view.semanticContentAttribute, UISemanticContentAttributeForceLeftToRight);
    AWERTLManager.sharedInstance.enableRTL = NO;
    XCTAssertEqual(view.semanticContentAttribute, original);
}

- (void)testChangingWindowInsetsReplacesOnlyTheMirrorAdjustment {
    AWERTLInsetWindow *window =
        [[AWERTLInsetWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 600)];
    UIViewController *page = [UIViewController new];
    page.view.frame = window.bounds;
    page.additionalSafeAreaInsets = UIEdgeInsetsMake(1, 2, 3, 4);
    [window addSubview:page.view];
    AWERTLManager.sharedInstance.enableRTL = YES;
    window.testInsets = UIEdgeInsetsMake(10, 7, 20, 47);
    [window safeAreaInsetsDidChange];
    [window awertl_renewLayerTransformForceRecursively:YES];
    XCTAssertTrue(UIEdgeInsetsEqualToEdgeInsets(
        page.additionalSafeAreaInsets, UIEdgeInsetsMake(1, 42, 3, -36)));
    page.view.frame = CGRectInset(window.bounds, 60, 0);
    [page.view layoutIfNeeded];
    XCTAssertTrue(
        UIEdgeInsetsEqualToEdgeInsets(page.additionalSafeAreaInsets, UIEdgeInsetsMake(1, 2, 3, 4)));
    page.view.frame = window.bounds;
    [page.view layoutIfNeeded];
    XCTAssertTrue(UIEdgeInsetsEqualToEdgeInsets(
        page.additionalSafeAreaInsets, UIEdgeInsetsMake(1, 42, 3, -36)));
    UIEdgeInsets updated = page.additionalSafeAreaInsets;
    updated.bottom = 15;
    page.additionalSafeAreaInsets = updated;
    window.testInsets = UIEdgeInsetsMake(10, 35, 20, 5);
    [window safeAreaInsetsDidChange];
    XCTAssertTrue(UIEdgeInsetsEqualToEdgeInsets(
        page.additionalSafeAreaInsets, UIEdgeInsetsMake(1, -28, 15, 34)));
    window.testInsets = UIEdgeInsetsZero;
    [window safeAreaInsetsDidChange];
    XCTAssertTrue(UIEdgeInsetsEqualToEdgeInsets(
        page.additionalSafeAreaInsets, UIEdgeInsetsMake(1, 2, 15, 4)));
}

/// 用可控的非对称安全区窗口验证补偿，不依赖 Duo 模拟器。左 7、右 47，补偿量为 40。
- (AWERTLInsetWindow *)asymmetricWindow {
    AWERTLInsetWindow *window =
        [[AWERTLInsetWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 600)];
    window.testInsets = UIEdgeInsetsMake(10, 7, 20, 47);
    return window;
}

- (void)awertl_assertInsetsOfController:(UIViewController *)controller
                                   left:(CGFloat)left
                                  right:(CGFloat)right {
    UIEdgeInsets insets = controller.additionalSafeAreaInsets;
    XCTAssertEqualWithAccuracy(insets.left, left, 0.01, @"%@", controller);
    XCTAssertEqualWithAccuracy(insets.right, right, 0.01, @"%@", controller);
}

- (void)assertMirroredPositionOfMarker:(UIView *)marker enabled:(BOOL)enabled {
    UIWindow *window = marker.window;
    XCTAssertNotNil(window);
    CGRect rect = [marker.layer convertRect:marker.bounds toLayer:window.layer];
    CGFloat width = CGRectGetWidth(window.bounds);
    CGFloat x = window.layer.transform.m11 < 0 ? width - CGRectGetMidX(rect) : CGRectGetMidX(rect);
    CGFloat original = marker.center.x;
    XCTAssertEqualWithAccuracy(
        x, enabled ? width - original : original, 0.5, @"%@", marker.superview);
}

- (void)testSwitchLanguageWithRebuiltRootAndReusedPages {
    AWERTLInsetWindow *window = [self asymmetricWindow];
    window.rootViewController = [UIViewController new];
    window.hidden = NO;
    AWERTLManager *manager = AWERTLManager.sharedInstance;
    for (NSNumber *enabled in @[@YES, @NO]) {
        manager.enableRTL = enabled.boolValue;
        UIViewController *page = [UIViewController new];
        UIView *marker = [[UIView alloc] initWithFrame:CGRectMake(50, 100, 20, 20)];
        [page.view addSubview:marker];
        UINavigationController *nav =
            [[UINavigationController alloc] initWithRootViewController:page];
        UITabBarController *tabs = [UITabBarController new];
        tabs.viewControllers = @[nav, [UIViewController new]];
        window.rootViewController = tabs;
        [window layoutIfNeeded];
        [self assertMirroredPositionOfMarker:marker enabled:enabled.boolValue];
        [nav pushViewController:[UIViewController new] animated:NO];
        [window layoutIfNeeded];
        manager.enableRTL = !enabled.boolValue;
        [nav popViewControllerAnimated:NO];
        [window layoutIfNeeded];
        [self assertMirroredPositionOfMarker:marker enabled:!enabled.boolValue];
        manager.enableRTL = enabled.boolValue;
        [window layoutIfNeeded];
        [self assertMirroredPositionOfMarker:marker enabled:enabled.boolValue];
    }
    window.hidden = YES;
}

- (void)testSwitchLanguageWithInheritedPageDirection {
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *page = [UIViewController new];
    page.view.awertl_viewType = AWERTLViewTypeInherit;
    UIView *marker = [[UIView alloc] initWithFrame:CGRectMake(50, 100, 20, 20)];
    [page.view addSubview:marker];
    window.rootViewController = [[UINavigationController alloc] initWithRootViewController:page];
    window.hidden = NO;
    for (NSNumber *enabled in @[@NO, @YES, @NO, @YES]) {
        AWERTLManager.sharedInstance.enableRTL = enabled.boolValue;
        [window layoutIfNeeded];
        [self assertMirroredPositionOfMarker:marker enabled:enabled.boolValue];
        [self awertl_assertInsetsOfController:page left:enabled.boolValue ? 40 : 0
                                        right:enabled.boolValue ? -40 : 0];
    }
    window.rootViewController.view.awertl_viewType = AWERTLViewTypeNormal;
    [self assertMirroredPositionOfMarker:marker enabled:NO];
    [self awertl_assertInsetsOfController:page left:0 right:0];
    window.rootViewController.view.awertl_viewType = AWERTLViewTypeAuto;
    [self assertMirroredPositionOfMarker:marker enabled:YES];
    [self awertl_assertInsetsOfController:page left:40 right:-40];
    page.view.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;
    [self assertMirroredPositionOfMarker:marker enabled:NO];
    [self awertl_assertInsetsOfController:page left:0 right:0];
    window.hidden = YES;
}

- (void)testSwitchLanguageAfterReplacingTabContent {
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UITabBarController *tabs = [UITabBarController new];
    tabs.viewControllers = @[[UIViewController new]];
    window.rootViewController = tabs;
    window.hidden = NO;
    [window layoutIfNeeded];
    UIViewController *page = [UIViewController new];
    page.view.awertl_viewType = AWERTLViewTypeInherit;
    UIView *marker = [[UIView alloc] initWithFrame:CGRectMake(50, 100, 20, 20)];
    [page.view addSubview:marker];
    tabs.viewControllers = @[page];
    [window layoutIfNeeded];
    for (NSNumber *enabled in @[@YES, @NO, @YES]) {
        AWERTLManager.sharedInstance.enableRTL = enabled.boolValue;
        [window layoutIfNeeded];
        [self assertMirroredPositionOfMarker:marker enabled:enabled.boolValue];
    }
    window.hidden = YES;
}

- (void)testWindowDirectionChangeRefreshesPageBehindPhysicalNavigation {
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *page = [UIViewController new];
    UIView *marker = [[UIView alloc] initWithFrame:CGRectMake(50, 100, 20, 20)];
    [page.view addSubview:marker];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:page];
    window.rootViewController = nav;
    window.hidden = NO;
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    for (NSNumber *type in @[@(AWERTLViewTypeNormal), @(AWERTLViewTypeAuto)]) {
        window.awertl_viewType = type.unsignedIntegerValue;
        BOOL mirrored = type.unsignedIntegerValue == AWERTLViewTypeAuto;
        [self assertMirroredPositionOfMarker:marker enabled:mirrored];
        [self awertl_assertInsetsOfController:page left:mirrored ? 40 : 0 right:mirrored ? -40 : 0];
        XCTAssertEqual(nav.navigationBar.awertl_calculatedViewType,
            mirrored ? AWERTLViewTypeNormalWithAllDescendants : AWERTLViewTypeNormal);
        AWERTLViewType incremental = page.view.awertl_calculatedViewType;
        [window awertl_renewLayerTransformForceRecursively:YES];
        XCTAssertEqual(page.view.awertl_calculatedViewType, incremental);
    }
    window.hidden = YES;
}

- (void)testInheritedNavigationPassesTabDirectionToPageOnly {
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *page = [UIViewController new];
    page.view.awertl_viewType = AWERTLViewTypeInherit;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:page];
    nav.view.awertl_viewType = AWERTLViewTypeInherit;
    UITabBarController *tabs = [UITabBarController new];
    tabs.viewControllers = @[nav];
    window.rootViewController = tabs;
    window.hidden = NO;
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    for (NSNumber *type in
        @[@(AWERTLViewTypeAuto), @(AWERTLViewTypeNormal), @(AWERTLViewTypeAuto)]) {
        tabs.view.awertl_viewType = type.unsignedIntegerValue;
        BOOL mirrored = type.unsignedIntegerValue == AWERTLViewTypeAuto;
        XCTAssertEqual(nav.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
        XCTAssertEqual(page.view.awertl_calculatedViewType,
            mirrored ? AWERTLViewTypeFlip : AWERTLViewTypeNormal);
        [self awertl_assertInsetsOfController:nav left:0 right:0];
        [self awertl_assertInsetsOfController:page left:mirrored ? 40 : 0 right:mirrored ? -40 : 0];
    }
    nav.view.awertl_viewType = AWERTLViewTypeAuto;
    tabs.view.awertl_viewType = AWERTLViewTypeNormal;
    XCTAssertEqual(page.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    [self awertl_assertInsetsOfController:page left:0 right:0];
    window.hidden = YES;
}

- (void)testNestedBarContainerUndoesParentCompensation {
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *root = [UIViewController new];
    UIViewController *page = [UIViewController new];
    UINavigationController *navigation =
        [[UINavigationController alloc] initWithRootViewController:page];
    [root addChildViewController:navigation];
    navigation.view.frame = root.view.bounds;
    [root.view addSubview:navigation.view];
    [navigation didMoveToParentViewController:root];
    window.rootViewController = root;
    AWERTLManager.sharedInstance.enableRTL = YES;
    window.hidden = NO;
    [window layoutIfNeeded];
    // 根容器随窗口镜像，导航容器恢复物理方向，内容页再次镜像。
    [self awertl_assertInsetsOfController:root left:40 right:-40];
    [self awertl_assertInsetsOfController:navigation left:-40 right:40];
    [self awertl_assertInsetsOfController:page left:40 right:-40];
    AWERTLManager.sharedInstance.enableRTL = NO;
    [window layoutIfNeeded];
    [self awertl_assertInsetsOfController:root left:0 right:0];
    [self awertl_assertInsetsOfController:navigation left:0 right:0];
    [self awertl_assertInsetsOfController:page left:0 right:0];
    window.hidden = YES;
}

- (void)testTabBarNavigationPageCompensatesOnlyThePage {
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *page = [UIViewController new];
    UINavigationController *navigation =
        [[UINavigationController alloc] initWithRootViewController:page];
    UITabBarController *tabs = [UITabBarController new];
    tabs.viewControllers = @[navigation];
    window.rootViewController = tabs;
    AWERTLManager.sharedInstance.enableRTL = YES;
    window.hidden = NO;
    [window layoutIfNeeded];
    [self awertl_assertInsetsOfController:tabs left:0 right:0];
    [self awertl_assertInsetsOfController:navigation left:0 right:0];
    [self awertl_assertInsetsOfController:page left:40 right:-40];
    AWERTLManager.sharedInstance.enableRTL = NO;
    [window layoutIfNeeded];
    [self awertl_assertInsetsOfController:page left:0 right:0];
    window.hidden = YES;
}

- (void)testWindowShownWhileRTLEnabledCompensatesPage {
    AWERTLManager.sharedInstance.enableRTL = YES;
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *page = [UIViewController new];
    page.additionalSafeAreaInsets = UIEdgeInsetsMake(1, 2, 3, 4);
    window.rootViewController = page;
    window.hidden = NO;
    [window layoutIfNeeded];
    [self awertl_assertInsetsOfController:page left:42 right:-36];
    AWERTLManager.sharedInstance.enableRTL = NO;
    [window layoutIfNeeded];
    [self awertl_assertInsetsOfController:page left:2 right:4];
    window.hidden = YES;
}

- (void)testSymmetricWindowNeverCompensates {
    AWERTLInsetWindow *window = [self asymmetricWindow];
    window.testInsets = UIEdgeInsetsMake(10, 20, 20, 20);
    UIViewController *page = [UIViewController new];
    UINavigationController *navigation =
        [[UINavigationController alloc] initWithRootViewController:page];
    window.rootViewController = navigation;
    AWERTLManager.sharedInstance.enableRTL = YES;
    window.hidden = NO;
    [window layoutIfNeeded];
    [self awertl_assertInsetsOfController:navigation left:0 right:0];
    [self awertl_assertInsetsOfController:page left:0 right:0];
    AWERTLManager.sharedInstance.enableRTL = NO;
    window.hidden = YES;
}

- (void)testRewritingOriginalAdditionalSafeAreaInsetsKeepsCompensation {
    // 写入业务原值时，框架应重新叠加上当前补偿，而不是把补偿冲掉。
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *page = [UIViewController new];
    page.additionalSafeAreaInsets = UIEdgeInsetsMake(1, 2, 3, 4);
    window.rootViewController = page;
    window.hidden = NO;
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    [self awertl_assertInsetsOfController:page left:42 right:-36];
    page.additionalSafeAreaInsets = UIEdgeInsetsMake(1, 2, 3, 4);
    [self awertl_assertInsetsOfController:page left:42 right:-36];
    AWERTLManager.sharedInstance.enableRTL = NO;
    [window layoutIfNeeded];
    [self awertl_assertInsetsOfController:page left:2 right:4];
    window.hidden = YES;
}

- (void)testIncrementingDisplayedAdditionalSafeAreaInsetsStacksCompensation {
    // 读值已含补偿；在读值上累加水平边距会再次叠加同一补偿量。
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *page = [UIViewController new];
    page.additionalSafeAreaInsets = UIEdgeInsetsMake(1, 2, 3, 4);
    window.rootViewController = page;
    window.hidden = NO;
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    UIEdgeInsets displayed = page.additionalSafeAreaInsets;
    displayed.left += 1;
    displayed.right += 1;
    page.additionalSafeAreaInsets = displayed;
    [self awertl_assertInsetsOfController:page left:83 right:-75];
    AWERTLManager.sharedInstance.enableRTL = NO;
    window.hidden = YES;
}

- (void)testNarrowChildControllerDoesNotCompensateSafeArea {
    // 非全宽子控制器沿用父级方向，不再单独换算安全区。
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *root = [UIViewController new];
    UIViewController *child = [UIViewController new];
    child.additionalSafeAreaInsets = UIEdgeInsetsMake(1, 2, 3, 4);
    window.rootViewController = root;
    window.hidden = NO;
    [root addChildViewController:child];
    child.view.autoresizingMask = UIViewAutoresizingNone;
    child.view.frame = CGRectMake(40, 0, 320, 600);
    [root.view addSubview:child.view];
    [child didMoveToParentViewController:root];
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    XCTAssertEqual(CGRectGetWidth(child.view.bounds), 320);
    [self awertl_assertInsetsOfController:root left:40 right:-40];
    [self awertl_assertInsetsOfController:child left:2 right:4];
    child.view.frame = window.bounds;
    [child.view setNeedsLayout];
    [window layoutIfNeeded];
    XCTAssertEqual(CGRectGetWidth(child.view.bounds), CGRectGetWidth(window.bounds));
    [self awertl_assertInsetsOfController:child left:2 right:4];
    AWERTLManager.sharedInstance.enableRTL = NO;
    [window layoutIfNeeded];
    [self awertl_assertInsetsOfController:root left:0 right:0];
    [self awertl_assertInsetsOfController:child left:2 right:4];
    window.hidden = YES;
}

- (void)testHiddenTabBarAfterMountKeepsContentAndCustomBarMirrored {
    // 标签栏在挂载后隐藏时，容器和自定义底栏应改随窗口镜像。
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *page = [UIViewController new];
    UIView *pageMarker = [[UIView alloc] initWithFrame:CGRectMake(50, 100, 20, 20)];
    [page.view addSubview:pageMarker];
    UITabBarController *tabs = [UITabBarController new];
    tabs.viewControllers = @[page];
    UIView *customBar = [[UIView alloc] initWithFrame:CGRectMake(0, 520, 400, 60)];
    UIView *barMarker = [[UIView alloc] initWithFrame:CGRectMake(50, 20, 20, 20)];
    [customBar addSubview:barMarker];
    window.rootViewController = tabs;
    window.hidden = NO;
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    [tabs.view addSubview:customBar];
    [window layoutIfNeeded];
    XCTAssertEqual(tabs.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    XCTAssertEqual(tabs.tabBar.awertl_calculatedViewType, AWERTLViewTypeNormalWithAllDescendants);
    [self assertMirroredPositionOfMarker:pageMarker enabled:YES];
    [self assertMirroredPositionOfMarker:barMarker enabled:NO];
    tabs.tabBar.hidden = YES;
    [tabs.view setNeedsLayout];
    [window layoutIfNeeded];
    XCTAssertEqual(tabs.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
    XCTAssertEqual(page.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
    [self assertMirroredPositionOfMarker:pageMarker enabled:YES];
    [self assertMirroredPositionOfMarker:barMarker enabled:YES];
    [self awertl_assertInsetsOfController:page left:0 right:0];
    tabs.tabBar.hidden = NO;
    [tabs.view setNeedsLayout];
    [window layoutIfNeeded];
    XCTAssertEqual(tabs.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    XCTAssertEqual(tabs.tabBar.awertl_calculatedViewType, AWERTLViewTypeNormalWithAllDescendants);
    [self assertMirroredPositionOfMarker:barMarker enabled:NO];
    [self awertl_assertInsetsOfController:page left:40 right:-40];
    AWERTLManager.sharedInstance.enableRTL = NO;
    window.hidden = YES;
}

- (void)testSystemTabBarHiddenAPIAfterMountKeepsContentMirrored {
    if (@available(iOS 18.0, *)) {
        AWERTLInsetWindow *window = [self asymmetricWindow];
        UIViewController *page = [UIViewController new];
        UITabBarController *tabs = [UITabBarController new];
        tabs.viewControllers = @[page];
        window.rootViewController = tabs;
        window.hidden = NO;
        AWERTLManager.sharedInstance.enableRTL = YES;
        [window layoutIfNeeded];
        XCTAssertEqual(tabs.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
        [tabs setTabBarHidden:YES animated:NO];
        [tabs.view setNeedsLayout];
        [window layoutIfNeeded];
        XCTAssertEqual(tabs.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
        XCTAssertEqual(page.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
        [tabs setTabBarHidden:NO animated:NO];
        [tabs.view setNeedsLayout];
        [window layoutIfNeeded];
        XCTAssertEqual(tabs.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
        AWERTLManager.sharedInstance.enableRTL = NO;
        window.hidden = YES;
    }
}

- (void)testHidingTabBarKeepsVisibleNavigationPhysical {
    // 只隐藏标签栏时，仍显示导航栏的内层容器继续保持物理方向。
    AWERTLInsetWindow *window = [self asymmetricWindow];
    UIViewController *page = [UIViewController new];
    UINavigationController *navigation =
        [[UINavigationController alloc] initWithRootViewController:page];
    UITabBarController *tabs = [UITabBarController new];
    tabs.viewControllers = @[navigation];
    window.rootViewController = tabs;
    window.hidden = NO;
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    XCTAssertEqual(tabs.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    XCTAssertEqual(navigation.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    XCTAssertEqual(page.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
    tabs.tabBar.hidden = YES;
    [tabs.view setNeedsLayout];
    [window layoutIfNeeded];
    XCTAssertEqual(tabs.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
    XCTAssertEqual(navigation.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    XCTAssertEqual(page.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
    [self awertl_assertInsetsOfController:tabs left:40 right:-40];
    [self awertl_assertInsetsOfController:navigation left:-40 right:40];
    [self awertl_assertInsetsOfController:page left:40 right:-40];
    AWERTLManager.sharedInstance.enableRTL = NO;
    window.hidden = YES;
}

- (void)testDuoSceneCompensationUsesRealAsymmetricInsets {
    UIWindowScene *scene = (id)UIApplication.sharedApplication.connectedScenes.anyObject;
    XCTSkipUnless([scene isKindOfClass:UIWindowScene.class], @"no window scene");
    UIWindow *probe = scene.keyWindow ?: scene.windows.firstObject;
    UIEdgeInsets physical = probe.safeAreaInsets;
    XCTSkipUnless(fabs(physical.left - physical.right) > 0.5, @"需要左右不对称安全区，例如 iPhone Duo");
    UIWindow *window = [[UIWindow alloc] initWithWindowScene:scene];
    UIViewController *page = [UIViewController new];
    UINavigationController *navigation =
        [[UINavigationController alloc] initWithRootViewController:page];
    window.rootViewController = navigation;
    window.hidden = NO;
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    physical = window.safeAreaInsets;
    CGFloat delta = physical.right - physical.left;
    [self awertl_assertInsetsOfController:navigation left:0 right:0];
    [self awertl_assertInsetsOfController:page left:delta right:-delta];
    UILayoutGuide *guide = page.view.safeAreaLayoutGuide;
    UIView *content = [UIView new];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [page.view addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [content.leftAnchor constraintEqualToAnchor:guide.leftAnchor],
        [content.rightAnchor constraintEqualToAnchor:guide.rightAnchor],
        [content.topAnchor constraintEqualToAnchor:guide.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:guide.bottomAnchor],
    ]];
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(page.view.safeAreaInsets.left, physical.right, 0.5);
    XCTAssertEqualWithAccuracy(page.view.safeAreaInsets.right, physical.left, 0.5);
    XCTAssertEqualWithAccuracy(CGRectGetMinX(content.frame), physical.right, 0.5);
    XCTAssertEqualWithAccuracy(
        CGRectGetMaxX(content.frame), CGRectGetWidth(page.view.bounds) - physical.left, 0.5);
    AWERTLManager.sharedInstance.enableRTL = NO;
    window.hidden = YES;
}

- (void)testMirroringKeepsSceneSafeAreaOnPhysicalSide {
    UIWindowScene *scene = (id)UIApplication.sharedApplication.connectedScenes.anyObject;
    XCTSkipUnless([scene isKindOfClass:UIWindowScene.class], @"no window scene");
    UIWindow *window = [[UIWindow alloc] initWithWindowScene:scene];
    UIViewController *page = [UIViewController new];
    UINavigationController *controller =
        [[UINavigationController alloc] initWithRootViewController:page];
    UIEdgeInsets extra = UIEdgeInsetsMake(3, 5, 7, 11);
    controller.additionalSafeAreaInsets = extra;
    window.rootViewController = controller;
    window.hidden = NO;
    UIView *root = page.view;
    UILayoutGuide *guide = root.safeAreaLayoutGuide;
    UIView *content = [UIView new];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [content.leftAnchor constraintEqualToAnchor:guide.leftAnchor],
        [content.rightAnchor constraintEqualToAnchor:guide.rightAnchor],
        [content.topAnchor constraintEqualToAnchor:guide.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:guide.bottomAnchor],
    ]];
    [window layoutIfNeeded];
    UIEdgeInsets physical = window.safeAreaInsets;
    for (NSNumber *enabled in @[@YES, @NO, @YES]) {
        AWERTLManager.sharedInstance.enableRTL = enabled.boolValue;
        [window layoutIfNeeded];
        CGFloat left = enabled.boolValue ? physical.right : physical.left;
        CGFloat right = enabled.boolValue ? physical.left : physical.right;
        XCTAssertTrue(UIEdgeInsetsEqualToEdgeInsets(controller.additionalSafeAreaInsets, extra));
        XCTAssertEqual(root.safeAreaInsets.left, left + extra.left);
        XCTAssertEqual(root.safeAreaInsets.right, right + extra.right);
        XCTAssertEqual(CGRectGetMinX(content.frame), left + extra.left);
        XCTAssertEqual(
            CGRectGetMaxX(content.frame), CGRectGetWidth(root.bounds) - right - extra.right);
        XCTAssertEqual(window.safeAreaInsets.top, physical.top);
        XCTAssertEqual(window.safeAreaInsets.bottom, physical.bottom);
        if (physical.left != physical.right && enabled.boolValue) {
            XCTAssertEqual(controller.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
            XCTAssertEqual(page.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
        }
    }
    UIViewController *second = [UIViewController new];
    window.rootViewController = second;
    [window layoutIfNeeded];
    XCTAssertEqual(second.view.safeAreaInsets.left, physical.right);
    XCTAssertEqual(second.view.safeAreaInsets.right, physical.left);
    second.additionalSafeAreaInsets = extra;
    [window layoutIfNeeded];
    XCTAssertEqual(second.view.safeAreaInsets.left, physical.right + extra.left);
    XCTAssertEqual(second.view.safeAreaInsets.right, physical.left + extra.right);
    window.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;
    [window layoutIfNeeded];
    XCTAssertTrue(UIEdgeInsetsEqualToEdgeInsets(second.additionalSafeAreaInsets, extra));
    XCTAssertEqual(second.view.safeAreaInsets.left, physical.left + extra.left);
    XCTAssertEqual(second.view.safeAreaInsets.right, physical.right + extra.right);
    window.hidden = YES;
}

- (void)testNavigationTableContentStaysInsidePhysicalSafeArea {
    UIWindowScene *scene = (id)UIApplication.sharedApplication.connectedScenes.anyObject;
    XCTSkipUnless([scene isKindOfClass:UIWindowScene.class], @"no window scene");
    UIWindow *window = [[UIWindow alloc] initWithWindowScene:scene];
    UITableViewController *table =
        [[AWERTLRowsController alloc] initWithStyle:UITableViewStylePlain];
    table.title = @"List";
    UINavigationController *navigation =
        [[UINavigationController alloc] initWithRootViewController:table];
    window.rootViewController = navigation;
    AWERTLManager.sharedInstance.enableRTL = YES;
    window.hidden = NO;
    [window layoutIfNeeded];
    [table.tableView reloadData];
    [window layoutIfNeeded];
    UIEdgeInsets physical = window.safeAreaInsets;
    CGFloat width = CGRectGetWidth(window.bounds);
    // window.layer 自身带整窗反射，换算到它的坐标后再镜像成物理屏幕位置。
    CGRect (^physicalRect)(UIView *) = ^CGRect(UIView *view) {
        CGRect r = [view.layer convertRect:view.layer.bounds toLayer:window.layer];
        return CGRectMake(width - CGRectGetMaxX(r), r.origin.y, r.size.width, r.size.height);
    };
    UITableViewCell *cell = table.tableView.visibleCells.firstObject;
    XCTAssertNotNil(cell);
    CGRect content = physicalRect(cell.contentView);
    XCTAssertGreaterThanOrEqual(
        CGRectGetMinX(content), physical.left - 0.5, @"content enters left unsafe area");
    XCTAssertLessThanOrEqual(
        CGRectGetMaxX(content), width - physical.right + 0.5, @"content enters right unsafe area");
    CGRect bar = physicalRect(navigation.navigationBar);
    __block void (^check)(UIView *);
    check = ^(UIView *view) {
        for (UIView *item in view.subviews) {
            if ([item isKindOfClass:UILabel.class] || [item isKindOfClass:UIButton.class]) {
                CGRect r = physicalRect(item);
                if (CGRectGetWidth(r) < 1 || item.hidden) {
                    continue;
                }
                XCTAssertLessThanOrEqual(CGRectGetMaxX(r), width - physical.right + 0.5,
                    @"bar item %@ enters right unsafe area", item);
            }
            check(item);
        }
    };
    check(navigation.navigationBar);
    CGRect label = physicalRect(cell.textLabel);
    XCTAssertLessThanOrEqual(CGRectGetMaxX(label), width - physical.right + 0.5);
    AWERTLManager.sharedInstance.enableRTL = NO;
    window.hidden = YES;
}

- (void)testLayoutMarginsFollowCompensatedSafeArea {
    UIWindowScene *scene = (id)UIApplication.sharedApplication.connectedScenes.anyObject;
    XCTSkipUnless([scene isKindOfClass:UIWindowScene.class], @"no window scene");
    UIWindow *window = [[UIWindow alloc] initWithWindowScene:scene];
    UIViewController *first = [UIViewController new];
    UIViewController *page = [UIViewController new];
    UINavigationController *navigation =
        [[UINavigationController alloc] initWithRootViewController:first];
    window.rootViewController = navigation;
    AWERTLManager.sharedInstance.enableRTL = YES;
    window.hidden = NO;
    [navigation pushViewController:page animated:NO];
    UIView *root = page.view;
    UIView *label = [UIView new];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:label];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:root.layoutMarginsGuide.leadingAnchor],
        [label.topAnchor constraintEqualToAnchor:root.layoutMarginsGuide.topAnchor],
        [label.widthAnchor constraintEqualToConstant:50],
        [label.heightAnchor constraintEqualToConstant:20],
    ]];
    [window layoutIfNeeded];
    UIEdgeInsets physical = window.safeAreaInsets;
    XCTAssertGreaterThanOrEqual(
        root.layoutMargins.left, physical.right, @"leading margin must clear the physical bar");
    XCTAssertGreaterThanOrEqual(CGRectGetMinX(label.frame), physical.right);
    AWERTLManager.sharedInstance.enableRTL = NO;
    window.hidden = YES;
}

- (void)testBarsLayOutNativelyWhileContainerStaysPhysical {
    for (NSNumber *asymmetric in @[@YES, @NO]) {
        AWERTLInsetWindow *window = [self asymmetricWindow];
        if (!asymmetric.boolValue) {
            window.testInsets = UIEdgeInsetsMake(10, 20, 20, 20);
        }
        UIViewController *page = [UIViewController new];
        UINavigationController *navigation =
            [[UINavigationController alloc] initWithRootViewController:page];
        UITabBarController *tabs = [UITabBarController new];
        tabs.viewControllers = @[navigation];
        window.rootViewController = tabs;
        AWERTLManager.sharedInstance.enableRTL = YES;
        window.hidden = NO;
        [window layoutIfNeeded];
        AWERTLViewType expected =
            asymmetric.boolValue ? AWERTLViewTypeNormalWithAllDescendants : AWERTLViewTypeFlip;
        XCTAssertEqual(navigation.navigationBar.awertl_calculatedViewType, expected);
        XCTAssertEqual(tabs.tabBar.awertl_calculatedViewType, expected);
        if (asymmetric.boolValue) {
            XCTAssertEqual(navigation.navigationBar.semanticContentAttribute,
                UISemanticContentAttributeForceRightToLeft);
            // 栏之外的内容页仍按镜像布局，不受栏的原生方向影响。
            XCTAssertEqual(page.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
        }
        AWERTLManager.sharedInstance.enableRTL = NO;
        [window layoutIfNeeded];
        XCTAssertEqual(navigation.navigationBar.semanticContentAttribute,
            UISemanticContentAttributeUnspecified);
        window.hidden = YES;
    }
}

- (void)testVisibleSceneWindow {
    UIWindowScene *scene = (id)UIApplication.sharedApplication.connectedScenes.anyObject;
    XCTSkipUnless([scene isKindOfClass:UIWindowScene.class], @"no window scene");
    UIWindow *previous = scene.keyWindow;
    [AWERTLManager sharedInstance].enableRTL = YES;
    UIWindow *w = [[UIWindow alloc] initWithWindowScene:scene];
    w.rootViewController = [UIViewController new];
    UILabel *label = [UILabel new];
    [w.rootViewController.view addSubview:label];
    [w makeKeyAndVisible];
    [w layoutIfNeeded];
    XCTAssertEqual(w.layer.awertl_basicTransform.a, -1, @"visible window");
    XCTAssertEqual(w.layer.transform.m11 * label.layer.transform.m11, 1, @"label not mirrored");
    [AWERTLManager sharedInstance].enableRTL = NO;
    [AWERTLManager sharedInstance].enableRTL = YES;
    XCTAssertEqual(w.layer.awertl_basicTransform.a, -1, @"visible window after toggle");
    [w awertl_renewLayerTransformForceRecursively:YES];
    XCTAssertEqual(w.layer.awertl_basicTransform.a, -1, @"manual refresh");
    w.hidden = YES;
    [previous makeKeyWindow];
}

- (void)testArchivedLabel {
    UILabel *v = [UILabel new];
    v.textAlignment = NSTextAlignmentCenter;
    NSData *data = [NSKeyedArchiver archivedDataWithRootObject:v requiringSecureCoding:NO
                                                         error:nil];
    NSKeyedUnarchiver *decoder = [[NSKeyedUnarchiver alloc] initForReadingFromData:data error:nil];
    decoder.requiresSecureCoding = NO;
    UILabel *result = [decoder decodeObjectForKey:NSKeyedArchiveRootObjectKey];
    [decoder finishDecoding];
    XCTAssertNotNil(result);
    XCTAssertEqual(result.textAlignment, NSTextAlignmentCenter);
}

- (void)testReloadMayRegisterAnotherKey {
    NSObject *obj = [NSObject new];
    __weak NSObject *weakObj = obj;
    __block BOOL duringReload = NO;
    [obj awertl_addReloadBlockForKey:@"one" andExecuteIt:^{
        if (duringReload) {
            [weakObj awertl_addReloadBlockForKey:@"two" andExecuteIt:^{
            }];
        }
    }];
    [obj awertl_addReloadBlockForKey:@"three" andExecuteIt:^{
    }];
    duringReload = YES;
    XCTAssertNoThrow([obj awertl_performReload]);
}

- (void)testExplicitImageNormal {
    [AWERTLManager sharedInstance].flipImageNames = @[@"arrow"];
    UIImage *arrow = [UIImage new];
    arrow.awertl_imageName = @"arrow";
    UIImageView *v = [UIImageView new];
    v.awertl_viewType = AWERTLViewTypeNormal;
    v.image = arrow;
    XCTAssertEqual(v.awertl_viewType, AWERTLViewTypeNormal);
    v.image = nil;
    XCTAssertEqual(v.awertl_viewType, AWERTLViewTypeNormal);
}

- (void)testInsetsToggle {
    UITextView *v = [UITextView new];
    v.textContainerInset = UIEdgeInsetsMake(1, 2, 3, 4);
    [AWERTLManager sharedInstance].enableRTL = YES;
    XCTAssertEqual(v.textContainerInset.left, 4);
    v.textContainerInset = UIEdgeInsetsMake(1, 2, 3, 4);
    [AWERTLManager sharedInstance].enableRTL = NO;
    XCTAssertEqual(v.textContainerInset.left, 2);
}

- (void)testScaleYAndReuse {
    [AWERTLManager sharedInstance].enableRTL = YES;
    CALayer *layer = [CALayer layer];
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform.scale.y"];
    a.toValue = @2;
    a.duration = 200;
    [layer addAnimation:a forKey:@"y"];
    CABasicAnimation *stored = (id)[layer animationForKey:@"y"];
    XCTAssertNil(stored.fromValue);
    XCTAssertEqualObjects(stored.toValue, @2);
    XCTAssertEqualObjects(a.toValue, @2);
    a.keyPath = @"transform.scale.x";
    a.toValue = @2;
    [layer addAnimation:a forKey:@"first"];
    [layer addAnimation:a forKey:@"second"];
    XCTAssertEqualObjects([(CABasicAnimation *)[layer animationForKey:@"second"] toValue], @-2);
}

- (void)test3DTransform {
    [AWERTLManager sharedInstance].enableRTL = YES;
    UIView *v = [UIView new];
    [[AWERTLManager sharedInstance] registerUIElement:v];
    v.awertl_viewType = AWERTLViewTypeFlip;
    CATransform3D t = CATransform3DMakeRotation(0.3, 0, 1, 0);
    t.m34 = -0.002;
    v.layer.transform = t;
    [AWERTLManager sharedInstance].enableRTL = NO;
    XCTAssertEqualWithAccuracy(v.layer.transform.m34, -0.002, 0.000001);
    XCTAssertEqualWithAccuracy(v.layer.transform.m13, t.m13, 0.000001);
}

- (void)testSemanticChange {
    AWERTLManager *manager = AWERTLManager.sharedInstance;
    manager.enableRTL = YES;
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    UILabel *old = [UILabel new];
    [window addSubview:old];
    for (NSNumber *enabled in @[@NO, @YES, @NO]) {
        manager.enableRTL = enabled.boolValue;
        UILabel *fresh = [UILabel new];
        [window addSubview:fresh];
        UISemanticContentAttribute expected = enabled.boolValue
                                                  ? UISemanticContentAttributeForceRightToLeft
                                                  : UISemanticContentAttributeUnspecified;
        XCTAssertEqual(old.semanticContentAttribute, expected);
        XCTAssertEqual(fresh.semanticContentAttribute, expected);
    }
}

- (void)testJustified {
    [AWERTLManager sharedInstance].enableRTL = YES;
    UILabel *v = [UILabel new];
    v.textAlignment = NSTextAlignmentJustified;
    XCTAssertEqual(v.textAlignment, NSTextAlignmentJustified);
}

- (void)testSceneWindow {
    UIWindowScene *scene = (id)UIApplication.sharedApplication.connectedScenes.anyObject;
    XCTSkipUnless([scene isKindOfClass:UIWindowScene.class], @"no window scene");
    [AWERTLManager sharedInstance].enableRTL = YES;
    UIWindow *window = [[UIWindow alloc] initWithWindowScene:scene];
    [window addSubview:[UIView new]];
    XCTAssertEqual(window.layer.awertl_basicTransform.a, -1);
    [AWERTLManager sharedInstance].enableRTL = NO;
    XCTAssertEqual(window.layer.awertl_basicTransform.a, 1);
    [AWERTLManager sharedInstance].enableRTL = YES;
    XCTAssertEqual(window.layer.awertl_basicTransform.a, -1);
}

- (void)setUp {
    [super setUp];
    // 每个用例都从 LTR 开始，避免单例状态影响后续断言。
    [AWERTLManager sharedInstance].delegate = nil;
    [AWERTLManager sharedInstance].enableRTL = NO;
    [AWERTLManager sharedInstance].flipImageNames = @[];
}

- (void)tearDown {
    [AWERTLManager sharedInstance].delegate = nil;
    [AWERTLManager sharedInstance].enableRTL = NO;
    [super tearDown];
}

- (void)testReloadBlockOnNonViewObjectFollowsDirectionChanges {
    // 刷新注册覆盖所有 NSObject，不能依赖加入视图层级的时机。
    NSObject *object = [NSObject new];
    __block NSUInteger reloadCount = 0;
    [object awertl_addReloadBlockForKey:@"direction" andExecuteIt:^{
        reloadCount++;
    }];
    XCTAssertEqual(reloadCount, 1u);
    [AWERTLManager sharedInstance].enableRTL = YES;
    XCTAssertEqual(reloadCount, 2u);
}

- (void)testDetachedViewReloadsAfterDirectionChanges {
    // 尚未挂载到窗口的视图也要收到语言切换后的刷新。
    UIView *view = [UIView new];
    __block NSUInteger reloadCount = 0;
    [view awertl_addReloadBlockForKey:@"direction" andExecuteIt:^{
        reloadCount++;
    }];
    [AWERTLManager sharedInstance].enableRTL = YES;
    XCTAssertEqual(reloadCount, 2u);
}

- (void)testAnimationGroupScalesFollowMirroredLayer {
    // 动画组内的缩放动画应与单独添加的缩放动画采用相同镜像规则。
    CALayer *layer = [CALayer layer];
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    CABasicAnimation *scale = [CABasicAnimation animationWithKeyPath:@"transform.scale.x"];
    scale.fromValue = @1;
    scale.toValue = @2;
    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = @[scale];
    group.duration = 100;
    [layer addAnimation:group forKey:@"scale"];
    CABasicAnimation *installed =
        (id)[(CAAnimationGroup *)[layer animationForKey:@"scale"] animations].firstObject;
    XCTAssertEqualObjects(installed.fromValue, @-1);
    XCTAssertEqualObjects(installed.toValue, @-2);
}

- (void)testRunningScaleAnimationFollowsDirectionChanges {
    // 切换镜像状态时重建已有动画，恢复 LTR 后数值也应还原。
    CALayer *layer = [CALayer layer];
    CABasicAnimation *scale = [CABasicAnimation animationWithKeyPath:@"transform.scale.x"];
    scale.fromValue = @1;
    scale.toValue = @2;
    scale.duration = 100;
    [layer addAnimation:scale forKey:@"scale"];
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    XCTAssertEqualObjects([(CABasicAnimation *)[layer animationForKey:@"scale"] toValue], @-2);
    layer.awertl_basicTransform = CGAffineTransformIdentity;
    XCTAssertEqualObjects([(CABasicAnimation *)[layer animationForKey:@"scale"] toValue], @2);
}

- (void)testRunningAnimationGroupRestoresItsScaleAfterDirectionChanges {
    // 运行中的动画组在 RTL 与 LTR 之间切换时，只改动缩放分量。
    CALayer *layer = [CALayer layer];
    CABasicAnimation *scale = [CABasicAnimation animationWithKeyPath:@"transform.scale.x"];
    scale.fromValue = @1;
    scale.toValue = @2;
    CABasicAnimation *opacity = [CABasicAnimation animationWithKeyPath:@"opacity"];
    opacity.fromValue = @0;
    opacity.toValue = @1;
    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = @[scale, opacity];
    group.duration = 100;
    [layer addAnimation:group forKey:@"group"];
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    CAAnimationGroup *mirrored = (id)[layer animationForKey:@"group"];
    XCTAssertEqualObjects([(CABasicAnimation *)mirrored.animations[0] toValue], @-2);
    XCTAssertEqualObjects([(CABasicAnimation *)mirrored.animations[1] toValue], @1);
    layer.awertl_basicTransform = CGAffineTransformMakeScale(-1, 1);
    XCTAssertEqualObjects([(CABasicAnimation *)[(CAAnimationGroup *)[layer animationForKey:@"group"]
                              animations][0] toValue],
        @-2);
    layer.awertl_basicTransform = CGAffineTransformIdentity;
    XCTAssertEqualObjects([(CABasicAnimation *)[(CAAnimationGroup *)[layer animationForKey:@"group"]
                              animations][0] toValue],
        @2);
}

- (void)testTextContainerInsetsMirrorInRTL {
    // 不对称的左右边距在 RTL 下交换，上下边距保持原值。
    UITextView *view = [UITextView new];
    [AWERTLManager sharedInstance].enableRTL = YES;
    view.textContainerInset = UIEdgeInsetsMake(1, 2, 3, 4);
    XCTAssertTrue(
        UIEdgeInsetsEqualToEdgeInsets(view.textContainerInset, UIEdgeInsetsMake(1, 4, 3, 2)));
}

- (void)testFirstStrongIsolateWrapsTextAndEmptyStrings {
    // FSI/PDI 应严格包裹原始文本，不修改其内容。
    XCTAssertEqualObjects([@"مرحبا 123" awertl_FSIString], @"\u2068مرحبا 123\u2069");
    XCTAssertEqualObjects([@"" awertl_FSIString], @"\u2068\u2069");
}

- (void)testLegacyImageNamesStillControlImageFlipping {
    // 原有名单 API 继续影响 UIImageView 的自动翻转策略。
    [AWERTLManager sharedInstance].flipImageNames = @[@"arrow"];
    UIImage *image = [UIImage new];
    image.awertl_imageName = @"arrow";
    UIImageView *view = [UIImageView new];
    view.image = image;
    XCTAssertEqual(view.awertl_viewType, AWERTLViewTypeFlip);
    XCTAssertEqual(view.awerl_origin_image, image);
    view.image = nil;
    XCTAssertNil(view.awerl_origin_image);
}

- (void)testImageDelegateOverridesNamesAndFallsBackWhenReleased {
    // 代理的 NO 同样是有效决策；代理释放后恢复使用原有名单。
    AWERTLManager *manager = [AWERTLManager sharedInstance];
    manager.flipImageNames = @[@"arrow"];
    @autoreleasepool {
        AWERTLTestImageDelegate *delegate = [AWERTLTestImageDelegate new];
        manager.delegate = delegate;
        delegate.shouldFlip = YES;
        XCTAssertTrue([manager shouldFlipImageWithName:@"arrow"]);
        delegate.shouldFlip = NO;
        XCTAssertFalse([manager shouldFlipImageWithName:@"arrow"]);
        XCTAssertFalse([manager shouldFlipImageWithName:@"other"]);
    }
    XCTAssertNil(manager.delegate);
    XCTAssertTrue([manager shouldFlipImageWithName:@"arrow"]);
}

- (void)testReplacingImageDelegateChecksCurrentSelectorSupport {
    // 更换为不支持协议方法的对象后不能复用上一个代理的能力缓存。
    AWERTLManager *manager = [AWERTLManager sharedInstance];
    AWERTLTestImageDelegate *delegate = [AWERTLTestImageDelegate new];
    delegate.shouldFlip = YES;
    manager.delegate = delegate;
    XCTAssertTrue([manager shouldFlipImageWithName:@"arrow"]);
    NSObject *replacement = [NSObject new];
    manager.delegate = (id)replacement;
    XCTAssertFalse([manager shouldFlipImageWithName:@"arrow"]);
}

- (void)testForcedFlipBypassesParentTransformCancellation {
    // 父子同为翻转视图时，显式强制开关仍使子视图图层镜像。
    [AWERTLManager sharedInstance].enableRTL = YES;
    UIView *parent = [UIView new];
    // 本用例不创建窗口，显式注册离屏根视图以验证方向切换后的刷新。
    [[AWERTLManager sharedInstance] registerUIElement:parent];
    parent.awertl_viewType = AWERTLViewTypeFlip;
    UIView *child = [UIView new];
    child.awertl_viewType = AWERTLViewTypeFlip;
    [parent addSubview:child];
    XCTAssertTrue(CGAffineTransformIsIdentity(child.layer.awertl_basicTransform));
    child.lm_awt_forceFlip_no_calculate = YES;
    [child awertl_renewLayerTransformForceRecursively:NO];
    XCTAssertEqual(child.layer.awertl_basicTransform.a, -1);
    [AWERTLManager sharedInstance].enableRTL = NO;
    XCTAssertTrue(CGAffineTransformIsIdentity(child.layer.awertl_basicTransform));
}

- (void)testDuplicateRegistrationOnlyReloadsOnce {
    // 手动注册与刷新块注册重叠时，每次方向切换只执行一次刷新。
    UIView *view = [UIView new];
    __block NSUInteger reloadCount = 0;
    [view awertl_addReloadBlockForKey:@"direction" andExecuteIt:^{
        reloadCount++;
    }];
    [[AWERTLManager sharedInstance] registerUIElement:view];
    [[AWERTLManager sharedInstance] registerUIElement:view];
    [AWERTLManager sharedInstance].enableRTL = YES;
    XCTAssertEqual(reloadCount, 2u);
}

- (void)testRegistrationDoesNotRetainReloadObjects {
    // 管理器弱引用注册对象，不延长业务对象的生命周期。
    __weak NSObject *weakObject;
    @autoreleasepool {
        NSObject *object = [NSObject new];
        weakObject = object;
        [object awertl_addReloadBlockForKey:@"direction" andExecuteIt:^{
        }];
    }
    XCTAssertNil(weakObject);
    [AWERTLManager sharedInstance].enableRTL = YES;
}

- (void)testNavigationAndCollectionViewsUseLeftToRightSemantics {
    // 镜像由 AWERTL 处理，导航手势和集合布局保持系统 LTR 语义。
    [AWERTLManager sharedInstance].enableRTL = YES;
    UINavigationController *navigation = [UINavigationController new];
    [navigation loadViewIfNeeded];
    XCTAssertEqual(
        navigation.view.semanticContentAttribute, UISemanticContentAttributeForceLeftToRight);
    UICollectionView *collection =
        [[UICollectionView alloc] initWithFrame:CGRectZero
                           collectionViewLayout:[UICollectionViewFlowLayout new]];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    [window addSubview:collection];
    XCTAssertEqual(collection.semanticContentAttribute, UISemanticContentAttributeForceLeftToRight);
}

- (void)testPlainViewsFollowDirectionChangesWithoutReloadBlocks {
    // 普通视图没有刷新块时，原有的窗口注册路径仍需保持有效。
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    UIView *view = [UIView new];
    [window addSubview:view];
    [AWERTLManager sharedInstance].enableRTL = YES;
    XCTAssertEqual(window.layer.awertl_basicTransform.a, -1);
    [AWERTLManager sharedInstance].enableRTL = NO;
    XCTAssertTrue(CGAffineTransformIsIdentity(window.layer.awertl_basicTransform));
}

@end

#import <XCTest/XCTest.h>
#import <AWERTL/AWERTLManager.h>
#import <AWERTL/UIView+AWERTL.h>

@interface AWERTLDuoComparisonWindow : UIWindow
@property (nonatomic) BOOL asymmetric;
@end

@implementation AWERTLDuoComparisonWindow

- (UIEdgeInsets)safeAreaInsets {
    return self.asymmetric ? UIEdgeInsetsMake(0, 0, 34, 84) : UIEdgeInsetsMake(0, 0, 34, 0);
}

@end

@interface AWERTLDuoComparison : XCTestCase
@end

@implementation AWERTLDuoComparison

- (CGFloat)screenX:(UIView *)marker {
    // 转成窗口图层坐标后补上窗口自己的镜像；无宿主场景的测试窗口也能得到物理位置。
    UIWindow *window = marker.window;
    XCTAssertNotNil(window);
    CGRect rect = [marker.layer convertRect:marker.bounds toLayer:window.layer];
    CGFloat x = CGRectGetMidX(rect);
    return window.layer.transform.m11 < 0 ? CGRectGetWidth(window.bounds) - x : x;
}

- (NSArray<NSNumber *> *)captureAsymmetric:(BOOL)asymmetric explicitInherit:(BOOL)explicitInherit {
    AWERTLManager.sharedInstance.enableRTL = NO;
    AWERTLDuoComparisonWindow *window = [[AWERTLDuoComparisonWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 600)];
    window.asymmetric = asymmetric;
    UIViewController *page = [UIViewController new];
    if (explicitInherit) {
        page.view.awertl_viewType = AWERTLViewTypeInherit;
    }
    UIView *pageItem = [[UIView alloc] initWithFrame:CGRectMake(50, 100, 20, 20)];
    [page.view addSubview:pageItem];
    UINavigationController *inner = [[UINavigationController alloc] initWithRootViewController:page];
    inner.navigationBarHidden = YES;
    UITabBarController *tabs = ({
        UITabBarController *controller = [UITabBarController new];
        controller.viewControllers = @[inner];
        controller.tabBar.hidden = YES;
        controller;
    });
    UIView *customBar = [[UIView alloc] initWithFrame:CGRectMake(0, 480, 400, 60)];
    UIView *barItem = [[UIView alloc] initWithFrame:CGRectMake(50, 0, 20, 20)];
    [customBar addSubview:barItem];
    // 同时验证自定义底栏的方向约束：仅切换 AWERTL，约束和图层不能各翻一次。
    UIView *leadingItem = [UIView new];
    leadingItem.translatesAutoresizingMaskIntoConstraints = NO;
    [customBar addSubview:leadingItem];
    [NSLayoutConstraint activateConstraints:@[
        [leadingItem.leadingAnchor constraintEqualToAnchor:customBar.leadingAnchor constant:50],
        [leadingItem.topAnchor constraintEqualToAnchor:customBar.topAnchor],
        [leadingItem.widthAnchor constraintEqualToConstant:20],
        [leadingItem.heightAnchor constraintEqualToConstant:20],
    ]];
    [tabs.view addSubview:customBar];
    UINavigationController *outer = [[UINavigationController alloc] initWithRootViewController:tabs];
    outer.navigationBarHidden = YES;
    window.rootViewController = outer;
    window.hidden = NO;
    NSMutableArray<NSNumber *> *positions = [NSMutableArray array];
    for (NSNumber *rtl in @[@NO, @YES, @NO]) {
        AWERTLManager.sharedInstance.enableRTL = rtl.boolValue;
        [window layoutIfNeeded];
        CGFloat pageX = [self screenX:pageItem];
        CGFloat barX = [self screenX:barItem];
        XCTAssertEqualWithAccuracy([self screenX:leadingItem], barX, 0.5);
        [positions addObjectsFromArray:@[@(pageX), @(barX)]];
        NSLog(@"DUO_COMPARE asym=%d explicit=%d enabled=%d window=%.0f root=%lu tab=%lu inner=%lu page=%lu pageX=%.0f barX=%.0f",
            asymmetric, explicitInherit, rtl.boolValue, window.layer.transform.m11,
            (unsigned long)outer.view.awertl_calculatedViewType, (unsigned long)tabs.view.awertl_calculatedViewType,
            (unsigned long)inner.view.awertl_calculatedViewType, (unsigned long)page.view.awertl_calculatedViewType,
            pageX, barX);
    }
    window.hidden = YES;
    return positions;
}

- (void)testAsymmetricWithHiddenSystemBars {
    // 使用与主工程一致的三层容器，同步比较内容与自定义底栏的屏幕位置。
    XCTAssertEqualObjects([self captureAsymmetric:YES explicitInherit:NO], (@[@60, @60, @340, @340, @60, @60]));
}

- (void)testAsymmetricWithExplicitInheritedPage {
    // 显式 Inherit 与默认 Auto 在 v1.2.0 都应继承窗口的镜像方向。
    XCTAssertEqualObjects([self captureAsymmetric:YES explicitInherit:YES], (@[@60, @60, @340, @340, @60, @60]));
}

- (void)testSymmetricControl {
    // 对称安全区作为对照，排除开关及测试容器本身的干扰。
    XCTAssertEqualObjects([self captureAsymmetric:NO explicitInherit:YES], (@[@60, @60, @340, @340, @60, @60]));
}

- (void)testDisabledSemanticsWithRTLLayoutBaseline {
    if (@available(iOS 17.0, *)) {
        // 模拟阿语启动时系统给出的 RTL 布局基准，观察关闭 AWERTL 后是否保留该方向。
        AWERTLDuoComparisonWindow *window = [[AWERTLDuoComparisonWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 600)];
        window.traitOverrides.layoutDirection = UITraitEnvironmentLayoutDirectionRightToLeft;
        UIViewController *page = [UIViewController new];
        window.rootViewController = page;
        window.hidden = NO;
        AWERTLManager.sharedInstance.enableRTL = YES;
        [window updateTraitsIfNeeded];
        [window layoutIfNeeded];
        UIUserInterfaceLayoutDirection enabledDirection = page.view.effectiveUserInterfaceLayoutDirection;
        AWERTLManager.sharedInstance.enableRTL = NO;
        [window updateTraitsIfNeeded];
        [window layoutIfNeeded];
        NSLog(@"DUO_BASELINE enabledDirection=%ld disabledDirection=%ld finalSemantic=%ld finalWindow=%.0f",
            (long)enabledDirection, (long)page.view.effectiveUserInterfaceLayoutDirection,
            (long)page.view.semanticContentAttribute, window.layer.transform.m11);
        XCTAssertEqual(enabledDirection, UIUserInterfaceLayoutDirectionLeftToRight);
        XCTAssertEqual(page.view.semanticContentAttribute, UISemanticContentAttributeUnspecified);
        XCTAssertEqual(page.view.effectiveUserInterfaceLayoutDirection, UIUserInterfaceLayoutDirectionRightToLeft);
        window.hidden = YES;
    }
}

- (void)testTargetDirectionRoundTripFromNativeRTL {
    if (@available(iOS 17.0, *)) {
        AWERTLManager *manager = AWERTLManager.sharedInstance;
        manager.enableRTL = NO;
        AWERTLDuoComparisonWindow *window = [[AWERTLDuoComparisonWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 600)];
        window.asymmetric = YES;
        // 模拟从 RTL 启动的窗口，同时验证退出显式模式时能归还接入方原有的 trait。
        window.traitOverrides.layoutDirection = UITraitEnvironmentLayoutDirectionRightToLeft;
        UIViewController *page = [UIViewController new];
        UITabBarController *tabs = [UITabBarController new];
        tabs.viewControllers = @[page];
        if (@available(iOS 18.0, *)) {
            [tabs setTabBarHidden:YES animated:NO];
        } else {
            tabs.tabBar.hidden = YES;
        }
        window.rootViewController = tabs;
        window.hidden = NO;
        UIView *marker = [UIView new];
        marker.translatesAutoresizingMaskIntoConstraints = NO;
        [tabs.view addSubview:marker];
        [NSLayoutConstraint activateConstraints:@[
            [marker.leadingAnchor constraintEqualToAnchor:tabs.view.leadingAnchor constant:50],
            [marker.topAnchor constraintEqualToAnchor:tabs.view.topAnchor],
            [marker.widthAnchor constraintEqualToConstant:20],
            [marker.heightAnchor constraintEqualToConstant:20],
        ]];
        UIView *explicitRTL = [UIView new];
        explicitRTL.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
        [page.view addSubview:explicitRTL];
        @try {
            for (NSNumber *requested in @[@(AWERTLLayoutDirectionLeftToRight),
                     @(AWERTLLayoutDirectionRightToLeft),
                     @(AWERTLLayoutDirectionLeftToRight)]) {
                manager.targetLayoutDirection = requested.integerValue;
                BOOL rtl = requested.integerValue == AWERTLLayoutDirectionRightToLeft;
                XCTAssertEqual(manager.enableRTL, rtl);
                XCTAssertEqual(window.traitCollection.layoutDirection, rtl
                                                                           ? UITraitEnvironmentLayoutDirectionRightToLeft
                                                                           : UITraitEnvironmentLayoutDirectionLeftToRight);
                XCTAssertEqual(explicitRTL.effectiveUserInterfaceLayoutDirection, UIUserInterfaceLayoutDirectionRightToLeft);
                XCTAssertEqualWithAccuracy([self screenX:marker], rtl ? 340 : 60, 0.5);
            }
            // 目标状态先于窗口创建：新窗口直接得到 LTR，并在退出时移除框架添加的覆盖。
            UIWindow *late = [[UIWindow alloc] initWithFrame:window.bounds];
            XCTAssertEqual(late.traitOverrides.layoutDirection, UITraitEnvironmentLayoutDirectionLeftToRight);
            manager.targetLayoutDirection = AWERTLLayoutDirectionSystem;
            XCTAssertEqual(window.traitOverrides.layoutDirection, UITraitEnvironmentLayoutDirectionRightToLeft);
            XCTAssertFalse([late.traitOverrides containsTrait:UITraitLayoutDirection.class]);
            XCTAssertEqual(marker.effectiveUserInterfaceLayoutDirection, UIUserInterfaceLayoutDirectionRightToLeft);

            manager.targetLayoutDirection = AWERTLLayoutDirectionLeftToRight;
            manager.enableRTL = YES;
            XCTAssertEqual(manager.targetLayoutDirection, AWERTLLayoutDirectionSystem);
            XCTAssertTrue(manager.enableRTL);
            XCTAssertEqual(window.traitOverrides.layoutDirection, UITraitEnvironmentLayoutDirectionRightToLeft);
        } @finally {
            manager.enableRTL = NO;
            window.hidden = YES;
        }
    }
}

- (void)testTargetLTRRestoresNaturalAlignmentWithoutChangingExplicitAlignment {
    UIApplication *application = UIApplication.sharedApplication;
    XCTSkipUnless(application.userInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft,
        @"以阿语启动来验证自然文本对齐");
    AWERTLManager *manager = AWERTLManager.sharedInstance;
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 600)];
    window.rootViewController = [UIViewController new];
    window.hidden = NO;
    UIView *root = window.rootViewController.view;
    UILabel *label = [UILabel new];
    label.textAlignment = NSTextAlignmentNatural;
    UITextField *field = [UITextField new];
    field.textAlignment = NSTextAlignmentNatural;
    UITextView *textView = [UITextView new];
    textView.textAlignment = NSTextAlignmentNatural;
    UILabel *centered = [UILabel new];
    centered.textAlignment = NSTextAlignmentCenter;
    [root addSubview:label];
    [root addSubview:field];
    [root addSubview:textView];
    [root addSubview:centered];
    @try {
        manager.targetLayoutDirection = AWERTLLayoutDirectionLeftToRight;
        // 默认 Natural 的新控件同样在挂载时得到补偿，不依赖 UIAppearance。
        UILabel *late = [UILabel new];
        [root addSubview:late];
        XCTAssertEqual(label.textAlignment, NSTextAlignmentLeft);
        XCTAssertEqual(field.textAlignment, NSTextAlignmentLeft);
        XCTAssertEqual(textView.textAlignment, NSTextAlignmentLeft);
        XCTAssertEqual(late.textAlignment, NSTextAlignmentLeft);
        XCTAssertEqual(centered.textAlignment, NSTextAlignmentCenter);
        field.textAlignment = NSTextAlignmentCenter;
        manager.targetLayoutDirection = AWERTLLayoutDirectionRightToLeft;
        XCTAssertEqual(label.textAlignment, NSTextAlignmentNatural);
        XCTAssertEqual(textView.textAlignment, NSTextAlignmentNatural);
        XCTAssertEqual(late.textAlignment, NSTextAlignmentNatural);
        XCTAssertEqual(field.textAlignment, NSTextAlignmentCenter);
    } @finally {
        manager.enableRTL = NO;
        window.hidden = YES;
    }
}

- (void)testHiddenSystemNavigationAfterMountKeepsContentMirrored {
    // 验证挂载后隐藏系统栏能更新容器，即使开关没有改变。
    AWERTLDuoComparisonWindow *window = [[AWERTLDuoComparisonWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 600)];
    window.asymmetric = YES;
    UIViewController *page = [UIViewController new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:page];
    window.rootViewController = nav;
    window.hidden = NO;
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    XCTAssertEqual(nav.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    nav.navigationBarHidden = YES;
    [nav.view setNeedsLayout];
    [window layoutIfNeeded];
    XCTAssertEqual(nav.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
    XCTAssertEqual(page.view.awertl_calculatedViewType, AWERTLViewTypeFlip);
    nav.navigationBarHidden = NO;
    [nav.view setNeedsLayout];
    [window layoutIfNeeded];
    XCTAssertEqual(nav.view.awertl_calculatedViewType, AWERTLViewTypeNormal);
    XCTAssertEqual(nav.navigationBar.awertl_calculatedViewType, AWERTLViewTypeNormalWithAllDescendants);
    AWERTLManager.sharedInstance.enableRTL = NO;
    window.hidden = YES;
}

- (void)testLegacyExplicitLTRForcesUnspecifiedViewSemantics {
    if (@available(iOS 17.0, *)) {
        XCTSkip(@"iOS 17 及以上通过窗口 trait 覆盖方向");
    }
    AWERTLManager *manager = AWERTLManager.sharedInstance;
    AWERTLDuoComparisonWindow *window =
        [[AWERTLDuoComparisonWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 600)];
    UIViewController *page = [UIViewController new];
    UIView *plain = [UIView new];
    UIView *explicitRTL = [UIView new];
    explicitRTL.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    window.rootViewController = page;
    window.hidden = NO;
    [page.view addSubview:plain];
    [page.view addSubview:explicitRTL];
    @try {
        manager.targetLayoutDirection = AWERTLLayoutDirectionLeftToRight;
        [window layoutIfNeeded];
        XCTAssertEqual(manager.enableRTL, NO);
        XCTAssertEqual(plain.semanticContentAttribute, UISemanticContentAttributeForceLeftToRight);
        XCTAssertEqual(
            explicitRTL.semanticContentAttribute, UISemanticContentAttributeForceRightToLeft);
        manager.targetLayoutDirection = AWERTLLayoutDirectionSystem;
        XCTAssertEqual(plain.semanticContentAttribute, UISemanticContentAttributeUnspecified);
        XCTAssertEqual(
            explicitRTL.semanticContentAttribute, UISemanticContentAttributeForceRightToLeft);
    } @finally {
        manager.enableRTL = NO;
        window.hidden = YES;
    }
}

@end
