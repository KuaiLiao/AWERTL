# AWERTL

AWERTL 是面向 iOS 的 RTL（Right To Left）界面适配框架。它不要求业务把存量 `Frame` / Auto Layout 全部改成系统 `leading` / `trailing` 方案，而是在运行时对窗口做一次水平镜像，再把文本、普通图片等不可翻转元素翻回来。Frame、原生约束和第三方布局共用同一条镜像路径，无需分别 Hook 布局框架。

最低支持 iOS 15。适配在 `+load` 时自动安装，业务侧用 `AWERTLManager` 传入目标方向即可。版本改动见 [CHANGELOG](CHANGELOG.md)。

## 整体架构

框架按职责分成四层：业务只接触管理器和视图策略；方向、镜像和组件适配由运行时完成；Method Swizzle 只负责接入 UIKit / Core Animation 的生命周期，不改写布局约束。

```mermaid
flowchart TB
    subgraph biz["业务接入层"]
        direction["targetLayoutDirection / enableRTL"]
        images["flipImageNames / 图片代理"]
        policy["awertl_viewType / 类级规则"]
        reload["awertl_addReloadBlockForKey"]
    end

    subgraph control["控制层"]
        manager["AWERTLManager<br/>进程级单例"]
        whitelist["AWERTLWhiteListManager<br/>类规则与内置 Normal 名单"]
        autoload["AWERTLAutoLoad<br/>统一安装适配"]
    end

    subgraph adapt["适配层"]
        window["UIWindow<br/>窗口注册 / 原生方向 / 安全区差值"]
        view["UIView / UIViewController<br/>类型解析 / 语义 / 布局刷新"]
        layer["CALayer<br/>基础反射、业务变换、动画、截图"]
        text["文本与图片<br/>Label / Field / View / YYLabel / TTT / UIImageView"]
        system["系统页与导航<br/>Safari / Picker / NavigationController"]
    end

    subgraph runtime["运行时基础"]
        swizzle["AWERTLSwizzle<br/>防重入的方法替换"]
        assoc["Associated Objects<br/>保存原始值与框架所有权"]
    end

    direction --> manager
    images --> manager
    policy --> view
    policy --> whitelist
    reload --> manager
    autoload --> window
    autoload --> view
    autoload --> layer
    autoload --> text
    autoload --> system
    autoload --> whitelist
    manager --> window
    manager --> view
    whitelist --> view
    view --> layer
    window --> swizzle
    view --> swizzle
    layer --> swizzle
    text --> swizzle
    system --> swizzle
    manager --> assoc
    view --> assoc
    layer --> assoc
    text --> assoc
```

| 层次 | 模块 | 职责 |
| --- | --- | --- |
| 业务接入 | `AWERTLManager`、`UIView.awertl_viewType`、reload block | 传入目标方向、图片翻转策略、局部视图规则，以及方向变化时的业务刷新 |
| 控制 | `AWERTLManager`、`AWERTLWhiteListManager`、`AWERTLAutoLoad` | 保存镜像开关与目标方向；按请求顺序刷新已注册对象；统一安装 Hook，避免各 category 的 `+load` 互相抢顺序 |
| 适配 | `UIWindow`、`UIView`、`CALayer`、文本/图片/系统页 Category | 窗口方向、视图类型、图层反射、文本对齐、系统页退出镜像 |
| 运行时 | `AWERTLSwizzle`、Associated Objects | 安全替换方法；保存业务原值、框架写入的语义和图层业务矩阵，方向切回时按原值恢复 |

核心分工可以记成三句话：

1. **布局方向由 `UIView` 管。** 镜像容器保持 LTR 语义，文本控件使用 RTL 语义。
2. **画面镜像由 `CALayer` 做。** 基础反射与业务变换分开保存，反复切换不会累计翻转。
3. **约束本身不改。** Masonry / SnapKit / 原生 Auto Layout 继续按容器当前坐标系排版。

## 实现原理

### 镜像如何形成 RTL 界面

AWERTL 的基本思路是：

1. 把整个窗口以 y 轴为对称轴翻转。
2. 把不可翻转的元素再绕自身 y 轴翻转。
3. 细调文本对齐、边距等组件表现。

视图类型描述的是**相对屏幕的目标内容方向**，不是当前 layer 上有没有反射矩阵。只有父子目标方向不同时，才在当前层叠加一次 `scale(-1, 1)`。这样 Frame、原生约束和第三方布局都先按 LTR 排好，再由祖先反射把位置送到 RTL 一侧；文本和普通图片通过第二次反射抵消，内容保持正向。

```mermaid
flowchart LR
    subgraph ltr["业务原始 LTR 布局"]
        a1["[返回] 标题          更多"]
        a2["头像   用户名"]
        a3["内容区"]
    end

    subgraph flip["窗口水平镜像"]
        b1["更多          标题 [返回]"]
        b2["用户名   头像"]
        b3["内容区镜像"]
    end

    subgraph fix["不可翻转元素二次反射"]
        c1["更多          标题 [返回→]"]
        c2["用户名   头像"]
        c3["内容区正向"]
    end

    ltr --> flip --> fix
```

![RTL](README/rtl.png)

方向指示性图片（如返回箭头）应跟随界面一起镜像，所以它们不再做第二次反射。系统键盘、状态栏、已自行适配 RTL 的页面则整棵子树保持正向，避免二次翻转。

### 启动安装

`AWERTLAutoLoad +load` 用 `dispatch_once` 按固定顺序安装全部适配。业务无需逐个调用 `awertl_load`。

