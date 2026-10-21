## Context

现有入口位于 `lib/app/common/video_player/player_widget.dart` 和直播页，最终由 `PlayerController.startDLNAProjection()` / `LiveController.startDLNAProjection()` 创建 `DLNAController`。`lib/app/common/video_player/dlna_controller.dart` 同时拥有 UI、SSDP 发现和投送逻辑，调用 `setUrl()`、`play()` 后立即提示成功，没有确认接收端状态；媒体请求头也没有传递给电视。普通播放器当前 URL 状态由 `PlayerController.curPlayUrlForShotScreen` 持有，直播 URL 由 `LiveController` 持有，播放器后端由 `AppSession.playerType` 和 `switchPlayer()` 统一管理。

本变更横跨普通视频、直播、平台插件、局域网 HTTP 服务和应用生命周期。当前最低 iOS 13、Android minSdk 24，Apple 依赖保持 CocoaPods；不得改变签名、entitlement、Supabase 或业务数据。

## Goals / Non-Goals

**Goals:**

- 用一个应用级状态所有者统一编排 AirPlay、Android 原生 DLNA 和 Dart DLNA。
- 通过顺序降级、真实状态确认和本地媒体代理提高普通影视与直播投屏成功率。
- 保留播放器唯一投屏按钮，并在同一弹窗内呈现平台能力。
- 保证扫描、投送、播放器切换、代理和后台资源均可取消且对称释放。

**Non-Goals:**

- 不增加 Google Cast、Miracast、闭源 SDK、媒体转码或远程诊断服务。
- 不枚举 AirPlay 设备，不用插件额外创建 AVPlayer。
- 不承诺 iOS DLNA 本地代理在后台长期运行。

## Decisions

### 应用级 CastService 是唯一会话所有者

在 `lib/app/services/` 新增 `CastService`，由 `AppSession.initService()` 按现有服务顺序初始化。View 仅渲染状态，普通视频和直播 Controller 仅提供 `CastMediaRequest`、本地暂停/恢复以及进度回调。服务使用 generation token 使旧发现、旧连接和旧状态轮询自然失效；清理顺序固定为停止轮询、停止远端会话、停止 Provider 发现、释放平台资源、关闭代理、清空状态。

备选方案是扩展现有 `DLNAController`，但它会继续混合 UI、协议和生命周期，也无法安全支持多个 Provider，因此不采用。

### Provider 严格按平台顺序运行

- iOS：系统 `AVRoutePickerView` 优先，`dlna_dart 0.1.1` 提供其他 DLNA 设备。
- Android：受控 Android-only `media_cast_dlna 0.3.1` 优先；初始化失败、无设备或明确的 SOAP 兼容错误后，完整释放 jUPnP 与 MulticastLock，再启动 `dlna_dart 0.1.1`。
- 桌面端：只启用 `dlna_dart 0.1.1`。

两个 DLNA 扫描器不得并发。设备按 UDN 优先、标准化控制端点与名称其次去重；设备记录 Provider，活动会话只由发现该设备的 Provider 控制。URL、MIME 和解码失败进入代理回退而不是更换 Provider。

`media_cast_dlna` 以仓库内受控副本接入，移除无实现的 iOS 平台声明和非必要定位权限，补显式 MIME/HLS 支持；`flutter_to_airplay` 仅保留路由选择器，移除自带播放器和 Mux 依赖。依赖均精确锁定，Flutter SPM 保持关闭。

### AirPlay 复用现有 AVFoundation 播放器

标准播放器直接展示系统路由按钮。FVP/MediaKit 下先显示“切换到系统播放器后使用 AirPlay”，由用户确认后保存 URL、剧集和进度，通过 `AppSession.switchPlayer()` 切到标准播放器并恢复，再由用户打开系统路由选择器。系统选择器关闭不等同于成功，不自动关闭 Danbo 弹窗。

### 直接投送优先，本地代理按失败启动

`CastMediaRelay` 默认不启动。服务先以明确 MIME/DIDL 投送原始 URL并在 15 秒内等待 `PLAYING` 或普通视频进度增长；如果媒体需要请求头、重定向、HLS 重写，或接收端未真实起播，则绑定局域网 IPv4 随机端口并重试一次。

代理 URL 包含每次会话随机令牌，并限制接收端地址；支持 HEAD/GET、Range/206、HLS 主从列表、相对 URL、KEY、MAP、MEDIA、I-FRAME、查询参数、重定向和直播刷新。代理不转码、不整片持久化。Android 仅在代理活动且应用退到后台时启动 dataSync 前台服务；会话结束、网络丢失或超时立即停止。iOS DLNA 代理只保证前台。

### 成功由接收端状态决定

投送执行 SetAVTransportURI → Play → 状态观察。只有接收端进入 PLAYING，或普通视频位置开始增长，才暂停本地播放器并提示成功。失败时保持或恢复本地播放。停止普通视频投屏时写回最后可用位置；直播不 Seek。

### 诊断仅本地、脱敏、有限

内存环形列表保留最近投屏尝试，记录平台、协议、Provider、媒体类别、MIME、直连/代理、耗时、HTTP 状态类别、UPnP 错误码和失败阶段。禁止保存完整 URL、Header、Cookie、Token、设备名和完整 IP，不引入 Supabase schema 或远程上传。

## Risks / Trade-offs

- [国产电视 DLNA 实现差异大] → 原生/Dart Provider 顺序降级、真实状态确认和多品牌真机矩阵。
- [第三方插件维护时间短或平台声明不准确] → 使用受控精简副本、精确版本、审查 merged manifest/Pods/依赖树。
- [HLS 重写遗漏标签造成播放失败] → 解析 URI 属性与行级 URI，覆盖主从列表、密钥、Map、字幕、查询参数和直播测试。
- [局域网代理扩大可访问面] → 随机令牌、接收端限制、随机端口、无目录列表、会话结束即关闭。
- [播放器切换产生竞态或进度丢失] → 复用现有全局切换入口，使用 generation token，并在恢复完成前禁用重复操作。
- [Android 后台限制中断代理] → 仅按需使用前台服务并提供停止通知；明确验证 Android 15 时限行为。

## Migration Plan

1. 先引入统一模型、服务和 Dart DLNA 适配器，保留现有投屏 UI 行为作为回滚基线。
2. 接入 Android 原生 Provider，再启用本地代理和 iOS AirPlay。
3. Provider 优先级集中配置；若原生 Provider 回归，可切回 Dart Provider，无业务数据迁移。
4. 不迁移持久化数据；卸载受控插件副本即可恢复旧依赖组合。

## Open Questions

无。设备成功率需要在实施后的真实电视矩阵中形成最终证据。
