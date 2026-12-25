## 接入指南

`pod 'AWERTL'`，最低支持 iOS 15。支持 `initWithFrame:` 和 `initWithWindowScene:` 创建的窗口。本地联调可使用 `pod 'AWERTL', :path => '/path/to/AWERTL'`，其中路径指向包含 `AWERTL.podspec` 的仓库目录。

```objc
// 在设置图片前配置需要跟随界面镜像的图片，如返回箭头。
[AWERTLManager sharedInstance].flipImageNames = @[@"directional_image_name1", @"directional_image_name2"/*, ...*/];
// 业务完成语言选择后，只需传入该语言的目标方向；LTR 语言请使用 LeftToRight。
[AWERTLManager sharedInstance].targetLayoutDirection = AWERTLLayoutDirectionRightToLeft;
```

请在主线程配置 UI、图片策略和视图规则。`+load` 已自动安装适配，业务无需逐个调用 `awertl_load`。下述目标方向接口为当前分支新增能力，尚未发布；使用已发布的 Pod 前请确认对应版本包含该接口。

### 启动和应用内语言切换

业务负责语言选择、保存和文案刷新，AWERTL 负责目标方向、镜像和组件适配。AWERTL 不修改 `AppleLanguages`，也不保存目标方向；每次启动时，应在创建业务窗口和页面前，根据已保存的语言设置目标方向。运行中切换语言时使用同一个入口，无需为方向更新重建窗口或根控制器；文案是否需要重建页面由业务决定。

```objc
// 在业务的语言切换入口调用；isRTL 来自当前选择的应用语言。
- (void)applyLayoutDirectionForRTLLanguage:(BOOL)isRTL
{
    // 同时处理已有窗口和后续新建窗口，页面不再单独设置方向 trait。
    [AWERTLManager sharedInstance].targetLayoutDirection = isRTL
        ? AWERTLLayoutDirectionRightToLeft
        : AWERTLLayoutDirectionLeftToRight;
}
```

| 目标值 | 镜像 | 原生布局方向 |
| --- | --- | --- |
| `AWERTLLayoutDirectionRightToLeft` | 开启 | 显式使用 RTL，普通镜像容器内部仍按 LTR 排版后反射 |
| `AWERTLLayoutDirectionLeftToRight` | 关闭 | 显式使用 LTR，适用于从阿语切回中文、英文等语言 |
| `AWERTLLayoutDirectionSystem` | 关闭 | 撤销框架的显式方向设置，恢复原有设置 |

`System` 是默认模式，不会根据系统语言自动开启镜像。若应用支持“跟随系统语言”，业务应先解析当前实际语言，再传入 `RightToLeft` 或 `LeftToRight`；若只想退出显式方向管理，则设置 `System`。

iOS 17 及以上通过窗口的 `traitOverrides.layoutDirection` 管理原生方向，不修改 scene 或全局 `UIAppearance`。框架保存原有窗口覆盖，退出显式模式时恢复；原本没有覆盖时移除框架添加的值。接入方写入了不同的覆盖值后，框架不会在恢复时回写过期值；同值写入无法识别为接入方接管。策略应用于已注册的业务窗口以及稍后创建或显示的窗口，系统键盘、状态栏和文本效果窗口沿用原有排除策略。管理器是进程级单例，不提供不同业务窗口各自独立的语言方向。

iOS 15/16 没有窗口 trait 覆盖 API，显式 LTR 通过逐视图语义适配实现，并保留业务显式语义。本次运行验证使用 iPhone Duo／iOS 27.3 模拟器，iOS 15/16 的回退路径尚未进行运行验证。

### 从 `enableRTL` 迁移

原有 `enableRTL` 继续只控制镜像和组件适配，不负责把原生窗口方向切换为所选语言的方向。直接写入它会退出显式方向模式，恢复框架接管前的窗口方向设置；此时 `targetLayoutDirection` 为 `System`，但镜像由本次写入的 `enableRTL` 决定。