```mermaid
flowchart TD
    load["AWERTLAutoLoad +load"] --> once{"dispatch_once"}
    once --> remote["系统远程页<br/>Safari / Store / Picker / Activity"]
    remote --> rules["AWERTLWhiteListManager<br/>给文本、Web、图片等写入默认 Normal"]
    rules --> layer["CALayer<br/>transform / 动画 / 截图"]
    layer --> widgets["图片与文本控件<br/>Image / ImageView / Label / Field / TextView / YY / TTT"]
    widgets --> tree["UIView 树生命周期"]
    tree --> window["UIWindow<br/>创建、显示、安全区变化"]
    window --> nav["UINavigationController<br/>导航容器语义"]
```

窗口在 `initWithFrame:`、`initWithWindowScene:` 或首次变为可见时注册到管理器，并立即读取当前目标方向。之后创建的窗口也会继承同一套进程级策略；系统键盘、状态栏和文本效果窗口保持 `Normal`，不参与业务窗口镜像。

### 方向切换

`targetLayoutDirection` 是应用内语言切换的主入口。`enableRTL` 只控制镜像，写入后会退出显式方向模式。两个入口共用同一套请求序号：主线程同步刷新；后台写入转到主线程，执行前若已有更新请求则丢弃旧请求。

```mermaid
flowchart TD
    write["写入 targetLayoutDirection 或 enableRTL"] --> seq["递增 directionRequest"]
    seq --> thread{"当前是否主线程"}
    thread -->|否| hop["dispatch 到主线程"]
    hop --> latest{"序号仍是最新请求?"}
    latest -->|否| drop["丢弃过期请求"]
    thread -->|是| apply["应用方向"]
    latest -->|是| apply
    apply --> same{"镜像和目标方向都未变化?"}
    same -->|是| stop["直接返回"]
    same -->|否| save["更新 enableRTL 与 targetLayoutDirection"]
    save --> traits["若方向变化：先更新已注册窗口的 trait"]
    traits --> reload["对注册对象执行 reload block"]
    reload --> roots["按窗口或离屏根视图去重"]
    roots --> renew["根视图 awertl_renewLayerTransformForceRecursively:YES"]
    renew --> layout["方向变化时：更新 trait、setNeedsLayout、layoutIfNeeded"]
```

| 目标值 | 镜像 | 原生布局方向 |
| --- | --- | --- |
| `AWERTLLayoutDirectionRightToLeft` | 开启 | 显式使用 RTL。普通镜像容器内部仍按 LTR 排版后再反射 |
| `AWERTLLayoutDirectionLeftToRight` | 关闭 | 显式使用 LTR，适用于从阿语切回中文、英文等语言 |
| `AWERTLLayoutDirectionSystem` | 关闭 | 撤销框架的显式方向设置，恢复接管前的窗口覆盖 |

iOS 17 及以上通过窗口的 `traitOverrides.layoutDirection` 管理原生方向，不修改 scene 或全局 `UIAppearance`。框架保存原有窗口覆盖，退出显式模式时恢复；原本没有覆盖时移除框架添加的值。iOS 15/16 没有窗口 trait 覆盖 API，显式 LTR 改为逐视图把未指定语义设为 `ForceLeftToRight`，并保留业务已经写过的显式语义。

刷新顺序是：先提交窗口方向，再执行业务 reload，最后按更新后的视图树重算镜像。这样 reload 里新建的窗口和页面会读到同一目标方向。

### 视图类型解析

每个视图最终得到一个 `awertl_calculatedViewType`。优先级从高到低：

1. 祖先的 `NormalWithAllDescendants` / `FlipWithAllDescendants`
2. 实例显式设置
3. 类级规则（子类优先于父类）
4. 图片自动判断、内置默认策略
5. `Inherit`：跟随父视图；没有父视图时按 `Normal`

```mermaid
flowchart TD
    start["计算当前视图类型"] --> parent{"父视图是 WithAllDescendants?"}
    parent -->|是| inheritWAD["整棵子树沿用父级策略"]
    parent -->|否| configured["读取实例设置，否则读最近的类规则"]
    configured --> auto{"结果仍是 Auto?"}
    auto -->|是| automatic["调用 awertl_automaticViewType"]
    auto -->|否| duo
    automatic --> duo{"窗口镜像且左右安全区不对称，且类型为 Inherit?"}
    duo -->|显示系统栏的导航/标签容器| keep["容器保持 Normal，系统栏交给原生 RTL"]
    duo -->|内容页| content["继承栏容器外侧的方向，而不是栏的反向抵消"]
    duo -->|否| inherit{"结果是 Inherit?"}
    keep --> result
    content --> result
    inherit -->|是| fromParent["使用父视图计算结果"]
    inherit -->|否| result["得到 calculatedViewType"]
    fromParent --> result
    result --> xor{"父目标方向与自身目标方向不同?"}
    xor -->|是且已开启镜像| reflect["当前层 basicTransform = scale -1, 1"]
    xor -->|否或未开启镜像| identity["当前层恢复 Identity"]
```

`UIImageView` 在 Auto 下会额外看当前图片：代理、`flipImageNames` 或 `image.flipsForRightToLeftLayoutDirection` 任一要求翻转时，默认类型变为 `Flip`。名称在赋值给 image view 时复制，共享 `UIImage` 事后改名不会立刻影响已有视图。

内置默认 `Normal` 的类型包括文本控件、`UIImageView`、WebView、搜索栏、Lottie、React Native 根视图等。普通 `UIView` 默认 `Inherit`；窗口默认 `Flip`。

### 图层反射与业务变换

`CALayer` 把变换拆成两份：

- **业务矩阵**：业务自己设置的 `affineTransform` / `transform`
- **基础反射**：框架根据视图类型写入的 `awertl_basicTransform`

实际绘制矩阵 = 基础反射 × 业务矩阵。`affineTransform` getter 返回业务值；`transform` getter 返回含镜像的实际矩阵。把读出的实际矩阵原样写回会被忽略，避免把已有反射再次当成业务值叠上去。需要增量改 3D 变换时，应先保存业务矩阵。

