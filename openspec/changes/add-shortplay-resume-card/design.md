# 实现设计

## Context

目标见 `proposal.md`。已核对的现状：

- `Routes.SHORTPLAY_PLAYER` → `ShortplayPlayerBinding` → `ShortplayPlayerRouteController` → `ShortplayPlaybackController` → `third_party/danbo_shortplay_native` 为新模块链路；旧 `short_video` 是不同实现。
- Route Controller 继承 `ShortplayValidationController`，后台调用 `onBackground()` 暂停原生播放器，前台调用 `onForeground()` 按 `_wantedPlay` 恢复；同时释放下一集预备槽、清理预热、保存进度并协调定时停止。
- `_recordSnapshot()` 已要求真实首帧、渲染集与选中集一致、非忙碌/清理状态；`ShortplayLibraryService` 保存按身份分区的记录及写入日志，`ShortplayPlayerRequest` 接收明确集数和断点。历史关闭时不应绕过现有策略。
- `MediaPlaybackCoordinator` 已通过 `audio_service 0.18.19` 为视频、音乐和阅读提供系统媒体会话。不能把短剧续播卡片实现为第二个音频服务；现有系统 Play 动作也不能绕过后台暂停。
- `ios/Runner/AppDelegate.swift` 使用 `FlutterImplicitEngineDelegate`，`Info.plist` 使用 `FlutterSceneDelegate`，当前无 Widget Extension/续播 URL scheme。必须覆盖 Scene 冷启动与已运行 URL，不只实现旧 AppDelegate 回调。
- Android `MainActivity` 继承 `AudioServiceActivity`，使用 `singleTop`；当前无续播 Intent 处理和显式 `POST_NOTIFICATIONS` 声明。
- 真实 iOS 工程当前部署配置为 15.0，区别于用户提供规范的旧基线 13.0；本变更保留现有值，仅扩展设置 16.2，不做主 App 最低版本调整。
- 现有短剧活动变更仍含设备验收未勾选项；本变更不补记完成，也不打开正式入口门禁。

## Goals / Non-Goals

**Goals:** 卡片是系统展示与恢复入口，播放器和本地历史仍是唯一播放状态来源；两端点击后都在 App 前台恢复。

**Non-Goals:** 不修改短剧原生解密/播放内核，不接 APNs/FCM，不做后台保活，不扩展到其他影视或桌面，不改变前台普通返回的自动恢复策略。

## Decisions

### 1. 原生展示，Flutter 编排

新增 `lib/app/services/shortplay/shortplay_resume_card_service.dart`，定义可注入的原生桥及卡片状态机。由 AppSession 在 storage、身份和 ShortplayLibraryService 就绪后注册；UI Navigator 就绪后开启待处理恢复请求消费。Binding 注入服务，不在 build 中注册。

原生桥仅处理 availability、授权、prepare/update、show、dismiss、读取待处理点击和事件；Dart 决定有效内容、身份与导航。所有创建/更新/销毁通过串行队列并携带 session/generation；前台、退出或身份变化先使 generation 失效，再清理。迟到封面及回调必须核对 generation。仅 inactive 时暂停沿用现有行为，Android show 要等实际后台。

备选：复用 audio_service 媒体通知成本低，但 iOS 不能呈现参考图中的自定义按钮/布局，且系统 Play 容易后台出声；普通本地通知两端统一，但不能复刻 iOS 卡片。选择 iOS 实时活动 + Android 通知。

### 2. iOS 实时活动与封面

新增 `ios/ShortplayResumeWidget/`，ActivityKit/WidgetKit/SwiftUI 使用 16.2+ API，主 App 保持当前系统版本。锁屏深色底、清晰海报、浅色剧名、灰色“观看至第 N 集”、强调色“继续播放”；提供 compact/minimal/expanded 灵动岛内容。App 名和图标使用自有品牌资源。

实时活动通常必须在前台创建，所以首帧确认后在前台预创建一条活动，并在切集/进度变化时合并更新；退后台只更新有效快照，不能依赖 paused 后首次 request。该取舍意味着播放时系统也可能提供活动入口。前台恢复时结束上一活动，随后在有效播放状态重新准备下一轮；同一轮生命周期只创建一条。用户手动移除后本轮不再自动重建。

共享 `ActivityAttributes` 只含小型文本/身份/封面文件名，不塞海报二进制。主 App 前台下载并缩放封面，App Group 仅共享一张有界海报，Widget 从本地同步读取；失败显示内置占位图，不阻塞暂停或卡片展示。清理旧卡片后清理旧海报，异步结果不复活文件引用。

新增 Widget target、嵌入构建阶段、主 App `NSSupportsLiveActivities`、仅用于恢复的 URL scheme、主 App/扩展 App Group entitlement。主 App 的 Bundle ID/签名身份不变，扩展标识由现有主标识派生、App Group 对应当前开发团队可用组；批准本提案包含这些必要平台能力变更，正式签名验证另列验收，不擅自更换证书/团队或登录开发者账号。

`widgetURL` 和视觉按钮均走受控恢复 URL；不使用后台播放 AppIntent。由兼容 Flutter Scene 生命周期的 URL 转发桥缓存点击，冷启动等待 Dart 订阅和 Navigator 就绪；保留插件原有转发，禁用/处理 Flutter 自动路由对该 scheme 的误跳转。只接受固定 scheme/host/path 和本地已存在的不透明 token。

### 3. Android 安静续播通知

在 `android/app/src/main/` 新增独立通知管理类、内容布局和必要资源，复用 androidx.core 与已有资源工具。建立独立低重要性频道；使用 `NotificationCompat.DecoratedCustomViewStyle` 或系统模板，保留系统应用头部，内容为海报、标题、集数与继续播放动作，适配折叠高度、明暗、字体缩放。