应用内语言切换应将 `enableRTL = isRTL` 替换为上面的目标方向赋值，并移除仅用于同步方向的业务窗口／scene trait、全局语义和全局文本对齐补丁。业务特殊组件的显式语义和视图策略仍可保留。一次切换只设置目标方向，不要随后再写入 `enableRTL`，否则会退出刚设置的显式模式。仅需要镜像开关的旧接入方式可以继续使用 `enableRTL`。

## 扩展功能

库通过 `AWERTLAutoLoad` 统一安装各类 RTL 适配，无需额外初始化。原有 `flipImageNames` 配置继续可用，也可以设置弱引用代理动态决定图片是否翻转。代理实现时，其返回值优先于图片名单；没有可用代理时回退到名单。

```objc
@interface ImageDirectionPolicy : NSObject <AWERTLManagerDelegate>
@end

@implementation ImageDirectionPolicy
- (BOOL)AWERTLManager:(AWERTLManager *)manager shouldFlipImageWithName:(NSString *)name
{
    return [name hasPrefix:@"directional_"];
}
@end

// 由业务对象持有代理，管理器只保存弱引用。
self.imageDirectionPolicy = [ImageDirectionPolicy new];
[AWERTLManager sharedInstance].delegate = self.imageDirectionPolicy;

// 用 FSI/PDI 隔离文本方向，适合在混合方向文案中插入用户名等内容。
NSString *isolatedName = [userName awertl_FSIString];

// 特殊视图需要跳过父子镜像抵消计算时，可显式强制镜像。
view.lm_awt_forceFlip_no_calculate = YES;

// 读取最近一次传入 UIImageView 的原始图片；清空图片后该属性为 nil。
UIImage *originalImage = imageView.awerl_origin_image;
```

`UIImageView` 分别记录赋值时普通图片和高亮图片的名称。修改共享图片的 `awertl_imageName` 后，重新赋值才会使用新名称。RTL 开启期间，在主线程替换 `flipImageNames` 或 `delegate` 会刷新现有图片的镜像，不触发业务 reload 回调。名单按赋值时的内容复制。代理内部规则改变或弱引用代理自动释放后，可对根视图调用 `awertl_renewLayerTransformForceRecursively:YES` 立即重新判断。

在主线程设置 `targetLayoutDirection` 或 `enableRTL` 会同步刷新；后台写入会异步转到主线程，两个入口共用请求顺序，执行前已有更新的写入时会跳过旧请求。通过 `awertl_addReloadBlockForKey:andExecuteIt:` 注册的对象使用弱引用并去重，包括离屏视图和普通 `NSObject`。对象本身持有回调，请避免在块内强引用它；用 `awertl_removeReloadBlockForKey:` 移除指定回调。

开启镜像时，框架为未指定语义的镜像视图、窗口、导航容器和集合视图设置 LTR 语义，由图层负责镜像。文本控件使用 RTL 语义。关闭镜像后撤销镜像适配接管的设置；显式 LTR 模式所需的方向设置在退出该模式时恢复，不改写全局 `UIAppearance`。镜像文本对齐时交换 Left 和 Right，`UITextView` 的左右边距从原始值计算。`TTTAttributedLabel` 在 RTL 下会将 Natural 显示为 Right。

进程以阿语启动后，UIKit 的 Natural 文本对齐可能仍沿用进程方向。显式目标为 LTR 时，框架为未指定语义或显式 LTR 的 `UILabel`、`UITextField`、`UITextView` 将 Natural 的显示值补偿为 Left，包括后续挂载的默认控件；离开显式 LTR 时使用保存的原始值恢复。Center 等显式对齐值保留原有规则。业务层应保存并传入原始对齐值，避免将显示值读出后直接重新赋值。

### 左右不对称的安全区

在 iPhone Duo 等左右安全区不对称的窗口中，默认策略保留**实际显示系统导航栏／标签栏**的容器的物理方向，镜像全宽内容页。隐藏系统栏的容器继承外层镜像方向，自定义底栏、竖栏等兄弟视图不会因容器的反向抵消而失去镜像。运行中隐藏或重新显示系统栏时，框架在布局阶段更新相关子树。页面使用 `view.safeAreaLayoutGuide` 或 `view.safeAreaInsets` 布局即可，不需要手动交换左右边距。直接按窗口宽度定位的控件仍需自行避开系统区域。