```mermaid
flowchart LR
    bizSet["业务设置 transform"] --> save["保存为业务矩阵"]
    baseSet["框架设置 basicTransform"] --> base["保存基础反射"]
    save --> concat["实际矩阵 = 基础反射 × 业务矩阵"]
    base --> concat
    concat --> draw["屏幕绘制"]
    concat --> getter["transform getter 返回实际矩阵"]
    save --> affine["affineTransform getter 返回业务矩阵"]
```

镜像开启时，`CABasicAnimation` 和数值型 `CAKeyframeAnimation` 的 `transform.scale.x` / `transform.scale` 会按水平反射改写 x 轴缩放。统一缩放无法同时表达“x 反向、y 正向”，因此拆成分轴动画；`animationForKey:` 这时可能返回 `CAAnimationGroup`。框架复制受影响的动画，不改写业务传入的对象。

`renderInContext:` 从任意子层开始截图时，会补偿祖先的净反射，避免截到镜像图。视图 `snapshotViewAfterScreenUpdates:` 则会把快照的 `awertl_viewType` 设为原视图的计算结果，防止快照再次参与自动判断。

### 文本、图片与语义

镜像解决的是控件位置，文本书写方向单独处理：

```mermaid
flowchart TD
    renew["awertl_renewLayerTransform"] --> calc["更新 calculatedViewType 与图层反射"]
    calc --> sem["更新 semanticContentAttribute"]
    sem --> kind{"当前视图角色"}
    kind -->|UILabel / UITextView / UITextField / UIDatePicker| rtlText["ForceRightToLeft"]
    kind -->|镜像容器、窗口、CollectionView、SearchBar、导航容器| ltrBox["ForceLeftToRight，避免二次翻转"]
    kind -->|NormalWithAllDescendants 子树| native["按原生 RTL 布局；内部显式 LTR 分支可继续向下传"]
    kind -->|显式 LTR 且 iOS 15/16| legacy["ForceLeftToRight"]
    rtlText --> align["从保存的业务原值换算显示对齐"]
    ltrBox --> align
    native --> skip["停止框架文本适配"]
    align --> leftRight["Left 与 Right 对调；Natural 按当前模式补偿"]
```

文本控件会保存业务传入的对齐值，显示值单独换算。多次开关 RTL 或进出原生子树时，都从原值重算，避免把已经对调过的 Left/Right 再翻一次。`UITextView` 的左右 `textContainerInset` 同样从原始边距计算。

阿语启动后，UIKit 的 Natural 对齐可能仍沿用进程方向。显式目标为 LTR 时，框架把未指定或强制 LTR 的文本控件的 Natural 显示值补偿为 Left；离开该模式后按保存的原值恢复。

框架只接管 `UISemanticContentAttributeUnspecified`，并记下自己写入的值。业务随后改成不同值，框架会让出所有权；同值写入无法识别为业务覆盖。关闭镜像后，框架撤销自己接管的语义。

图片方面，`UIImage imageNamed:` 会把资源名记到 `awertl_imageName`。管理器查询是否翻转时，代理优先于名单。RTL 开启期间更换名单或代理，只刷新已注册的图片视图，不跑无关的业务 reload。

### 系统栏与不对称安全区

在 iPhone Duo 等左右安全区不对称的窗口里，系统导航栏 / 标签栏需要留在物理方向，否则返回按钮会跑到错误一侧。默认策略是：

- **实际显示系统栏**的导航、标签容器保持物理方向；其中的 `UINavigationBar` / `UITabBar` 使用原生 RTL。
- **隐藏系统栏**的容器继承外层镜像方向，自定义底栏、竖栏不会被容器的反向抵消一起翻回去。
- 内容页继承的是这些容器外侧的方向，而不是为固定系统栏所做的反向抵消。

```mermaid
flowchart TD
    window["窗口已镜像，且左右安全区不对称"] --> bar{"导航或标签容器是否显示系统栏?"}
    bar -->|显示| physical["容器保持物理方向<br/>系统栏走原生 RTL"]
    bar -->|隐藏| inherit["容器继承外层镜像"]
    physical --> page["内容页按容器外侧方向镜像"]
    inherit --> custom["自定义栏和页面一起镜像"]
    page --> inset["按控制器与父级的方向差补偿 additionalSafeAreaInsets"]
    custom --> inset
    inset --> full{"页面是否占满窗口宽度?"}
    full -->|是| swap["水平安全区按补偿量左右对调"]
    full -->|否| nativeInset["sheet / popover / 窄栏沿用 UIKit 原生安全区"]
```

补偿只作用于占满窗口宽度的控制器，取值来自窗口左右安全区之差。内容页相对导航或标签栏容器补偿一次，嵌在已镜像容器里的导航容器反向抵消，同向子控制器不重复补偿。页面用 `safeAreaLayoutGuide` 或 `safeAreaInsets` 布局即可，不必手动交换左右边距。

### 关键类型

| 类型 | 含义 |
| --- | --- |
| `AWERTLViewTypeAuto` | 使用类规则、图片策略或内置默认行为 |
| `AWERTLViewTypeInherit` | 继承父视图方向 |
| `AWERTLViewTypeNormal` | 内容保持正向；位置仍可能随祖先镜像 |
| `AWERTLViewTypeFlip` | 内容镜像；普通容器以 LTR 布局，避免二次翻转 |
| `AWERTLViewTypeNormalWithAllDescendants` | 整棵子树正向，停止文本适配，交给原生方向布局 |
| `AWERTLViewTypeFlipWithAllDescendants` | 整棵子树镜像，包括文本和图片，需谨慎使用 |

## 使用方法

