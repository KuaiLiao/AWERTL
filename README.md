## 接入指南

`pod 'AWERTL'`，最低支持 iOS 15。支持 `initWithFrame:` 和 `initWithWindowScene:` 创建的窗口。

```objc
// 在设置图片前配置需要跟随界面镜像的图片，如返回箭头。
[AWERTLManager sharedInstance].flipImageNames = @[@"directional_image_name1", @"directional_image_name2"/*, ...*/];
// 在 RTL 环境下，启动 AWERTL
[AWERTLManager sharedInstance].enableRTL = YES;
```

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

在主线程设置 `enableRTL` 会同步刷新；后台写入会异步转到主线程，执行前已有更新的写入时会跳过旧请求。通过 `awertl_addReloadBlockForKey:andExecuteIt:` 注册的对象使用弱引用并去重，包括离屏视图和普通 `NSObject`。对象本身持有回调，请避免在块内强引用它；用 `awertl_removeReloadBlockForKey:` 移除指定回调。

开启时，框架为未指定语义的窗口、导航容器和集合视图设置 LTR 语义，由图层负责镜像。文本控件使用 RTL 语义。关闭后撤销框架设置，不改写全局 `UIAppearance`。文本对齐仅交换 Left 和 Right，`UITextView` 的左右边距从原始值计算。`TTTAttributedLabel` 在 RTL 下会将 Natural 显示为 Right。业务层应保存并传入原始对齐值，避免将显示值读出后直接重新赋值。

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

**Masonry 兼容**  `AWERTLAutoLoad` 在 `+load` 中自动安装 Masonry hook。只要启动时已链接 Masonry，`leading/trailing` 和对应的 Margin 属性就按物理左右边处理，由窗口镜像决定最终位置。映射对整个进程生效，关闭 RTL 或设置原生子树都不会撤销。需要原生方向语义的局部布局可使用 UIKit 的方向锚点。未接入 Masonry 的项目无需添加依赖。如果运行中才加载 Masonry，需在加载后、首次创建约束前调用 `[AWERTLMasonryAdaption awertl_load]`。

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

![RTL](readme/rtl.png)

原理很清晰，直接支持元素位置镜像和交互镜像，`AutoLayout` 或者 `Frame` 布局都 ok，该怎么写代码还是怎么写。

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

    不管父元素的方案，强制正向。比如文本、普通图片、视频播放器
    
    ![normal](readme/normal.png)
    
3. AWERTLViewTypeFlip

    不管父元素的方案，强制反向。比如带左右方向指示性的图片
    
    ![flip](readme/flip.png)
    
4. AWERTLViewTypeNormalWithAllDescendants

    不管父元素的方案，强制正向，同时强制所有的子元素全部正向。比如系统键盘
    
    ![normal_wad](readme/normal_wad.png)
    
5. AWERTLViewTypeFlipWithAllDescendants

    不管父元素的方案，强制反向，同时强制所有的子元素全部反向。在工程中暂无实例
    
    ![flip_wad](readme/flip_wad.png)
    
    
## 一句话总结

一般情况下，RTL 会自动适配；如果 RTL 下某个 UIView 反了，通过设置 view.awertl_viewType = AWERTLViewTypeNormal 即可修正

## FAQ

Q: 接入了一个已经用系统方案实现了 RTL 的第三方库，如何兼容？

A: 整个页面已经适配时，设置 `window.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants`。零散的组件可以在容器视图上设置同样的属性，或使用上面的类级规则。
