# Proposal

## Why

Danbo 目前只有部分控件在 iOS 26 及以上使用原生液态玻璃，其余平台和页面的视觉层次不一致。需要在保留现有配色、导航和业务行为的前提下，建立可分批验收的全平台视觉体系。

## What Changes

- 为 Android、iOS 26 以下、macOS、Windows 和 Linux 的导航与交互控件引入统一液态玻璃视觉；iOS 26 及以上继续使用原生效果。
- 保留八套主题及明暗模式、现有页面结构和媒体内容的清晰底面；统一圆角、间距、文字层次、焦点与反馈。
- 按认证页面、应用框架、浏览、媒体、个人设置、其余页面分批推进，每批等待人工设备验收。
- 建立项目级设计规则、性能分级和降级准则。
- 不改变业务接口、持久化格式、Supabase、播放器后端或 Web 支持范围。

## Capabilities

### New Capabilities

- `cross-platform-liquid-glass`: 跨平台视觉分流、主题一致性、性能约束和分批验收。

### Modified Capabilities

无。

## Impact

- 涉及 `lib/main.dart`、主题系统、共享 UI、各功能模块视图及项目规则。
- 依赖新增 `liquid_glass_widgets` 并升级 `adaptive_platform_ui`；需核对 lockfile、Apple SPM/CocoaPods 和平台生成文件。
- iOS 最低版本维持当前 15.0；播放器仅在后续媒体批次调整操作层视觉，不改播放生命周期。