业务侧只需要完成四件事：接入库、在启动时写入目标方向、声明哪些图片和页面要特殊处理，以及在语言切换时刷新文案。镜像、文本对齐、窗口方向和安全区由框架在运行时处理。

```mermaid
flowchart TD
    install["CocoaPods 接入 AWERTL"] --> launch["启动时配置图片策略和目标方向"]
    launch --> window["创建窗口和页面"]
    window --> page{"页面是否需要特殊方向?"}
    page -->|默认页面| auto["保持 Auto，沿用镜像适配"]
    page -->|播放器 / 相机 / 已适配 RTL 的组件| policy["设置 awertl_viewType 或类级规则"]
    page -->|文案随语言变化| reload["注册 reload block 刷新文本"]
    auto --> switch["用户切换语言"]
    policy --> switch
    reload --> switch
    switch --> direction["再次写入 targetLayoutDirection"]
    direction --> copy["业务刷新文案；框架刷新镜像和窗口方向"]
```

请在主线程配置 UI、图片策略和视图规则。`+load` 已自动安装适配，业务无需逐个调用 `awertl_load`。`targetLayoutDirection` 从 `1.3.0` 起提供；使用更早版本时请继续通过 `enableRTL` 开关镜像。

### 安装

在 `Podfile` 中加入：

```ruby
platform :ios, '15.0'

target 'YourApp' do
  pod 'AWERTL'
end
```

然后执行 `pod install`。最低支持 iOS 15。本地联调可改为：

```ruby
pod 'AWERTL', :path => '/path/to/AWERTL'
```

路径指向包含 `AWERTL.podspec` 的仓库目录。支持 `initWithFrame:` 和 `initWithWindowScene:` 创建的窗口。

按需导入头文件：

```objc
#import <AWERTL/AWERTLManager.h>
#import <AWERTL/UIView+AWERTL.h>
#import <AWERTL/UIImage+AWERTL.h>
#import <AWERTL/UIImageView+AWERTL.h>
#import <AWERTL/AWERTLWhiteListManager.h>
#import <AWERTL/NSObject+AWERTLReloadBlock.h>
#import <AWERTL/NSString+AWERTL.h>
```

未使用 `use_frameworks!` 时，也可以按工程的头文件搜索路径写成 `#import "AWERTLManager.h"`。业务代码通常只需要上面这些公开头文件。

### 启动时接入

推荐顺序：

1. 配置需要跟随界面镜像的图片。
2. 读取业务已保存的语言，写入 `targetLayoutDirection`。
3. 再创建窗口、根控制器和页面。

AWERTL 不修改 `AppleLanguages`，也不保存目标方向。语言选择、持久化和文案刷新由业务负责。

```objc
static NSString * const AWERTLAppLanguageKey = @"app_language";

static BOOL AWERTLLanguageIsRTL(NSString *language)
{
    if (language.length == 0 || [language isEqualToString:@"system"]) {
        language = NSLocale.preferredLanguages.firstObject ?: @"en";
    }
    return [NSLocale characterDirectionForLanguage:language] == NSLocaleLanguageDirectionRightToLeft;
}

static void AWERTLApplySavedLanguage(void)
{
    NSString *language = [[NSUserDefaults standardUserDefaults] stringForKey:AWERTLAppLanguageKey] ?: @"system";
    BOOL isRTL = AWERTLLanguageIsRTL(language);
    [AWERTLManager sharedInstance].targetLayoutDirection = isRTL
        ? AWERTLLayoutDirectionRightToLeft
        : AWERTLLayoutDirectionLeftToRight;
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
    // 先于页面创建配置方向图，例如返回箭头、前进箭头。
    [AWERTLManager sharedInstance].flipImageNames = @[@"nav_back", @"chevron_forward"];
    AWERTLApplySavedLanguage();
    return YES;
}
```

Scene 生命周期下，把方向设置放在 `application:didFinishLaunchingWithOptions:`，确保它早于 `scene:willConnectToSession:options:` 里创建窗口：

```objc
- (void)scene:(UIScene *)scene
willConnectToSession:(UISceneSession *)session
      options:(UISceneConnectionOptions *)connectionOptions
{
    UIWindowScene *windowScene = (UIWindowScene *)scene;
    self.window = [[UIWindow alloc] initWithWindowScene:windowScene];
    self.window.rootViewController = [UINavigationController new];
    [self.window makeKeyAndVisible];
}
```

窗口创建后如果才写入目标方向，框架仍会刷新已有窗口；但启动瞬间可能先按旧方向显示一帧。因此启动阶段应尽量在建窗前完成配置。

| 目标值 | 镜像 | 原生布局方向 | 适用场景 |
| --- | --- | --- | --- |
| `AWERTLLayoutDirectionRightToLeft` | 开启 | 显式 RTL | 当前语言是阿语、希伯来语等 RTL 语言 |
| `AWERTLLayoutDirectionLeftToRight` | 关闭 | 显式 LTR | 当前语言是中文、英文等 LTR 语言，包括从 RTL 切回来 |
| `AWERTLLayoutDirectionSystem` | 关闭 | 恢复接管前设置 | 退出框架的显式方向管理 |

`System` 是默认模式，不会根据系统语言自动开启镜像。若应用支持“跟随系统语言”，业务应先解析当前实际语言，再传入 `RightToLeft` 或 `LeftToRight`。

iOS 17 及以上通过窗口的 `traitOverrides.layoutDirection` 管理原生方向，不修改 scene 或全局 `UIAppearance`。框架保存原有窗口覆盖，退出显式模式时恢复。iOS 15/16 没有窗口 trait 覆盖 API，显式 LTR 通过逐视图语义适配实现，并保留业务显式语义。管理器是进程级单例，所有业务窗口共用同一目标方向。系统键盘、状态栏和文本效果窗口不参与业务窗口镜像。