Android 13+ 在播放器前台首次需要该能力时解释用途并申请 `POST_NOTIFICATIONS`，拒绝后不重复弹出；进入后台只检查已有授权。通知 ID 固定、`onlyAlertOnce`、无声无振动、允许滑走、设置最长 8 小时 timeout，不申请新的 foreground service。

正文和按钮使用显式指向 MainActivity 的 immutable `PendingIntent.getActivity`，只带 token/revision；在初始 Intent 和 `onNewIntent` 中读取、暂存并消费。保留 `AudioServiceActivity` 和其他插件生命周期回调。通知点击进入现有 Flutter 根页面与播放路由，返回键不能退到空白 Activity。

### 4. 精确快照、恢复和媒体所有权

以有效 `_recordSnapshot()` 和已落盘历史为依据；新增独立版本化索引 `shortplay_resume_card_v1`，仅保存一个随机 token、身份分区的不可逆标识、内容 ID、记录时间、过期时间及离线模式/缓存清晰度。旧历史 JSON 不变。写入按现有 durable-write 范式处理，写失败不得发布可冷启动但无法恢复的卡片。记录关闭时不持久化临时快照、不发卡片。

热启动：先从原生消费 token，校验当前身份/记录仍有效；将恢复意图交给现有 route，在 `resumed` 且定时/关闭状态核对后恢复。同一会话复用；若睡眠定时已停止，只有明确点击“继续播放”才调用现有手动继续路径。前台生命周期与通知事件顺序必须通过待处理请求协调，不能固定 sleep 等待。前台移除系统卡片与注销恢复 token 分离：先读取原生待处理点击，已接收请求保留一次消费资格，防止 resumed 先到而清掉本次合法点击；身份变化、离开页面等显式失效始终优先。

冷启动：AppSession 初始化、身份确认和 Navigator ready 之后从当前分区重新取记录，构造 ShortplayPlayerRequest。播放 URL 必须重新走现有目录/解析或缓存链路，不保存过期 URL。请求串行合并、按 token 幂等；有新用户选择/退出/身份变化时废弃旧请求。已有其他播放路由时等待其 close 完成，再进入新路由。

媒体协调继续拥有互斥权。新增对短剧所有者生效的系统控制展示策略：后台续播阶段隐藏该短剧的现有媒体卡片，保留互斥状态，拒绝后台系统 Play；前台恢复同步回来。不得对其他媒体 publishIdle 或禁用音乐/阅读后台通知。媒体所有权变化通知卡片服务，使旧续播卡片失效。

清理顺序：使恢复 generation/token 失效 → 暂停旧播放器并取消未完成任务 → 保存有效记录 → 移除旧系统卡片/共享封面 → 按既有暂停、移除监听、dispose 流程释放播放器。账号变化/关闭历史/删除时禁止旧写入重新生成记录。清理平台失败记录不含敏感数据的阶段错误，下次前台重试清理，不重发后台卡片。

### 5. 系统寿命与兼容

iOS 16.2 以下或实时活动不可用时只保留应用内记录；不为了通知升级主 App 最低版本。Android 锁屏可见性遵循用户隐私/频道设置，不能保证每个厂商与参考图一致。Dart 不支持的平台使用 no-op 适配器，不提前初始化移动原生 API。

恢复 token 最长 8 小时有效。iOS 活动自身受系统寿命限制，staleDate 仅标记过期、不保证定时删除；扩展过期展示“打开 App 继续观看”，点击仍须校验 token，App 下次启动清理过期活动。Android 使用 timeout；两端均不依赖后台 Timer 或远程推送保证精确移除。

## Risks / Trade-offs

- [iOS 扩展/App Group 需要可用签名能力] → 先无签名构建验证，再使用现有团队验证；若现有团队无法提供能力则明确报告封面/真机阻塞，不改用假完成。
- [系统回收与强制结束不同] → 测试系统回收后有效卡片点击；用户强制结束、系统重启或主动清卡后不承诺系统保留入口，不主动重建。
- [锁屏展示观看信息] → 尊重系统隐私和用户历史开关；切账号立即清理；token 不含身份凭据/URL。
- [现有媒体通知与新卡片并存] → 仅对新短剧增加展示策略并测试音乐、阅读、普通影视回归，不能破坏媒体互斥。
- [保存或封面异步迟到] → durable-write、session/generation 校验、串行变更，测试后台/前台/切剧交错。

## Migration Plan

1. 批准后增加测试、服务与两端原生实现，保持现有短剧正式入口门禁不变。
2. 既有记录无需迁移；新索引是独立可删除数据；按当前分区校验，游客与登录身份不混用。
3. 验证目标格式/分析/测试、媒体协调回归、全仓测试及两端构建；iOS 模拟器只用已安装 27.0，锁屏、签名和冷启动需真机。
4. 回滚先禁用发布并在启动清理本能力活动/通知，再移除桥和扩展配置；仅清理卡片索引和共享海报，保留所有历史与缓存。

## 官方依据

- [Apple：Displaying live data with Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)：前台创建、扩展与主 App 配置、活动生命周期。
- [Apple：Launching your app from a Live Activity](https://developer.apple.com/documentation/activitykit/launching-your-app-from-a-live-activity)：活动点击返回 App。
- [Android：自定义通知布局](https://developer.android.com/develop/ui/views/notifications/custom-notification)：系统模板、内容区布局与尺寸约束。
- [Android：通知权限](https://developer.android.com/develop/ui/views/notifications/notification-permission)：Android 13+ 运行时通知授权。
