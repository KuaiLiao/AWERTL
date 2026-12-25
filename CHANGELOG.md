# 更新日志

本文件记录 AWERTL 的版本改动。格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

当前仓库维护线从 ByteDance 开源的 `1.0.0` 继续演进。`1.2.0`、`1.3.0` 已打 `v*` 标签并发布到 GitHub Releases；`1.0.0`、`1.1.0` 以 podspec 版本为准，本仓库未单独打标签。

## [Unreleased]

### 变更

- 文档配图目录由 `readme/` 调整为 `README/`。
- README 补充框架整体架构、实现原理，以及按接入顺序编写的使用方法。

## [1.3.0] - 2026-12-26

对应标签 `v1.3.0`，GitHub Release：[v1.3.0](https://github.com/KuaiLiao/AWERTL/releases/tag/v1.3.0)。

### 新增

- 增加 `AWERTLManager.targetLayoutDirection`，用于应用内语言切换：
  - `AWERTLLayoutDirectionRightToLeft`：开启镜像，并显式使用 RTL。
  - `AWERTLLayoutDirectionLeftToRight`：关闭镜像，并显式使用 LTR，适用于从阿语切回中文、英文等语言。
  - `AWERTLLayoutDirectionSystem`：关闭镜像，恢复框架接管前的窗口方向设置。
- iOS 17 及以上通过窗口 `traitOverrides.layoutDirection` 管理原生方向，不修改 scene 或全局 `UIAppearance`。退出显式模式时恢复原有窗口覆盖。
- iOS 15/16 没有窗口 trait 覆盖 API，显式 LTR 改为逐视图处理未指定语义，并保留业务显式方向。
- 针对 iPhone Duo 等左右安全区不对称窗口：
  - 窗口记录左右安全区之差。
  - 实际显示系统栏的导航、标签容器保持物理方向，其中的 `UINavigationBar` / `UITabBar` 使用系统原生 RTL。
  - 全宽内容页按与父控制器的方向差，通过 `additionalSafeAreaInsets` 补偿水平安全区。
- README 补充启动配置、语言切换、`enableRTL` 迁移说明，以及 Duo 安全区读写约定。

### 变更

- 应用内语言切换的主入口改为 `targetLayoutDirection`。继续只开关镜像时，仍可使用 `enableRTL`。
- 直接写入 `enableRTL` 会退出显式方向模式，恢复框架接管前的窗口方向设置。
- Duo 适配改为按“系统栏是否显示”决定容器是否保持物理方向。隐藏系统栏后，自定义底栏、竖栏等兄弟视图会继续跟随镜像。

### 修复

- 修复 iPhone Duo 开启 RTL 后，右侧竖栏和摄像头对应的安全区被镜像到左侧，造成额外留白的问题。
- 修复 Duo 上切换 RTL 时，内容页错误继承导航/标签容器反向抵消方向的问题。
- 修复安全区变化、页面方向变化后补偿未及时刷新的问题。
- 修复挂载后动态隐藏或重新显示系统导航栏时，镜像和安全区未同步更新的问题。
- 进程以阿语启动后，显式 LTR 模式下把未指定或显式 LTR 文本控件的 Natural 对齐补偿为 Left；离开该模式后按保存的原值恢复。

### 测试

- 补充 Duo 安全区、系统栏显隐、目标方向往返、窗口 trait 恢复、新建窗口继承方向，以及旧 `enableRTL` 入口的回归用例。
- 补充阿语启动下显式 LTR 的 Natural 对齐专项测试。

## [1.2.0] - 2026-12-22

对应标签 `v1.2.0`，GitHub Release：[v1.2.0](https://github.com/KuaiLiao/AWERTL/releases/tag/v1.2.0)。

### 新增

- 增加 `AWERTLWhiteListManager setAutomaticViewType:forViewClass:`，支持按 `UIView` 子类配置默认镜像策略。
- 增加基于 tag 的 GitHub Release 工作流。发布标签格式为 `vX.Y.Z`。
- 补充 Auto Layout、SnapKit 与真实 Masonry 的布局回归测试，以及方向切换、图片策略、动画和文本恢复等用例。
- README 补充原生布局混用规则、Masonry 迁移说明和回归测试步骤。

### 变更

- 最低支持版本保持 iOS 15。
- 用库内私有 runtime Hook 替换 `RSSwizzle` 依赖，并统一由 `AWERTLAutoLoad +load` 安装适配。
- 布局方向改由 `UIView` 管理，实际镜像仍由 `CALayer` 完成；不再改写第三方布局框架生成的约束。
- 普通镜像容器内，`left/right` 与 `leading/trailing` 可在不同约束中混用。同一条约束两端仍不能混用物理边和方向边。
- `flipImageNames` 改为 copy 保存。RTL 开启期间替换名单或代理，只刷新已有图片视图，不触发业务 reload 回调。
- `UIImageView` 在赋值时分别快照普通图和高亮图名称，避免共享 `UIImage` 事后改名影响已有视图。
- 文本控件保存业务传入的原始对齐值，显示值单独换算，避免多次开关 RTL 后重复翻转。
- podspec 的 source tag 改为 `v#{version}`，与发布标签一致。
- 公开头文件注释改为更完整的接口说明。

### 修复

- 修复 Scene 窗口、控件状态和动画在关闭 RTL 后无法完整恢复的问题。
- 修复 Hook 重入，以及内容变化、方向切换过程中 RTL 状态丢失的问题。
- 修复原生 RTL 子树被二次翻转的问题。`NormalWithAllDescendants` 区域改为按原生方向布局。
- 修复 `CAKeyframeAnimation` 及嵌套动画组中的缩放动画未跟随镜像的问题。统一缩放会拆成分轴动画。
- 修复 `TTTAttributedLabel`、`UILabel` 在解码或刷新时把已适配的显示对齐再次翻转的问题。
- 移除无效的全局 `UIAppearance` 方向写入，改为实例级语义控制。
- 后台写入 `enableRTL` 时转到主线程执行；尚未执行的旧请求可被更新的写入取代。

### 移除

- 移除对 `RSSwizzle` 的依赖。
- 移除 Masonry 全局 Hook，以及 `Masonry+AWERTL.h` / `AWERTLMasonryAdaption`。升级后请删除旧导入和手动 `awertl_load` 调用。旧 Hook 曾掩盖 `left = leading` 这类非法约束，升级时需要一并修正。

### 迁移提示

- 关闭 AWERTL 或进入原生 RTL 子树后，`leading/trailing` 及对应 Margin 属性遵循 UIKit 布局方向。若旧代码依赖固定物理边，请显式改用 `left/right` 或 `leftMargin/rightMargin`。
- 语言切换仍使用 `enableRTL`。应用目标方向接口在后续 `1.3.0` 提供。

## [1.1.0] - 2026-11-10

本版本未打独立 tag。对应提交包括 `903229a`、`7f71c31`、`05df3a0`。

### 新增

- 同步 `AWERTL_Ext` 的 RTL 增强。
- 增加 `AWERTLAutoLoad`，集中安装各类适配，避免依赖 category `+load` 顺序。
- 增加 `AWERTLManagerDelegate`，可动态决定图片是否翻转；代理优先于 `flipImageNames`。
- 增加 `shouldFlipImageWithName:`。
- 增加 `NSString awertl_FSIString`，用 FSI/PDI 隔离插入文本的方向。
- 增加 `lm_awt_forceFlip_no_calculate`，供特殊视图跳过父子镜像抵消计算。
- 增加 `UIImageView.awerl_origin_image`，记录最近一次赋给 `image` 的原始图片。
- 自动免翻转名单新增 `LottieAnimationView`、`RCTRootView`。
- 补充回归测试和扩展功能文档。

### 变更

- 最低支持版本由 iOS 8.0 提升到 iOS 15.0。
- podspec 源仓库改为 `https://github.com/KuaiLiao/AWERTL.git`。
- `registerUIElement:` 参数由 `UIView *` 放宽为 `id`，普通 `NSObject` 也可参与方向切换刷新。
- 导航控制器与集合视图固定使用 LTR 语义，由图层镜像处理方向。
- `UITextView` 设置 `textContainerInset` 时按当前方向交换左右边距。
- 动画组中的缩放动画、运行中的缩放动画会跟随基础镜像变换更新。
- reload block 覆盖尚未加入窗口的视图和普通 `NSObject`，注册对象使用弱引用并去重。
- YYLabel 适配不再在测量尺寸时反复设置文本对齐。
- 源码注释译为英文。

### 修复

- 修复图片翻转、文本边距、动画和 reload 在方向切换后状态不完整的问题。

## [1.0.0] - 2019-08-14

ByteDance 开源初始版本。对应提交 `d3b07b2`。CocoaPods 公开版本停留在这一版。

### 新增

- 提供基于窗口水平镜像的 RTL 适配方案，Frame 布局和 Auto Layout 都可继续按原方式编写。
- 提供 `AWERTLManager.enableRTL`、`flipImageNames`。
- 提供 `UIView.awertl_viewType`，支持 Auto / Inherit / Normal / Flip / NormalWithAllDescendants / FlipWithAllDescendants。
- 适配 `UILabel`、`UITextField`、`UITextView`、`UIImageView`、`YYLabel`、`TTTAttributedLabel`。
- 对系统键盘、状态栏、Safari、图片选择器等已自行处理 RTL 的页面保持正向。
- 提供 Masonry 适配、reload block，以及 `RTLString` / `LTRString` 文本方向包装。
- 提供 Example 工程和接入说明。

[Unreleased]: https://github.com/KuaiLiao/AWERTL/compare/v1.3.0...HEAD
[1.3.0]: https://github.com/KuaiLiao/AWERTL/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/KuaiLiao/AWERTL/compare/05df3a0...v1.2.0
[1.1.0]: https://github.com/KuaiLiao/AWERTL/compare/d3b07b2...05df3a0
[1.0.0]: https://github.com/KuaiLiao/AWERTL/commit/d3b07b2088b6c0ceb451e7204c89faac8ab928db