### 应用内切换语言

运行中切换语言时继续使用同一个入口，无需为方向更新重建窗口或根控制器。文案是否需要重建页面由业务决定。

```objc
- (void)switchAppLanguage:(NSString *)language
{
    [[NSUserDefaults standardUserDefaults] setObject:language forKey:AWERTLAppLanguageKey];

    BOOL isRTL = AWERTLLanguageIsRTL(language);
    // 同时处理已有窗口和后续新建窗口，页面不再单独设置方向 trait。
    [AWERTLManager sharedInstance].targetLayoutDirection = isRTL
        ? AWERTLLayoutDirectionRightToLeft
        : AWERTLLayoutDirectionLeftToRight;

    // 方向切换后刷新业务文案。也可以把这段逻辑放到 reload block 中。
    [self reloadLocalizedTexts];
}
```

一次切换只设置 `targetLayoutDirection`。不要随后再写 `enableRTL`，否则会退出刚设置的显式模式。也不需要再手动改窗口 / scene 的 layoutDirection、全局 `semanticContentAttribute` 或全局文本对齐。

主线程写入会同步刷新；后台写入会转到主线程。若短时间内连续写入，尚未执行的旧请求会被更新的请求取代。

### 配置方向图片

返回箭头、前进箭头这类带左右指向的图片，需要跟随界面一起镜像。普通封面、头像、商品图应保持正向。

`[UIImage imageNamed:]` 会自动记录资源名。把这些名字放进名单即可：

```objc
[AWERTLManager sharedInstance].flipImageNames = @[@"nav_back", @"list_arrow"];

UIImageView *backView = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"nav_back"]];
UIImageView *coverView = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"video_cover"]];
```

名单按赋值时的内容复制。请在给 `UIImageView` 设置图片之前配置名单。RTL 开启期间，主线程替换 `flipImageNames` 或 `delegate` 会刷新现有图片的镜像，不会触发业务 reload 回调。

网络图、绘制图或其他非 `imageNamed:` 来源，需要在赋给 image view 前手动写入名称：

```objc
UIImage *image = [self downloadBackImage];
image.awertl_imageName = @"nav_back";
self.backImageView.image = image;
```

`UIImageView` 在赋值时复制该名称。之后修改共享 `UIImage` 的 `awertl_imageName`，需要重新赋值才会生效。普通图和高亮图分别记录名称。读取最近一次传入的原始图片可用 `imageView.awerl_origin_image`；清空 `image` 后该属性为 `nil`。直接写 `awerl_origin_image` 只更新记录，不改变显示内容。

如果翻转规则无法用固定名单表达，可设置代理。代理返回值优先于名单；没有可用代理时回退到名单。代理由业务持有，管理器只保存弱引用。

```objc
@interface ImageDirectionPolicy : NSObject <AWERTLManagerDelegate>
@end

@implementation ImageDirectionPolicy
- (BOOL)AWERTLManager:(AWERTLManager *)manager shouldFlipImageWithName:(NSString *)name
{
    return [name hasPrefix:@"directional_"];
}
@end

self.imageDirectionPolicy = [ImageDirectionPolicy new];
[AWERTLManager sharedInstance].delegate = self.imageDirectionPolicy;
```

代理方法会在 UI 刷新期间同步调用，不要做耗时工作。代理内部规则改变，或弱引用代理释放后，对根视图调用刷新：

```objc
[self.window awertl_renewLayerTransformForceRecursively:YES];
```

也可以不走图片名，直接指定某个 image view 的策略：

```objc
self.backImageView.awertl_viewType = AWERTLViewTypeFlip;   // 强制跟随界面镜像
self.logoImageView.awertl_viewType = AWERTLViewTypeNormal; // 强制保持正向
self.backImageView.awertl_viewType = AWERTLViewTypeAuto;   // 恢复自动判断
```

`UIImageView` 换图不会清除显式设置。自动命中的方向图可以从 `awertl_viewType` 读到 `AWERTLViewTypeFlip`。

### 设置视图方向策略

大多数页面保持默认 `AWERTLViewTypeAuto` 即可。只有内容必须保持正向、必须镜像，或整棵子树要退出框架适配时，才需要显式设置。

```objc
// 视频画面保持正向。位置仍可能随祖先容器移动到 RTL 一侧。
self.playerView.awertl_viewType = AWERTLViewTypeNormal;

// 自定义方向图标跟随界面镜像。
self.disclosureView.awertl_viewType = AWERTLViewTypeFlip;

// 播放页、拍摄页整页都不做镜像，内部按原生方向布局。
self.view.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;

// 恢复默认自动策略。
self.playerView.awertl_viewType = AWERTLViewTypeAuto;
```

选择时可以按下面判断：

| 需求 | 建议类型 |
| --- | --- |
| 普通业务页，沿用框架默认规则 | `Auto` |
| 只保证当前内容正向，例如播放器画面、普通图片 | `Normal` |
| 当前内容需要镜像，例如方向箭头 | `Flip` |
| 整页或整个组件已经自行处理 RTL，或内容完全不能镜像 | `NormalWithAllDescendants` |
| 整棵子树都要镜像，包括文本和图片 | `FlipWithAllDescendants`，谨慎使用 |
| 明确跟随父视图 | `Inherit` |

`awertl_viewType` 的 getter 返回配置值或自动图片策略，不代表最终方向。最终方向读 `awertl_calculatedViewType`。`Normal` 只保证内容正向，位置仍可能被祖先镜像；它不等价于退出整棵子树的适配。父级 `WithAllDescendants` 优先于子视图自己的设置。

同一类第三方容器如果每页都要同样处理，可在创建页面前注册类级规则。子类规则优先于父类；传入 `Auto` 会移除该类规则。

