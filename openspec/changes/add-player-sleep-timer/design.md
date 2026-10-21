## Context

普通影视由 `PlayerController` 持有唯一的 `VideoPlayerController`，播放完成与自动下一集在 `VideoDetailController.videoStateListener()` 中处理；短剧由 `ShortDramaPlayerController` 持有独立播放器，页面通过 `onVideoFinished` 自动翻到下一集。普通播放器当前在控制器创建时常亮、销毁时释放，短剧页面在进入后台时无条件暂停并在恢复时无条件播放。

项目已依赖 `audio_service`、`audio_session`、`video_player` 和 `wakelock_plus`。iOS 已声明后台音频，Android 已声明媒体前台服务与权限，但 `AudioService.init` 目前只在音乐服务懒初始化，`MainActivity` 也未继承 `AudioServiceActivity`。可靠的锁屏听视频需要把系统媒体会话提升为应用级唯一资源，同时不能让音乐和视频拥有两个会话。

当前工作区还包含未提交的播放器截图能力，已修改 `player_controller.dart` 和 `player_widget.dart`。本变更必须基于现有工作树增量实现并保留截图控制、状态与测试。

## Goals / Non-Goals

**Goals:**

- 普通影视与短剧提供固定时长、自定义时长和“看完本集”的一次性睡眠定时器。
- 定时有效期间允许 iOS/Android 锁屏继续听视频，到期可靠暂停、清理媒体会话并释放常亮。
- 完成事件先满足“看完本集”，再判断自动下一集，且不依赖历史记录开关。
- 在切源、切集、后台、PiP、页面销毁和任务移除时保持单一所有者和对称清理。
- 不改变三种 `video_player` 后端的用户偏好，并保持音乐播放能力。

**Non-Goals:**

- 不支持直播或远端 DLNA 接收端的定时控制。
- 不持久化定时状态，不在应用重启后自动恢复。
- 不新增依赖、API、Supabase schema 或平台权限。
- 不为桌面端提供系统锁屏媒体会话；桌面仅执行本地定时暂停。

## Decisions

### 使用绝对截止时间而非递减计数

新增 `PlaybackSleepTimer`，持有 `PlaybackSleepMode`、`deadline` 和 `remaining`。固定时长以 `DateTime.now() + duration` 为真源，周期计时器只刷新界面；每次播放状态回调、恢复前台和周期回调都调用 `reconcile()`。这样暂停、缓冲或后台调度延迟不会延长睡眠时间。定时器暴露注入的时钟与调度器，测试无需真实等待。

`consumeEpisodeCompletion()` 仅在 `endOfEpisode` 模式返回 true，并先原子地关闭状态再执行到期回调。固定时长到期、完成事件和页面销毁都使用任务代次与幂等标记，旧回调不得重复暂停或影响新剧集。

备选的按实际播放时长递减会被暂停和缓冲冻结，与已确认产品语义不符，因此不采用。

### 每个播放页拥有定时器，全局服务只拥有媒体会话

普通影视和短剧控制器各自创建一个 `PlaybackSleepTimer`，随控制器销毁。切集、切源复用同一控制器，因此保留固定截止时间；“看完本集”总是消费当前有效播放代次的下一次完成事件。退出页面取消定时。

全局新增 `MediaPlaybackCoordinator`，只在移动端初始化一次 `AudioService`，内部使用 `SwitchAudioHandler` 在音乐、普通影视和短剧委托之间切换。视频委托提供播放、暂停、seek、位置、时长和媒体信息；注册新所有者前先清理旧视频所有者。音乐服务不再自行调用 `AudioService.init`，而是把现有 `MusicAudioHandler` 交给协调器。

备选的为视频再创建一个 `AudioService` 会违反单一系统媒体会话约束，并与音乐通知冲突，因此不采用。

### 始终允许底层后台播放，由应用显式决定是否暂停

所有普通影视与短剧控制器创建时设置 `VideoPlayerOptions(allowBackgroundPlayback: true, preventsDisplaySleepDuringVideoPlayback: false)`。控制器注册 App 生命周期观察：

