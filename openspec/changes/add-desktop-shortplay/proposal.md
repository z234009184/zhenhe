# Proposal

## Why

桌面短剧入口和原生播放能力均缺失，移动端布局也不适合鼠标键盘与大屏。用户已批准三桌面平台的在线短剧适配方案并明确要求实施。

## What Changes

- macOS、Windows、Linux 开启短剧，提供目录、搜索、分享识别、播放、选集、弹幕、历史与断点续播。
- 大屏视频加右侧选集，窄窗口折叠，提供鼠标与键盘操作及窗口全屏恢复。
- 桌面 MediaKit 后端复用现有依赖；移动原生播放保持兼容。
- 本期桌面不提供离线下载、原生预热或系统续播卡。

## Capabilities

### New Capabilities
- `desktop-shortplay`: 桌面在线短剧及响应式观看体验。

### Modified Capabilities

无已归档主规格需要修改。

## Impact

影响短剧 Controller/View/Binding、平台门禁、AppSession 历史注册与内部播放接口。保留现有红果数据源改动、存储格式和移动端插件，不修改 Supabase、不升级依赖、不执行正式发布。