```objc
[AWERTLWhiteListManager setAutomaticViewType:AWERTLViewTypeNormalWithAllDescendants
                               forViewClass:MyNativeContainer.class];

// 运行时改规则后，刷新已经显示的窗口。
[AWERTLWhiteListManager setAutomaticViewType:AWERTLViewTypeAuto
                               forViewClass:MyNativeContainer.class];
[self.window awertl_renewLayerTransformForceRecursively:YES];
```

实例显式设置优先于类规则。自定义 `UIView` 子类也可以覆盖 `awertl_automaticViewType`，作为 Auto 下的默认行为。

特殊兼容场景如果必须跳过父子抵消计算，可设置 `lm_awt_forceFlip_no_calculate = YES`。普通业务应优先使用 `awertl_viewType`。该开关可能与祖先反射抵消，并不保证屏幕上的内容一定反向。

### 兼容已经自行适配 RTL 的组件

系统键盘、状态栏、`SFSafariViewController`、图片选择器、商店页等会由框架自动保持正向。业务接入的第三方库如果已经用系统方案实现 RTL，需要主动退出镜像，避免二次翻转。

```objc
// 整个窗口都已按系统 RTL 适配。
self.window.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;

// 只有某个组件自行适配。
nativeContainer.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants;
```

进入这类子树后，内部 `leading/trailing` 和 SnapKit `directionalEdges` 随 UIKit 布局方向变化，`left/right` 仍表示物理边。跨镜像区域和原生区域的方向约束需要单独检查，不能把两侧当作同一个 LTR 容器。

业务显式 `semanticContentAttribute` 建议在开启 RTL 前设置。框架只接管未指定的值。接管后改成不同值会保留；同值写入无法识别为业务覆盖，关闭 RTL 时仍可能恢复为未指定。在镜像容器上直接强制 RTL，可能导致二次翻转。

### 刷新文案和自定义内容

方向切换时，框架会自动更新镜像、文本对齐和窗口方向。标题、按钮文案、依赖语言的图片等业务内容，需要自己刷新。可在任意 `NSObject` 上注册 reload block：

```objc
- (void)viewDidLoad
{
    [super viewDidLoad];

    __weak typeof(self) weakSelf = self;
    [self awertl_addReloadBlockForKey:@"localizedText" andExecuteIt:^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) {
            return;
        }
        self.titleLabel.text = NSLocalizedString(@"home_title", nil);
        [self.tableView reloadData];
    }];
}

- (void)dealloc
{
    [self awertl_removeReloadBlockForKey:@"localizedText"];
}
```

注意：

- 注册时会立刻执行一次回调。
- 同一个 key 再次注册会替换旧回调。
- 对象以弱引用登记到管理器；对象自己强持有 block，因此 block 内必须弱捕获 `self`。
- 离屏视图和普通 `NSObject` 也可以注册。
- 首次执行发生在调用线程；管理器触发的执行在主线程。更新 UI 时应在主线程注册。
- `awertl_removeReloadBlockForKey:` 只移除回调，不会撤销已经完成的 UI 更新。

如果某个离屏视图没有 reload block，但仍要在下次方向切换时参与刷新，可以手动登记：

```objc
[[AWERTLManager sharedInstance] registerUIElement:self.offscreenPreview];
```

登记是弱引用，不会立即刷新。窗口和 reload block 通常会自动登记，业务不必给每个普通视图都调用一次。

### 处理文本

`UILabel`、`UITextField`、`UITextView`、`YYLabel`、`TTTAttributedLabel` 在 RTL 下会自动改为 RTL 语义，并把业务设置的 Left / Right 对调。业务继续按原来的 LTR 习惯写对齐即可：

```objc
self.titleLabel.textAlignment = NSTextAlignmentLeft;
self.inputField.textAlignment = NSTextAlignmentLeft;
self.detailTextView.textAlignment = NSTextAlignmentLeft;
self.detailTextView.textContainerInset = UIEdgeInsetsMake(8, 12, 8, 16);
```

请保存并传入原始对齐值，不要把显示值读出来再写回去。框架内部从原始值换算显示值；把已经对调过的 Right 再赋一次，下次切换时会对不齐。Center、Justified 等显式值保持原规则。

阿语启动后，未指定或显式 LTR 的文本控件如果仍是 Natural，框架在显式 LTR 模式下会把显示值补偿为 Left。业务赋值时继续传 `NSTextAlignmentNatural` 即可。

混合方向文案里插入用户名、数字账号时，用 FSI/PDI 隔离，避免插入内容改变周围句子的方向：

```objc
NSString *name = [userName awertl_FSIString];
self.noticeLabel.text = [NSString stringWithFormat:@"%@ 关注了你", name];
```

如果需要强制整段文本按 RTL 或 LTR 解释，可以使用：

```objc
self.rtlLabel.text = [arabicTitle RTLString];
self.ltrLabel.text = [englishTitle LTRString];
```

`isRTLString` / `isLTRString` 只检查字符串是否已带 RLE / LRE 前缀，不检测语言本身。`awertl_FSIString` 每次调用都会再包一层，拼接显示字符串时调用一次即可。这些方法都不修改全局 RTL 状态。

### 编写布局

存量 Frame 布局和 Auto Layout 都可以继续用。普通镜像容器内，`left/right` 与 `leading/trailing` 都能工作：元素先按 LTR 排列，再随容器整体反射。新代码表示阅读顺序时优先 `leading/trailing`；物理轴含义继续用 `left/right`。切换方向不需要重建约束。