- 定时关闭时，进入后台先记录是否正在播放、暂停视频、释放常亮。
- 定时有效时，进入后台保持播放但释放常亮；恢复前台时若仍播放则重新申请常亮。
- 到期时使用内部强制暂停路径；若 PiP 活跃，先停止 PiP 并同步位置，再暂停主播放器。
- 手动取消时，前台继续当前播放；若应用已在后台则立即暂停，避免取消后继续后台出声。

这样三种 `video_player` 后端共享相同的 Dart 生命周期语义，不依赖其各自默认观察器。屏幕常亮由播放状态和前后台状态共同决定，不再仅按页面存在时间决定。

### 完成事件采用“睡眠优先、历史独立、自动下一集最后”

普通影视的完成检测从历史保存条件中拆出：先确认当前播放代次与完成容差，再调用 `consumeEpisodeCompletion()`；被消费时保存一次历史并停止，未消费时才执行自动下一集。短剧在 `_onPlayerStateChanged` 记录完成代次，页面回调同样先消费睡眠事件再翻页。

跳过片尾或手动 seek 到结尾仍视为完成本集。切集会更新播放代次，旧播放器迟到的完成事件被忽略。

### 复用播放器设置面板

普通影视把 `isShowSkipSettings` 和现有面板扩展为“播放设置”：顶部展示定时状态、15/30/60/90 分钟、“看完本集”和自定义 1–180 分钟，下面保留跳过片头片尾。短剧增加齿轮入口，复用同一个定时设置组件但不展示跳过设置。

启用状态使用明确文案显示剩余 `HH:mm:ss` 或“本集结束后关闭”；重新选择覆盖旧定时。移动端媒体会话初始化失败时不改变定时状态并提示失败；桌面端不要求媒体会话即可启用。

### 平台接入保持现有能力

Android `MainActivity` 改为继承 `AudioServiceActivity`，保留所有 PiP 方法通道和生命周期覆写；清单中现有服务与权限保持不变。iOS 复用 `UIBackgroundModes=audio`，协调器配置 `AudioSessionConfiguration.music()` 并响应音频中断与耳机断开，统一暂停当前委托。

开始 DLNA 投屏时取消本地定时并提示不支持；应用任务被移除时由媒体处理器暂停活动视频、取消定时并清理通知。

## Risks / Trade-offs

- [当前截图变更与设置面板修改同文件] → 只在当前工作树上局部编辑，保留 `PlayerSideControlLayout`、截图请求代次和现有测试，完成后逐段检查目标 diff。
- [Android 媒体会话初始化失败导致假启用] → `MediaPlaybackCoordinator.activateVideo` 返回成功结果；移动端失败时不启动定时并提示用户。
- [后台调度延迟导致晚暂停] → 使用绝对截止时间，并由音频播放保持进程活跃；恢复前台和播放器回调再次校验截止时间。
- [PiP 使用独立原生播放器] → 到期先调用现有 `stopPictureInPicture`，再执行主播放器强制暂停和位置同步。
- [音乐与视频争抢系统媒体会话] → 只初始化一个 `SwitchAudioHandler`，所有权切换时先停止/解绑旧委托，模式切换测试锁定行为。
- [原生后端对后台播放支持存在差异] → 三种后端分别进行 iOS/Android 真机验收；编译和单元测试不替代锁屏验证。
- [Windows/Linux 当前 Mac 无法真机验证] → 运行 Dart/Flutter 测试并依赖对应 CI 构建，不宣称已验证系统锁屏。

## Migration Plan

这是无持久化迁移的增量能力。发布时先初始化共享媒体会话，再开放播放器设置入口；旧用户配置、历史和播放器偏好保持不变。回滚时移除定时器、共享视频委托和设置入口，并让音乐服务恢复直接持有现有处理器即可，无需清理用户数据。

## Open Questions

无。覆盖范围、计时口径、时长选项、设置入口和页面生命周期均已确认。