窗口镜像时，连续嵌套且显示系统栏的导航和标签栏容器设为 `Auto` 或 `Inherit` 都保持物理方向。内容页继承的是这些容器外的布局方向，而不是为固定系统栏所做的反向抵消。例如显示两种系统栏的 `Tab → Navigation → Page` 中，默认只有页面镜像；将 Tab 的根视图显式设为 `Normal` 后，继承方向的页面也会立即恢复正向。隐藏栏的容器按继承策略处理，业务显式视图策略仍优先。

本次修复纠正了 Duo 适配中按“容器类型”而非“系统栏是否显示”固定物理方向的问题，避免隐藏原生栏后把自定义 UI 的镜像一并抵消。页面不需要为此额外强制设置 `Flip`。

补偿以控制器的 `additionalSafeAreaInsets` 实现，只作用于占满窗口宽度的控制器，并按它与父控制器的方向差计算：内容页相对导航或标签栏容器补偿一次，嵌在已镜像容器里的导航容器反向抵消，同向的子控制器不重复补偿。非全宽的页面（如 sheet、popover、分栏中的窄栏）不换算，沿用 UIKit 的原生安全区。

限制：

- 显示系统栏的导航和标签栏容器在左右不对称的窗口里保持物理方向，其中的 `UINavigationBar` 和 `UITabBar` 改用系统原生 RTL 布局，标题、按钮顺序与系统阿拉伯语环境一致，返回按钮等仍留在系统竖栏一侧。该策略目前不区分容器是否占满窗口，嵌在 sheet 或 popover 内且显示系统栏的导航容器同样适用，其 push/pop 动画和返回手势方向也随之保持物理方向。
- 补偿量取自窗口左右安全区之差，容器自身贡献的额外左右边距不计入。

镜像期间，控制器的 `additionalSafeAreaInsets` 读值包含框架的水平补偿，因为 UIKit 自身也会读取该属性。

- 读取后只修改垂直边（`top`、`bottom`）再写回是安全的。
- 写入的某条水平边与当前读值相同时，视为未修改，框架保留补偿。
- 要设置新的水平边距，请直接写入业务原值。不要在读值上累加（`+=`），否则补偿会被重复叠加。业务原值恰好等于当前补偿后读值时，该边也会被当作未修改。

关闭镜像、页面不再占满窗口宽度或左右安全区恢复对称时，框架会移除补偿。

### 原生 Auto Layout、Masonry 和 SnapKit

普通镜像容器内可以使用 `left/right` 或 `leading/trailing`。新代码表示阅读顺序时优先使用 `leading/trailing`，物理轴含义仍使用 `left/right`。例如，距容器 `leading` 16pt 的元素按 LTR 布局在左侧，镜像后显示在右侧。切换 `targetLayoutDirection` 或 `enableRTL` 无需重建约束。AWERTL 不改写布局约束，Masonry 和 SnapKit 仅是示例工程的测试依赖。

历史代码在不同约束之间混用物理边与方向边、控件之间互相引用时，可以继续使用：

```objc
// icon 使用物理边；title 使用方向边引用 icon；button 再使用物理边引用 title。
[icon mas_makeConstraints:^(MASConstraintMaker *make) {
    make.left.equalTo(container.mas_left).offset(16);
    make.top.equalTo(container).offset(8);
    make.width.height.mas_equalTo(24);
}];
[title mas_makeConstraints:^(MASConstraintMaker *make) {
    make.leading.equalTo(icon.mas_trailing).offset(8);
    make.top.height.equalTo(icon);
    make.width.mas_equalTo(80);
}];
[button mas_makeConstraints:^(MASConstraintMaker *make) {
    make.left.equalTo(title.mas_right).offset(12);
    make.top.height.equalTo(title);
    make.width.mas_equalTo(40);
}];
```

