## Why

现有投屏仅依赖 `dlna_dart 0.1.0`，设备发现、媒体地址兼容和真实播放状态确认均较弱，已出现“能找到设备但电视无法播放”的用户反馈。需要以统一入口、多协议与可控降级提高国产电视、AirPlay 设备以及带请求头媒体地址的投屏成功率。

## What Changes

- 保留播放器现有唯一“投屏”按钮，在统一弹窗中按平台提供 AirPlay 与 DLNA 能力。
- 新增应用级投屏服务、统一设备/媒体/会话模型以及可替换 Provider 接口。
- iOS 使用系统 AirPlay 路由选择器作为首选，并保留 DLNA；非 AVFoundation 播放后端由用户确认后切换到系统播放器。
- Android 以原生 jUPnP DLNA Provider 为首选，以 `dlna_dart` 为顺序降级，确保两个发现引擎不并发运行。
- 为普通影视和直播增加媒体地址预检、本地局域网代理、HLS 重写、Range 请求以及请求头转发能力。
- 以电视进入真实播放状态作为成功条件，并增加脱敏的本地诊断摘要。
- 不引入闭源商业 SDK、Google Cast、Miracast、音视频转码、远程埋点或后端数据变更。

## Capabilities

### New Capabilities

- `multi-protocol-casting`: 统一投屏入口、平台 Provider 编排、AirPlay/DLNA 会话状态与可靠性回退。
- `casting-media-relay`: 面向 DLNA 接收端的安全局域网媒体代理、HLS 重写、Range 和后台生命周期。
- `casting-diagnostics`: 脱敏投屏尝试记录、失败阶段分类与本地诊断摘要。

### Modified Capabilities

无。当前仓库尚无已归档的投屏规范。

## Impact

- 播放器：影响普通视频、短剧、直播的投屏入口、本地暂停/恢复、播放后端切换和生命周期。
- 共享服务：新增全局投屏服务和本地媒体代理，不向 `AppSession` 堆叠具体协议逻辑。
- 依赖：精确升级 `dlna_dart`，引入受控精简的 Android-only `media_cast_dlna` 和 iOS AirPlay 路由选择器实现。
- 平台工程：Android 增加受控 jUPnP 服务与按需前台服务；iOS 保持 CocoaPods、iOS 13、现有签名和 entitlement 不变。
- 持久化与后端：不修改用户业务数据、Supabase schema 或 API；仅在本地内存中保留有限脱敏诊断。
