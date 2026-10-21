# Design

## Context

动机与范围见 `proposal.md`。2026-10-13 已完成只读调查：

- 当前 `HomeController.onJumpShortDrama()` → `Routes.SHORT_VIDEO` → `ShortVideoBinding` → `ShortVideoController` / `ShortVideoView` → `ShortDramaPlayerController` → `ShortDramaRepository`。首页分类组件为 `lib/app/modules/home/views/home_category_navigation.dart`。
- `ShortVideoView` 已通过 `PopScope` 等待 `prepareToLeavePage()` 后返回；播放器有 generation、解析取消、历史、定时关闭、媒体会话与常亮管理。保留当前工作区这些未提交修复。
- 首页旧短剧的继续观看、历史、统计及 `SHORT_DRAMA_EPISODE` 都属于独立旧链路，本次不修改。Root当前普通模式为首页/电视/我的，审核模式为工具/我的；RootController已有 retainedMediaIndex、pendingMediaIndex 和异步媒体Tab切换，新增Tab应扩展此流程。
- 普通影视所有者为 `lib/app/common/video_player/player_controller.dart` 与 `lib/app/modules/video_detail/controllers/video_detail_controller.dart`；直播为 `lib/app/modules/live/controllers/live_controller.dart`；全局后端由 `lib/app_session.dart` 的 `switchPlayer()` 注册。新插件不得改这些资源所有权和全局后端。
- 上游固定版本：`z234009184/shortplay@f2c242e2ef9f2663c0a3d6ed0ad498ef7c867de1`。公开桥接源码位于 `android/app/src/main/kotlin/com/example/shortplay/`、`ios/Runner/NativePlayerPlugin.swift`、`ios/Runner/CryptoNative.swift`，Dart 参考为 `lib/services/native_player.dart`、`api_client.dart`、`sign_native.dart`。核心 C 源码不在树中。
- Android 仅 arm64-v8a；两个 `.so` 中解密库 ELF 为 4 KB 对齐，签名库 16 KB。iOS 两库仅 ios-arm64 与 ios-arm64-simulator。podspec 标为 Proprietary；不能将上游 README 的 MIT 当成库授权结论。
- 上游 Android 使用 Media3 1.4.1、OkHttp 4.12.0；必须检查 Danbo 实际解析图后再定插件版本，不降级全局依赖或照抄全局 ABI 排除。iOS 库 podspec 声明 13.0、上游 Podfile 15.0；Danbo 当前工程为 15.0，保持现状，不按旧文档降为 13.0。
- `upgrade-short-drama-experience` 的旧设计是单播放器、不预建，且仍记载底部 Tab 与桌面短剧；本次新增独立模块，首页旧短剧及其平台范围不变。尚无主 specs，不修改已完成旧变更。

## Goals / Non-Goals

**Goals:** 用真实内容验证两端原生库与现有依赖共存，并用单播放器证实切集、取消、退出及媒体协调；每步留可复核的人工作业记录。

**Non-Goals:** 本轮不替换首页旧短剧，不做双/三播放器预加载、云端写入、新下载、弹幕、投屏、PiP；不把验证页面作为正式上线页面。后续 UI 和业务整合需经过本轮结论再制定变更。

## Decisions

### 1. 受控入口及回滚

使用 `SHORTPLAY_VALIDATION` 编译开关，默认 false，且仅在 `!kReleaseMode` 时生效。非 Release 包也必须显式开启；不增加持久化设置或远端开关。

新功能放在 `lib/app/modules/shortplay/`，使用独立 ShortplayValidationBinding/Controller/View，与 `short_video` 完全分开。现有 `SHORT_VIDEO`、`SHORT_DRAMA_EPISODE`、首页分类、历史/统计/继续观看跳转全部不改，不增加针对旧短剧的桌面平台拦截。