在框架管理方向的镜像容器内，上述元素先按 LTR 排列，再整体反射；图标和文字的内容保持正向，位置随容器移动。不同层级之间引用约束也遵循共同祖先的布局坐标，仍须满足 UIKit 的约束规则和共同祖先要求。

**同一条约束的两端不能混用物理边和方向边**，例如 `make.left.equalTo(other.mas_leading)`。UIKit 会抛出 `NSInvalidArgumentException`，AWERTL 不会替换这些属性。应改成 `left = left` 或 `leading = leading`；元素间距使用 `left = right` 或 `leading = trailing`。旧 Masonry Hook 曾掩盖这类不合法的约束，升级时需要修正。

需要由 UIKit 自行处理 RTL 的区域，将容器设为 `AWERTLViewTypeNormalWithAllDescendants`。此时内部 `leading/trailing` 和 SnapKit `directionalEdges` 随布局方向变化，`left/right` 和 `edges` 仍表示物理边。框架逐层设置未指定的语义；业务显式设置的方向优先。在镜像容器上直接强制 RTL 可能导致二次翻转。

```objc
// 普通旧页面保留默认策略，目标方向由框架统一处理。
[AWERTLManager sharedInstance].targetLayoutDirection = AWERTLLayoutDirectionRightToLeft;

// 仅将已经自行适配 RTL 的组件交给原生方向布局。
nativeContainer.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;
```

`Normal` 只保证内容正向，位置仍可能被祖先镜像；它不等价于退出整棵子树的适配。业务显式 `semanticContentAttribute` 建议在开启 RTL 前设置，框架只接管未指定的值。接管后改为不同值也会保留，但同值写入无法识别为业务覆盖，关闭 RTL 时仍会恢复为未指定。跨镜像区域和原生区域的方向约束需要单独检查，不能把两侧当作同一个 LTR 容器。

### 自定义规则和迁移

**图层和动画**  镜像期间 `layer.affineTransform` 读出业务变换，`layer.transform` 读出含镜像的实际矩阵。需要增量调整 3D 变换时，请保存业务矩阵，在它的基础上计算后再赋值，不要用读出的实际矩阵继续叠加。框架处理 `CABasicAnimation` 和数值型 `CAKeyframeAnimation` 的 `transform.scale.x` 与 `transform.scale`，支持嵌套动画组，不改写传入对象。统一缩放会拆成分轴动画，`animationForKey:` 可能返回 `CAAnimationGroup`，读取前请判断类型。

父级 `WithAllDescendants` 优先于子视图配置。除此之外，实例显式设置优先于类级规则，类级规则优先于图片自动判断和内置策略。`UIImageView` 换图时不会清除显式设置，重新赋值 `AWERTLViewTypeAuto` 可恢复自动判断。自动命中的方向图仍可从 `awertl_viewType` 读到 `AWERTLViewTypeFlip`。

```objc
// 主线程创建页面前注册。第三方容器自行布局，子控件不再交换文本对齐和边距。
[AWERTLWhiteListManager setAutomaticViewType:AWERTLViewTypeNormalWithAllDescendants
                               forViewClass:MyNativeContainer.class];
// 移除规则。运行时更改后，可对现有根视图调用 awertl_renewLayerTransformForceRecursively:YES。
[AWERTLWhiteListManager setAutomaticViewType:AWERTLViewTypeAuto forViewClass:MyNativeContainer.class];
```

**Masonry 迁移**  已移除全局 Hook。请删除旧的 `Masonry+AWERTL.h` 导入和手动调用 `[AWERTLMasonryAdaption awertl_load]`。关闭 AWERTL 或进入原生 RTL 子树时，`leading/trailing` 及对应的 Margin 属性现在遵循 UIKit 的布局方向。若旧代码依赖固定的物理边，请显式使用 `left/right` 或 `leftMargin/rightMargin`。

`awertl_renewLayerTransformForceRecursively:YES` 会重新计算整棵子树的策略、变换和文本方向，不执行 reload block，也不重建约束。用于类规则修改、代理内部状态变化或业务显式语义修改后的刷新。应用语言方向切换只需设置 `targetLayoutDirection`；旧接入仅切换镜像时仍可设置 `enableRTL`。

