@import XCTest;
#import <Masonry/Masonry.h>
#import "AWERTLManager.h"
#import "UIView+AWERTL.h"

@interface MasonryLayoutTests : XCTestCase
@end

@implementation MasonryLayoutTests

- (void)setUp {
    [super setUp];
    AWERTLManager.sharedInstance.enableRTL = NO;
}

- (void)tearDown {
    AWERTLManager.sharedInstance.enableRTL = NO;
    [super tearDown];
}

// Reverse the choice of physical/directional edges to exercise both reference paths.
- (void)checkSiblingChainWithDirectionalStart:(BOOL)directionalStart {
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 160)];
    UIView *screen = [[UIView alloc] initWithFrame:window.bounds];
    screen.awertl_viewType = AWERTLViewTypeNormal;
    [window addSubview:screen];
    UIView *container = [[UIView alloc] initWithFrame:screen.bounds];
    container.awertl_viewType = AWERTLViewTypeFlip;
    [screen addSubview:container];
    UIImageView *icon = [UIImageView new];
    UILabel *title = [UILabel new];
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:@"Go" forState:UIControlStateNormal];
    for (UIView *view in @[icon, title, button]) [container addSubview:view];
    [icon mas_makeConstraints:^(MASConstraintMaker *make) {
        if (directionalStart) make.leading.equalTo(container.mas_leading).offset(16);
        else make.left.equalTo(container.mas_left).offset(16);
        make.top.equalTo(container).offset(8);
        make.width.height.mas_equalTo(24);
    }];
    [title mas_makeConstraints:^(MASConstraintMaker *make) {
        if (directionalStart) make.left.equalTo(icon.mas_right).offset(8);
        else make.leading.equalTo(icon.mas_trailing).offset(8);
        make.top.height.equalTo(icon);
        make.width.mas_equalTo(80);
    }];
    [button mas_makeConstraints:^(MASConstraintMaker *make) {
        if (directionalStart) make.leading.equalTo(title.mas_trailing).offset(16);
        else make.left.equalTo(title.mas_right).offset(16);
        make.top.height.equalTo(title);
        make.width.mas_equalTo(40);
    }];
    [window layoutIfNeeded];
    NSArray<NSValue *> *originalFrames = @[[NSValue valueWithCGRect:icon.frame],
        [NSValue valueWithCGRect:title.frame], [NSValue valueWithCGRect:button.frame]];
    NSMutableArray<NSValue *> *originalDisplayed = [NSMutableArray array];
    for (UIView *view in @[icon, title, button]) {
        [originalDisplayed addObject:[NSValue valueWithCGRect:[view convertRect:view.bounds toView:screen]]];
    }

    for (NSNumber *enabled in @[@YES, @NO, @YES]) {
        AWERTLManager.sharedInstance.enableRTL = enabled.boolValue;
        [window layoutIfNeeded];
        NSArray<UIView *> *views = @[icon, title, button];
        for (NSUInteger index = 0; index < views.count; index++) {
            UIView *view = views[index];
            if (!enabled.boolValue) {
                XCTAssertTrue(CGRectEqualToRect(view.frame, originalFrames[index].CGRectValue));
                XCTAssertTrue(CGRectEqualToRect([view convertRect:view.bounds toView:screen], originalDisplayed[index].CGRectValue));
                XCTAssertTrue(CATransform3DIsIdentity(view.layer.transform));
                continue;
            }
            CGFloat logicalX[] = {16, 48, 144};
            CGFloat displayedX[] = {280, 192, 136};
            XCTAssertEqualWithAccuracy(CGRectGetMinX(view.frame), logicalX[index], 0.01);
            XCTAssertEqualWithAccuracy(CGRectGetMinX([view convertRect:view.bounds toView:screen]), displayedX[index], 0.01);
            XCTAssertFalse(view.hasAmbiguousLayout);
        }
        if (enabled.boolValue) {
            // Labels/images cancel their parent's reflection; a normal button follows it.
            XCTAssertEqualWithAccuracy(icon.layer.transform.m11 * container.layer.transform.m11, 1, 0.01);
            XCTAssertEqualWithAccuracy(title.layer.transform.m11 * container.layer.transform.m11, 1, 0.01);
        } else {
            XCTAssertTrue(CATransform3DIsIdentity(container.layer.transform));
            XCTAssertTrue(CATransform3DIsIdentity(screen.layer.transform));
            XCTAssertTrue(CATransform3DIsIdentity(window.layer.transform));
        }
    }
}