```objc
icon.translatesAutoresizingMaskIntoConstraints = NO;
title.translatesAutoresizingMaskIntoConstraints = NO;
[NSLayoutConstraint activateConstraints:@[
    [icon.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:16],
    [icon.centerYAnchor constraintEqualToAnchor:container.centerYAnchor],
    [icon.widthAnchor constraintEqualToConstant:24],
    [icon.heightAnchor constraintEqualToConstant:24],
    [title.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:8],
    [title.centerYAnchor constraintEqualToAnchor:icon.centerYAnchor],
    [title.trailingAnchor constraintLessThanOrEqualToAnchor:container.trailingAnchor constant:-16],
]];
```

Masonry 示例：

```objc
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

历史代码在不同约束之间混用物理边与方向边、控件之间互相引用时，可以继续使用。**同一条约束的两端不能混用物理边和方向边**，例如 `make.left.equalTo(other.mas_leading)`。UIKit 会抛出 `NSInvalidArgumentException`。应改成 `left = left` 或 `leading = leading`；元素间距使用 `left = right` 或 `leading = trailing`。

Frame 布局按 LTR 坐标书写即可：

```objc
backButton.frame = CGRectMake(16, 12, 24, 24);
titleLabel.frame = CGRectMake(48, 12, 200, 24);
```

镜像后，返回按钮会出现在屏幕右侧。判断实际显示位置时，用 `convertRect:toView:` 或 `convertPoint:toView:` 转换到窗口坐标，不要只看未转换的 `frame`。

直接按窗口宽度计算位置的控件，仍需自行避开系统安全区。页面内容优先使用 `safeAreaLayoutGuide` 或 `safeAreaInsets`。

### 处理安全区

在 iPhone Duo 等左右安全区不对称的窗口中，默认策略保留实际显示系统导航栏 / 标签栏的容器的物理方向，并镜像全宽内容页。隐藏系统栏的容器继承外层镜像方向。运行中隐藏或重新显示系统栏时，框架会在布局阶段更新相关子树。页面继续按安全区布局即可：

```objc
contentView.translatesAutoresizingMaskIntoConstraints = NO;
UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
[NSLayoutConstraint activateConstraints:@[
    [contentView.topAnchor constraintEqualToAnchor:safeArea.topAnchor],
    [contentView.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:16],
    [contentView.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-16],
    [contentView.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor],
]];
```

窗口镜像时，连续嵌套且显示系统栏的导航和标签栏容器设为 `Auto` 或 `Inherit` 都保持物理方向。例如显示两种系统栏的 `Tab → Navigation → Page` 中，默认只有页面镜像。将 Tab 的根视图显式设为 `Normal` 后，继承方向的页面也会立即恢复正向。隐藏栏的容器按继承策略处理，业务显式视图策略仍优先。

补偿通过控制器的 `additionalSafeAreaInsets` 实现，只作用于占满窗口宽度的控制器。非全宽页面（sheet、popover、分栏中的窄栏）沿用 UIKit 原生安全区。

镜像期间，`additionalSafeAreaInsets` 的读值包含框架的水平补偿。业务读写时遵守：

- 读取后只修改 `top`、`bottom` 再写回是安全的。
- 写入的某条水平边与当前读值相同时，视为未修改，框架保留补偿。
- 要设置新的水平边距，直接写入业务原值。不要在读值上 `+=`，否则补偿会被重复叠加。

```objc
// 只改垂直边：可以基于当前读值修改。
UIEdgeInsets insets = self.additionalSafeAreaInsets;
insets.top = 8;
insets.bottom = 12;
self.additionalSafeAreaInsets = insets;

// 设置水平边：写入业务原值，不要在补偿后的读值上累加。
insets = self.additionalSafeAreaInsets;
insets.left = 16;
insets.right = 16;
self.additionalSafeAreaInsets = insets;
```

关闭镜像、页面不再占满窗口宽度，或左右安全区恢复对称时，框架会移除补偿。

限制：

- 显示系统栏的导航和标签栏容器在左右不对称窗口里保持物理方向，其中的 `UINavigationBar` 和 `UITabBar` 改用系统原生 RTL 布局。该策略目前不区分容器是否占满窗口，嵌在 sheet 或 popover 内且显示系统栏的导航容器同样适用。
- 补偿量取自窗口左右安全区之差，容器自身贡献的额外左右边距不计入。

### 处理变换、动画和截图

镜像期间，`layer.affineTransform` 返回业务变换，`layer.transform` 返回含镜像的实际矩阵。普通位移、缩放继续按业务值设置即可：

```objc
self.badgeView.transform = CGAffineTransformMakeScale(0.8, 0.8);
self.badgeView.transform = CGAffineTransformIdentity;
```

需要增量调整 3D 变换时，保存业务矩阵，在它的基础上计算后再赋值，不要用读出的实际矩阵继续叠加：

```objc
CATransform3D business = CATransform3DIdentity;
business = CATransform3DRotate(business, angle, 0, 1, 0);
self.cardView.layer.transform = business;
```

把 `layer.transform` 读出的实际矩阵原样写回会被忽略，避免把已有反射再次当成业务值。框架会处理 `CABasicAnimation` 和数值型 `CAKeyframeAnimation` 的 `transform.scale.x` 与 `transform.scale`。统一缩放会拆成分轴动画，`animationForKey:` 可能返回 `CAAnimationGroup`，读取前请判断类型。

`renderInContext:` 截图和 `snapshotViewAfterScreenUpdates:` 快照会由框架补偿镜像，业务按原有截图接口调用即可。

### 手动刷新与排查

下面这些情况需要业务主动刷新，因为框架不会自动感知：

- 运行时修改了类级规则
- 图片代理的内部状态变了，或代理已释放
- 业务改了显式 `semanticContentAttribute`
- 希望立刻按当前图片、类型重新计算整棵子树

```objc
[self.window awertl_renewLayerTransformForceRecursively:YES];
```

`YES` 会无条件遍历全部后代；`NO` 仅在类型或相关原生语义变化时继续向下。该方法重算策略、变换和文本方向，不执行 reload block，也不重建约束。应用语言方向切换只需设置 `targetLayoutDirection`。

排查显示问题时，可以按这个顺序看：

```objc
NSLog(@"enableRTL=%d direction=%ld",
      [AWERTLManager sharedInstance].enableRTL,
      (long)[AWERTLManager sharedInstance].targetLayoutDirection);