RootBinding仅在移动端普通模式且验证开启时惰性注册新模块，不在Widget build里Get.put。Root导航使用一份RootTabId列表驱动页面、底栏与宽屏侧栏：移动端验证为home/live/shortplay/profile，桌面或关闭开关为home/live/profile，审核模式仍tool/profile。映射索引，不能再用固定index==2判断我的或短剧。新Tab放在电视与我的之间；iPad宽屏也应显示新入口，不能用宽度代替平台门禁。

模块不新增独立顶层路由，Root负责可见性和进入/离开通知。仅进入新Tab后才自检/请求/播放，桌面及开关关闭构建不会实例化新Controller或初始化原生库。Android/iOS平台支持入口不等于新库可用，库ABI/加载仍单独检测。

备选：复用首页旧路由会混合两套业务并违背入口独立要求；独立外部样例App无法验证与Danbo根导航及依赖共存。因此选择Root内独立受控Tab。

### 2. 本地插件隔离

新增 `third_party/danbo_shortplay_native/` Flutter 插件，只声明 Android/iOS 实现。插件通过现有 Flutter Engine 注册，不能复制上游 AppDelegate/MainActivity、全局 FlutterEngine、音频会话或整套工程配置。

- Android：先核查 `.so` 导出与 JNI 类签名。若绑定 `com.example.shortplay.CryptoNative` / `HttpBridge`，保留兼容桥名称及 keep 规则，外层插件独立命名。引入 ARM64 原文件并记录 SHA-256；不排除宿主其他 ABI；不支持架构只返回不可用。
- iOS：通过本地插件 podspec 引用两套 XCFramework，保留宿主 SPM 与 Pods 回退。用精确符号引用/链接保留处理签名函数；不得直接全局套用上游 `-all_load` 或关闭 stripping。检查归档 target/minOS 与依赖符号，再编译真机和已安装 iOS 27.0 模拟器（若需要）。
- 原生网络桥仍负责解密库所需 Range I/O；建立请求所有权和取消，沿用宿主网络策略，不照搬上游强制绕过代理或扩展不安全 TLS 设置。
- 初期仅 capability/self-test，不创建播放器；播放适配器分别在 Android/iOS 单集步骤加入。

### 3. 数据和接口边界

新增 `lib/app/services/shortplay/shortplay_api_client.dart`，使用现有 HTTP 管理器支持的 Dio 构建方式；为相关请求关闭敏感响应缓存/日志。只对确切目标主机做签名，不对任意跳转或其他业务请求发送签名。按照固定上游版本实现首页轻列表、剧集详情、视频元数据和解密参数；不移植公告、排行榜、弹幕和下载接口。

新增 `lib/app/data/shortplay/shortplay_models.dart`：

- `ShortplaySeries {String id, String title, Uri? cover}`。
- `ShortplayEpisode {String seriesId, String videoId, int index, String title}`，`index` 从 0 开始。
- `ShortplayMediaSource {Uri url, String keyHex, String codec}`，只保存在内存，禁止 JSON 序列化、日志字符串化和业务实体转换。
- `ShortplayApiClient.fetchSeries({required CancelToken cancelToken}) → Future<List<ShortplaySeries>>`。
- `fetchEpisodes(String seriesId, {required CancelToken cancelToken}) → Future<List<ShortplayEpisode>>`。
- `resolve(ShortplayEpisode episode, {required CancelToken cancelToken}) → Future<ShortplayMediaSource>`。

解析兼容性以真实字段和脱敏 fixture 为证；先沿用上游支持编码筛选，有兼容资源时选择兼容资源，否则明确报不支持。仅用户点击重试时重新解析一次，不无限循环请求。网络连接/读取设有界超时，初始为 15/30 秒；回包前再次检查任务有效性。真实签名值、解密 key 和私有 URL 不进入 fixture。

### 4. 所有权、异步协议与取消

插件公开：`Future<NativeCapabilities> probe()`、`Future<NativeHandle> create(NativeCreateRequest request)`、`Future<void> cancelCreate(String requestId)`、`play/pause/seek/dispose`、`Stream<NativePlaybackEvent> events`。`NativeCreateRequest` 包含 Dart 预先分配的 requestId、generation 与临时 source；`NativeHandle` 包含 playerId、textureId。