### 回归测试

在 `Example` 下执行 `pod install` 后，运行共享 Scheme `AWERTL-Example`。示例测试使用真实 Masonry 1.1.0 和 SnapKit 5.7.1；在已安装的 iOS 模拟器上分别使用 `-testLanguage en -testRegion US` 和 `-testLanguage ar -testRegion SA` 运行全量测试。

测试覆盖物理边与方向边在不同约束中的混用、兄弟控件及嵌套跨层级引用、文本/图片内容反射抵消、Masonry/SnapKit 约束更新和重建、原生子树边界以及多次方向切换后的恢复。同时验证 UIKit 和 Masonry 会拒绝同一约束两端的物理/方向属性混用。显示位置通过坐标转换核对，不能只凭原始 `frame` 判断镜像效果。

目标方向与 Duo 的回归还覆盖：原生 RTL 基线下 RTL/LTR 往返、原有窗口 trait 恢复、新建窗口继承目标方向、旧 `enableRTL` 入口退出显式模式、不对称安全区下隐藏系统栏与继承页面的镜像，以及挂载后动态隐藏／显示系统导航栏。

从仓库根目录运行以下命令，将 `<SIMULATOR_UDID>` 替换为本机已安装的模拟器 ID：

```sh
# 全量回归；阿语启动专项在非 RTL 进程中会按条件跳过。
xcodebuild -workspace Example/AWERTL.xcworkspace -scheme AWERTL-Example \
  -destination 'platform=iOS Simulator,id=<SIMULATOR_UDID>' \
  -parallel-testing-enabled NO -testLanguage en -testRegion US test

# 阿语启动专项：验证显式 LTR 的 Natural 补偿以及显式对齐值保留。
xcodebuild -workspace Example/AWERTL.xcworkspace -scheme AWERTL-Example \
  -destination 'platform=iOS Simulator,id=<SIMULATOR_UDID>' \
  -parallel-testing-enabled NO -testLanguage ar -testRegion SA \
  -only-testing:AWERTL_Tests/AWERTLDuoComparison/testTargetLTRRestoresNaturalAlignmentWithoutChangingExplicitAlignment test
```

## 什么是 RTL

`RTL` 是 `Right To Left` 的缩写，表示从右向左书写的语言，比如阿拉伯语和希伯来语等。使用这种语言的用户习惯从右往左阅读文本、使用功能。

以抖音为例，下图为普通界面

![普通界面](readme/IMG_4762.jpg)

下图为 RTL 界面

![普通界面](readme/IMG_4763.jpg)

可见，除了文本方向变换成了从右向左以外，各 UI 控件也遵循「先右后左」的摆放规则，交互逻辑也要相应地反向：例如在 push 中新页面从左侧进入，pop 时向左滑动退出等。

## 系统方案

iOS 从 9.0 开始提供了系统方案支持 RTL 界面，主要是提供了 `leading` 和 `trailing` 的 `UILayoutGuide` 来替代需要在 RTL 中翻转的场景下的 `left` 和 `right`，以及 `UIView` 的 `semantic attributes` —— 也就是说在 RTL 环境中，`leading` 等同于 `right`，`trailing` 等同于 `left`，而在一般环境下反之。

系统方案有以下不足：

1. 要想支持 RTL，必须使用 `AutoLayout`

    首先存量代码有大量 `Frame` 布局，改造成本过大；
    
    其次在有些场景下（例如直播弹幕，单列关注），出于性能考虑不可改用 `AutoLayout`
    
2. 需要使用者对该用 `leading` 还是 `left` 有清晰的要求
   
    由于历史原因，项目中大量存量的 `AutoLayout` 代码是 `leading` `left` 不分的，大量使用者直接将 `leading` 替代为 `left` 使用，没有考虑 RTL 场景下的 case。
    
3. 不支持 iOS 8 及以下的系统
4. 交互的适配可能需要大量 If Else，例如 pop 手势左滑还是右滑等

## AWERTL 的原理

AWERTL 使用 Window 镜像的方案来适配 RTL：