NSLog(@"viewType=%lu calculated=%lu",
      (unsigned long)view.awertl_viewType,
      (unsigned long)view.awertl_calculatedViewType);

CGRect screenRect = [view convertRect:view.bounds toView:view.window];
NSLog(@"screenRect=%@", NSStringFromCGRect(screenRect));
```

常见现象和处理：

| 现象 | 处理 |
| --- | --- |
| 返回箭头没有跟着界面反向 | 把资源名加入 `flipImageNames`，或给该 `UIImageView` 设置 `Flip` |
| 头像、封面被镜像 | 确认图片名不在翻转名单中；必要时设为 `Normal` |
| 播放器、相机页整体反了 | 页面根视图设为 `NormalWithAllDescendants` |
| 第三方 RTL 组件出现二次翻转 | 容器设为 `NormalWithAllDescendants` |
| 文案没更新 | 注册 reload block，或在语言切换后主动刷新 |
| 文本左右对不齐 | 重新传入原始 `textAlignment`，不要回写显示值 |
| 约束崩溃 | 检查同一条约束是否混用了 `left` 与 `leading` |
| 安全区左右留白不对 | 用 safe area 布局；写 `additionalSafeAreaInsets` 时不要累加水平补偿 |

### 从旧接入迁移

**`enableRTL`** 继续只控制镜像和组件适配，不会把原生窗口方向切换为所选语言的方向。直接写入它会退出显式方向模式；此时 `targetLayoutDirection` 为 `System`，镜像由本次写入的 `enableRTL` 决定。

应用内语言切换应把 `enableRTL = isRTL` 换成 `targetLayoutDirection`，并移除只用于同步方向的业务窗口 / scene trait、全局语义和全局文本对齐补丁。业务特殊组件的显式语义和视图策略仍可保留。仅需要镜像开关的旧接入方式可以继续使用 `enableRTL`：

```objc
// 旧方式：只开关镜像。
[AWERTLManager sharedInstance].enableRTL = YES;

// 新方式：按应用语言设置目标方向。
[AWERTLManager sharedInstance].targetLayoutDirection = AWERTLLayoutDirectionRightToLeft;
```

**Masonry** 已移除全局 Hook。请删除旧的 `Masonry+AWERTL.h` 导入和手动调用 `[AWERTLMasonryAdaption awertl_load]`。关闭 AWERTL 或进入原生 RTL 子树时，`leading/trailing` 及对应的 Margin 属性现在遵循 UIKit 的布局方向。若旧代码依赖固定的物理边，请显式使用 `left/right` 或 `leftMargin/rightMargin`。

### 接入检查清单

- 已通过 CocoaPods 引入 AWERTL，部署目标不低于 iOS 15。
- 启动时先配置 `flipImageNames` 或图片代理，再设置 `targetLayoutDirection`，然后创建窗口。
- 语言由业务保存；每次启动都重新写入目标方向。
- 应用内切换语言只写 `targetLayoutDirection`，没有紧接着写 `enableRTL`。
- 方向箭头会翻转，封面和头像保持正向。
- 播放器、相机、已自行适配 RTL 的页面或组件设置了合适的 `awertl_viewType`。
- 需要随语言变化的文案通过 reload block 或语言切换回调刷新。
- 文本对齐传入的是业务原值。
- 约束没有在同一条约束两端混用 `left` 与 `leading`。
- 全宽页面使用 safe area 布局；修改水平 `additionalSafeAreaInsets` 时写入业务原值。

## 回归测试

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

![普通界面](README/IMG_4762.jpg)

下图为 RTL 界面

![普通界面](README/IMG_4763.jpg)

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

## 视图类型示意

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
    
    ![inherit](README/inherit.png)

2. AWERTLViewTypeNormal

    内容保持正向，例如文本、普通图片、视频播放器；位置仍受祖先镜像影响。父级 WithAllDescendants 策略优先。
    
    ![normal](README/normal.png)
    
3. AWERTLViewTypeFlip

    内容镜像，例如带左右方向指示性的图片。父级 WithAllDescendants 策略优先。
    
    ![flip](README/flip.png)
    
4. AWERTLViewTypeNormalWithAllDescendants

    当前视图及全部后代保持正向，停止框架的文本适配，交给原生方向布局；适用于已自行适配 RTL 的组件。祖先的 WithAllDescendants 策略仍优先。
    
    ![normal_wad](README/normal_wad.png)
    
5. AWERTLViewTypeFlipWithAllDescendants

    当前视图及全部后代镜像，包括文本和图片，谨慎使用。祖先的 WithAllDescendants 策略仍优先。
    
    ![flip_wad](README/flip_wad.png)
    
    
## FAQ

Q: 项目里 left 和 leading 混用，需要恢复 Masonry Hook 吗？

A: 框架管理的普通镜像容器内，不同合法约束的混用及控件交叉引用不需要 Hook。同一条约束的两端混用（如 left = leading）需要修正。原生子树和业务显式 RTL 区域保留 UIKit 的方向语义，不能承诺两种属性等价。

Q: 接入了一个已经用系统方案实现了 RTL 的第三方库，如何兼容？

A: 整个页面已经适配时，设置 `window.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants`。零散的组件可以在容器视图上设置同样的属性，或使用类级规则。具体写法见“兼容已经自行适配 RTL 的组件”。