`create` Future 在可用 texture 已注册后完成，不以“请求已提交”冒充完成；事件包含 requestId、generation 和 playerId。事件订阅先于创建，避免 created 事件早于 Dart 注册而丢失。全部操作必须返回/等待原生 Future。显式初始化超时为 30 秒，超时同时取消对应请求并进入错误状态；未释放完资源不得再创建另一个。

`ShortplayValidationController` 为新Tab会话唯一所有者：idle → resolving → creating → ready/playing/paused → closing → closed；失败进入 error。每次切集/退出先增加 generation，再取消旧请求。重复关闭返回同一清理 Future，关闭标记阻止任何新任务。同一会话最多一个播放器，不预加载。`prepareToLeaveTab()`释放当前播放会话但保留内存目录、当前集和位置；`enterTab()`等待清理完成后建立新generation，可恢复离开前播放意图。`close()`只用于根页面/Controller最终销毁，关闭后不能enterTab。手动暂停后切回保持暂停。

原生层在接到 create 时就登记 pending request，不能等播放器创建完成才进映射。取消时记录 tombstone、取消所属网络；创建晚完成后必须关闭 handle、释放 texture，不再发送可播放事件。原生流 close 与正在进行的 read/seek 串行协作，禁止取消线程直接释放仍在使用的 C 指针。C 内部不能取消的调用需等待其终结后安全关闭，不能假报完成。

### 5. Tab切换、最终退出与媒体协调

切离新Tab：标记会话closing/generation失效 → 请求取消并等待原生暂停 → 移除播放listener、取消Timer → 等待pending create安全终结 → dispose player/texture/stream → 清空临时source → 释放本owner的媒体会话与常亮 → Root移除保留的旧渲染表面，提交最新媒体目标。沿用Root的retained/pending机制：可以先显示普通页，但旧媒体表面在清理完成前保留挂载并隐藏；新旧媒体不得同时开始播放。初始化或解析中切走也走此路径。

新Tab→电视、新Tab→首页→旧短剧、电视→新Tab都必须等待退出完成，普通页显示后也不能绕过尚未完成的媒体释放：Root在新Tab清理期间暂时阻止内容区开启其他播放路由，但导航栏继续接受最新目标；清理成功解除阻止，失败提供重试。无需改首页旧入口的业务代码。Root的latest-target规则覆盖快速点击和清理中点回；重新进入只建立新会话，不复活旧任务。新Tab的系统返回先走Root切到首页并清理，其他原有Tab继续沿用既有返回/退出策略。根路由被覆盖、后台与最终销毁都取消或停止当前会话，Root可见性/媒体权双检查防止遮挡后继续播放。`onClose`/engine detach为幂等兜底。

旧短剧Controller、Binding和两个路由不引入新Tab状态；跨模块只通过现有媒体协调服务仲裁，不共用目录、选择和历史写入者。

`enterTab()`、`prepareToLeaveTab()`、`close()`均返回`Future<void>`；清理失败可重试未完成部分，不能因缓存失败 Future 而永远无法重试。正常网络条件切离清理目标为 2 秒内完成；超过时记录阶段和耗时，30 秒仍未收敛显示清理失败并判该次测试失败。不要加 sleep、吞异常或盲目释放底层指针来满足时间指标。

最早的单集播放步骤即复用 `MediaPlaybackCoordinator.activateVideo()/deactivateVideo(ownerId)` 与 `ScreenAwakeService.setOwner()`，防止验证时与音乐抢音频。完整边界压测在后续生命周期步骤完成。后台暂停；前台仅在此前播放且仍拥有媒体权时恢复。用户手动暂停、其他媒体抢占、已关闭页面都不能自动恢复。

### 6. 最小界面与诊断