1. 将整个 window 以 y-轴为对称轴翻转
2. 将`不可翻转的元素`再次以自身的 y-轴为对称轴翻转
3. 细调各种组件，例如使文本右对齐等

实现上，视图类型表示相对于屏幕的目标内容方向，只有父子目标不同时才在当前层加反射。布局阶段由 `UIView` 为普通镜像容器保持 LTR 语义，显示阶段由 `CALayer` 组合基础反射和业务变换。这样 Frame、原生约束和第三方布局共用一条镜像路径，无需分别 Hook 布局框架。文本书写方向与容器的布局方向分别管理。

![RTL](readme/rtl.png)

Frame 和 Auto Layout 均可通过图层镜像适配位置；方向约束的混用规则和原生子树边界见上面的接入说明。

关键的问题在于`不可翻转的元素`要如何判别？

1. 文本类元素

    文本类元素无条件需要正面对着观众。因此 UILabel、UITextView、YYLabel 等组件，默认就属于 `不可翻转的元素`
    
2. 非方向指示性的图片

    除了带有左右方向指示性质的图片（例如返回箭头按钮）需要跟随屏幕一起翻转以外，大部分的图片（例如视频封面图）都需要保持正常的方向而非镜像。因此 UIImageView 除非其中的 image 带有左右方向指示性质，否则就属于 `不可翻转的元素`
    
3. 已经用其他方式做了 RTL 适配的页面

    由于在 RTL 环境下，系统会对它提供的一些组件自动做 RTL 适配，因此不需要我们来做二次的镜像适配，它们也属于 `不可翻转的元素`，例如 `系统键盘` `Status Bar` `PHPhotoPickerViewController` 等。此项还包括 `UIWebViewController` `SFSafariViewController` 等，因为前端应当负责进行页面的 RTL 适配。
    
4. 其它业务方希望保持正向的元素
    
    例如视频播放器的页面、录制页的 Camera 试图等。
    
因此，AWERTL 也按照上述的思路来设计 API。

UIView 提供一个 `awertl_viewType` 的属性，默认值为 `AWERTLViewTypeAuto`，表示自动根据上述的规则（1，2，3）来进行 RTL 适配，自行选择合适的方案。除此之外，这个属性还可以被设置为以下几种值：

1. AWERTLViewTypeInherit

    表示继承父元素的方案，这也是大多数 UIView 的 Auto 默认选择的方案
    
    ![inherit](readme/inherit.png)

2. AWERTLViewTypeNormal

    内容保持正向，例如文本、普通图片、视频播放器；位置仍受祖先镜像影响。父级 WithAllDescendants 策略优先。
    
    ![normal](readme/normal.png)
    
3. AWERTLViewTypeFlip

    内容镜像，例如带左右方向指示性的图片。父级 WithAllDescendants 策略优先。
    
    ![flip](readme/flip.png)
    
4. AWERTLViewTypeNormalWithAllDescendants

    当前视图及全部后代保持正向，停止框架的文本适配，交给原生方向布局；适用于已自行适配 RTL 的组件。祖先的 WithAllDescendants 策略仍优先。
    
    ![normal_wad](readme/normal_wad.png)
    
5. AWERTLViewTypeFlipWithAllDescendants

    当前视图及全部后代镜像，包括文本和图片，谨慎使用。祖先的 WithAllDescendants 策略仍优先。
    
    ![flip_wad](readme/flip_wad.png)
    
    
## FAQ

Q: 项目里 left 和 leading 混用，需要恢复 Masonry Hook 吗？

A: 框架管理的普通镜像容器内，不同合法约束的混用及控件交叉引用不需要 Hook。同一条约束的两端混用（如 left = leading）需要修正。原生子树和业务显式 RTL 区域保留 UIKit 的方向语义，不能承诺两种属性等价。

Q: 接入了一个已经用系统方案实现了 RTL 的第三方库，如何兼容？

A: 整个页面已经适配时，设置 `window.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants`。零散的组件可以在容器视图上设置同样的属性，或使用上面的类级规则。
