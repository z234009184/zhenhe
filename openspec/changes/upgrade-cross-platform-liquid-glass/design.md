# Design

## Context

`lib/main.dart` 使用 `GetMaterialApp`、`ThemeManager` 和 `AppAppearanceScope`；`lib/app/common/liquid_glass_widget.dart` 目前按 `AppUtil.isNativeLiquidGlassAvailable()` 分流，但普通容器在 iOS 26 上没有原生玻璃，在其他平台也只是半透明外观。根页面另有独立底栏和宽屏侧栏。项目现为 Flutter 3.44.9、iOS 最低 15.0。

## Goals / Non-Goals

**Goals:** 用一个平台判断和一套主题令牌驱动可复用的导航及交互控件；按批次迁移视图并测量性能。

**Non-Goals:** 不重排信息架构、不让列表卡片或播放器画面普遍玻璃化、不升级 Flutter、不修改 Web 支持或业务状态所有权。

## Decisions

1. 在 `AppUtil` 的现有系统版本判断之上建立 UI 分流；iOS 26+ 使用 `adaptive_platform_ui` 1.0.1，其他平台使用 `liquid_glass_widgets` 1.7.2。保持 `GetMaterialApp`；后续框架批次在其 `builder` 接入 `AdaptiveToolbarHost`，不切换应用路由体系。认证页面先使用统一封装验证两条路径。
2. 新增共享的玻璃主题与控件封装，将 `ThemeManager.currentColorScheme` 作为页面与强调色真源。认证控件的玻璃底色采用中性深色半透明表面，避免主题主色在输入框和按钮上形成不透明色块；既有泛用 `LiquidGlassWidget` 按使用职责逐处迁移，避免全局替换。
3. Flutter 路径默认 `standard`，长列表和高密度区域使用 `minimal`，仅固定导航层可选 `premium`。先记录目标设备基线，在 Profile 模式比较；本轮不启用尚属实验性的自动质量调节。
4. 第一批先改认证视图及其共享控件；随后分别推进框架、浏览、媒体、个人设置和其余页面。每批提交页面截图、检查清单和性能结果，用户确认后才进入下一批。现有 `upgrade-music-experience` 活动变更中的音乐视图放到媒体批次，避免在第一批交叉修改。
5. 在 `AGENTS.md` 留下简短强制规则，具体色彩、层次、控件映射和特殊页面用法放在 `docs/design/liquid_glass.md`，供后续页面直接沿用。

## Risks / Trade-offs

- 新版 `adaptive_platform_ui` 固定工具栏改变导航层级 → 框架批次单独验证返回、手势、弹窗、键盘与 iOS 26 真机布局；第一批不主动开启固定工具栏。
- 两套渲染器不可能像素完全相同 → 用相同主题、尺寸和交互语义维持产品一致性，接受平台渲染差异。
- 着色器和模糊造成滚动耗时 → 只用于交互层，测得回退到 `minimal`；不把低成本模式误当成无玻璃。
- `liquid_glass_widgets` 不提供 Material 祖先 → 与现有 `GetMaterialApp.builder` 合成时检查文字渲染与弹层祖先关系。

## Migration Plan

逐批修改共享封装及目标视图；每批保留可独立运行的未迁移页面。依赖版本在 `pubspec.yaml` 和 lockfile 锁定，核对 Apple 依赖管理与其他平台生成文件。若首批无法满足功能或性能验收，可回退该批 UI 与依赖变更，不涉及用户数据迁移。