新Tab包含真实列表/剧集选择、视频表面、暂停、进度、上一/下一集和重试；通过底栏切走，不伪装成需要Navigator.pop的独立页面。按步骤逐步启用，未实现控件不显示。主题来自AppColors，复用根底栏/宽屏导航；不呈现底层密钥等实现信息。

显式验证构建内提供折叠诊断区：库加载状态、ABI、页面 generation、阶段耗时、native activePlayers/pendingCreates/openStreams/activeRequests/activeTextures 数量。计数来自实际原生注册/释放点，不以 Dart 把引用置空替代。关闭后的统计由插件 debug 查询读取，不依赖被销毁的页面 Controller。所有诊断在 Release 不可达；后续正式整合时移除验证页面。

句柄计数归零不证明未知 C 内部缓存完全清空。配合 20 次进出后的内存趋势和崩溃日志检查；若进程内存持续阶梯上升且不能解释，验收失败，不能宣称无泄漏。固定库版本、APK/IPA 构建信息和设备/系统，便于复测。

### 7. 验证设备与分步门禁

2026-10-13 `fvm flutter devices --machine` 实际识别：PELM00（Android 12/API31、ARM64），iPhone 17（iOS 27.0/24A437），iPhone 11 Pro（iOS 27.0/24A435）；macOS 27.0 可用于入口检查。设备 ID 执行时重新读取，不写入计划。`xcrun devicectl list devices` 本次 CoreDevice 初始化超时，尚不能据此宣称可安装/调试。

主要验收使用 PELM00+iPhone 17，iPhone 11 Pro 补性能/内存回归。Android 当前设备不能覆盖 Android 15+ 的 16 KB 页面设备；第 2 步用设备只读命令查询实际 page size，16 KB 真机没有就明确留缺口。禁止为了填覆盖率下载额外模拟器运行时；iOS 模拟器仅允许已安装 27.0。

9 个实施步骤及逐项人工脚本放在详细计划，`tasks.md` 跟踪门禁。代码检查、构建、人工验收三列分开；每步停止等待用户“第 N 步通过，继续”。某平台不可用不自动换平台或跳步。

## Risks / Trade-offs

- [二进制无源码/许可未清楚] → 固定来源、校验值和已知限制；仅进行用户授权开发验证，不运行正式发布脚本，不将验证通过视为可分发。
- [Android 16 KB 不兼容] → 检查 ELF 和设备页大小；可能需要上游重编译。不得伪改 ELF 头、降系统要求或全局裁剪 ABI；受影响设备不可用需明确记录。
- [真实接口失效或需要额外私有凭据] → 显示失败、停在数据验证步，不用硬编码播放 URL/假数据绕过；若需账号授权再向用户说明。
- [宿主依赖冲突] → 比较引入前后 Media3/OkHttp/Pods 解析结果；不能用降级普通播放器换取短剧通过。
- [C 内部不可观察资源] → 原生包装层实际计数和内存趋势双证据；仍不能归因的问题保留限制并停止扩大到预加载。
- [只做最小播放造成旧功能消失] → 首页旧短剧在所有构建均保留，验证不写数据；新Tab完整功能另立后续变更。

## Migration Plan

本轮没有数据库或持久化迁移。先增加移动端独立Tab及统一导航映射，再添加可回退的验证实现；关闭编译开关只移除新增Tab。桌面不增加新Tab，首页旧短剧在所有平台维持原状。代码回退只撤销本变更独立文件/差异，不能重置工作区已有首页、退出修复或平台改动。

依赖变更通过 `fvm flutter pub get` 生成并检查 lockfile/平台产物；每步记录最小差异，不执行 clean、不升级无关包、不提交用户原有改动。首期 9 步均人工通过后再决定：先做“当前+下一集”预加载验证，还是先整合完整 UI/历史追剧；两者都不自动开启。

## Open Questions

- 当前实际设备的安装、开发者模式和签名状态在对应步骤验证，保持原配置，不自动修改签名。
- 库分发许可与 16 KB 重编译来源影响后续分发，尚未解决；不阻止本轮范围内的本机只读检查与授权开发验证，但不能标记为已满足。