- (void)testPhysicalStartWithDirectionalSiblingReference {
    [self checkSiblingChainWithDirectionalStart:NO];
}

- (void)testDirectionalStartWithPhysicalSiblingReference {
    [self checkSiblingChainWithDirectionalStart:YES];
}

- (void)testNestedImageReferencesLabelOutsideItsContainer {
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 160)];
    UIView *screen = [[UIView alloc] initWithFrame:window.bounds];
    screen.awertl_viewType = AWERTLViewTypeNormal;
    [window addSubview:screen];
    UIView *container = [[UIView alloc] initWithFrame:screen.bounds];
    container.awertl_viewType = AWERTLViewTypeFlip;
    [screen addSubview:container];
    UILabel *label = [UILabel new];
    UIView *nested = [[UIView alloc] initWithFrame:CGRectMake(80, 0, 180, 100)];
    UIImageView *image = [UIImageView new];
    [container addSubview:label];
    [container addSubview:nested];
    [nested addSubview:image];
    [label mas_makeConstraints:^(MASConstraintMaker *make) {
        make.left.equalTo(container).offset(16);
        make.top.equalTo(container).offset(8);
        make.width.mas_equalTo(60);
        make.height.mas_equalTo(24);
    }];
    [image mas_makeConstraints:^(MASConstraintMaker *make) {
        make.leading.equalTo(label.mas_trailing).offset(20);
        make.top.height.equalTo(label);
        make.width.mas_equalTo(40);
    }];
    // 用最终偏移量记录未适配时的显示位置，后续更新和方向切换后应恢复到此状态。
    [window layoutIfNeeded];
    CGRect originalFrame = image.frame;
    CGRect originalDisplayed = [image convertRect:image.bounds toView:screen];
    [image mas_updateConstraints:^(MASConstraintMaker *make) {
        make.leading.equalTo(label.mas_trailing).offset(8);
    }];
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(CGRectGetMinX(image.frame), 4, 0.01);
    XCTAssertEqualWithAccuracy(CGRectGetMinX([image convertRect:image.bounds toView:screen]), 196, 0.01);
    XCTAssertEqualWithAccuracy(CGRectGetMinX([label convertRect:label.bounds toView:screen]), 244, 0.01);
    [image mas_updateConstraints:^(MASConstraintMaker *make) {
        make.leading.equalTo(label.mas_trailing).offset(20);
    }];
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(CGRectGetMinX([image convertRect:image.bounds toView:screen]), 184, 0.01);
    AWERTLManager.sharedInstance.enableRTL = NO;
    [window layoutIfNeeded];
    XCTAssertTrue(CGRectEqualToRect(image.frame, originalFrame));
    XCTAssertTrue(CGRectEqualToRect([image convertRect:image.bounds toView:screen], originalDisplayed));
    for (UIView *view in @[image, label, nested, container, screen, window]) {
        XCTAssertTrue(CATransform3DIsIdentity(view.layer.transform));
    }
    AWERTLManager.sharedInstance.enableRTL = YES;
    [window layoutIfNeeded];
    XCTAssertEqualWithAccuracy(CGRectGetMinX([image convertRect:image.bounds toView:screen]), 184, 0.01);
}

- (void)testPhysicalToDirectionalConstraintIsRejectedByUIKitAndMasonry {
    UIView *container = [UIView new];
    UIView *view = [UIView new];
    [container addSubview:view];
    XCTAssertThrowsSpecificNamed([NSLayoutConstraint constraintWithItem:view attribute:NSLayoutAttributeLeft
        relatedBy:NSLayoutRelationEqual toItem:container attribute:NSLayoutAttributeLeading multiplier:1 constant:16],
        NSException, NSInvalidArgumentException);
    XCTAssertThrowsSpecificNamed([view mas_makeConstraints:^(MASConstraintMaker *make) {
        make.left.equalTo(container.mas_leading).offset(16);
    }], NSException, NSInvalidArgumentException);
}

@end
