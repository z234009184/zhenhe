# Android / iOS 短剧最小播放验证实施计划

> **给执行者：** 使用 `openspec-apply-change` 读取当前变更，结合 `executing-plans` 在本会话逐项实施。用户要求每步人工验收：每次仅执行下面一个编号步骤，交付后停止；收到用户明确通过并允许继续后才能开始下一步。不要把本计划一次性全部执行，也不要自行改为子代理批量执行。

**目标：** 在 Danbo 内验证 shortplay 的 Android/iOS 真实播放、切集和退出释放，通过移动端底部新增的独立“短剧”Tab提供新功能；首页旧短剧分类、独立页面和各平台行为保持不变，桌面仅不添加新Tab。

**架构：** 以本地移动端插件封装预编译库和原生播放，以独立 Service 获取真实数据，以独立Tab Controller管理单播放器。通过非Release验证开关在移动端Root加入新Tab，关闭开关只移除新Tab；首页旧短剧始终走原路由。验证不写历史/追剧或云端。

**技术栈：** Flutter 3.44.9、Dart、GetX、Dio、Android Media3/OkHttp、iOS AVPlayer、现有媒体协调/常亮服务、固定版本原生解密与签名库。

**规范：** [验收规范](../../../openspec/changes/validate-mobile-shortplay-playback/specs/mobile-shortplay-validation/spec.md)、[技术设计](../../../openspec/changes/validate-mobile-shortplay-playback/design.md)、[任务进度](../../../openspec/changes/validate-mobile-shortplay-playback/tasks.md)。实施前读取三者；若与旧短剧变更冲突，以本次用户范围为准。

## 全局约束

- 每个编号步骤：先补测试并见到预期失败 → 实现 → 自动检查 → 安装/运行对应测试构建 → 交付人工脚本 → 等待用户确认。这里“一步”指编号 1–9，不指内部每个代码动作。
- 原工作区已有首页入口、退出竞态修复、平台工程等未提交修改，必须逐文件保留；不自动 commit、push、发布或运行 `scripts/build-danbo.sh`。
- 首页旧短剧入口仍在纪录片之后，旧SHORT_VIDEO/SHORT_DRAMA_EPISODE和所有现有平台行为不变。移动端普通模式新Tab顺序：首页、电视、短剧、我的；桌面不增加新Tab，审核模式仍工具、我的。iPad宽屏导航也需包含新Tab。
- 新Tab验证仅`SHORTPLAY_VALIDATION=true`且非Release生效；开关不控制或替换首页旧短剧。新模块放在`lib/app/modules/shortplay/`，独立Binding/Controller，不能在Root启动或Widget build时加载原生库。
- 初期同一会话最多一个播放器，预加载关闭；真实播放是验收对象，Mock 只用于自动测试。
- 不新增业务持久化和 Supabase 迁移；临时 URL、key、签名只在内存流转，禁止日志、fixture、缓存和用户实体存储。
- 不改全局播放器注册、签名、包名、最低系统、权限、SPM 总开关；只保留必要且真实生成的依赖产物。Android 不全局排除非 ARM64 ABI。
- 原生 create 的最大等待初始 30 秒；网络连接/读取超时初始 15/30 秒；重试由用户触发，每次一次完整解析，无无限循环。
- 正常切离清理目标 2 秒内完成；清理超过 30 秒显示错误、可重试且验收失败，不假报归零。禁止固定 sleep 解决竞态。
- iOS 模拟器仅用已安装 iOS 27.0，不自动下载运行时。当前真机不覆盖 16 KB Android，不能据 PELM00 通过宣称全 Android 兼容。

## 实际验收设备

2026-10-13 `fvm flutter devices --machine` 已识别；仅查询，尚未安装验证版本。

| 设备 | 系统 | 用途 |
|---|---|---|
| PELM00 | Android 12 / API 31，ARM64 | Android 每步主验收；步骤 2 查询真实页大小 |
| iPhone 17 | iOS 27.0 / 24A437 | iOS 每步主验收 |
| iPhone 11 Pro | iOS 27.0 / 24A435 | 生命周期、内存及较旧硬件复测 |
| 当前 Mac | macOS 27.0，ARM64 | 无新增shortplay Tab；首页旧短剧及旧历史行为不变 |

Xcode `devicectl` 查询本次 CoreDevice 初始化超时；安装前重新确认连接/开发者模式与原签名是否可用。Windows/Linux 无本地运行环境，以策略测试和对应环境构建检查为证，保留未人工验证状态，不自行发布工作流。

## 文件与接口地图

| 文件/目录 | 职责 |
|---|---|
| `lib/app/modules/root/models/root_tab_destination.dart`（新） | RootTabId与统一导航列表，避免新增Tab导致索引错位 |
| `lib/app/services/shortplay/shortplay_platform_policy.dart`（新） | 仅新Tab的平台/审核模式/验证开关策略，禁止影响旧短剧 |
| `lib/app/modules/root/controllers/root_controller.dart`、`views/root_view.dart`、`bindings/root_binding.dart` | 新Tab惰性Binding、页面映射、异步切走/切回、根返回与可见性 |
| `lib/app/design/glass/app_glass_side_navigation_rail.dart` | 同一Root导航列表驱动宽屏入口，移动端平板不能误隐藏 |
| 首页分类、旧短剧路由/Binding/Controller、历史/统计/继续观看 | 保持现有代码和行为；仅补回归测试，不新增拦截或重定向 |
| `third_party/danbo_shortplay_native/`（新） | Android/iOS 插件、原生库、签名、播放器、事件与真实资源统计 |
| `lib/app/data/shortplay/shortplay_models.dart`（新） | 稳定目录/剧集身份与临时播放参数，互不混用 |
| `lib/app/services/shortplay/shortplay_api_client.dart`（新） | 精确签名域、真实接口、取消和错误分层 |
| `lib/app/modules/shortplay/bindings/shortplay_validation_binding.dart`（新） | 独立Tab Controller惰性注册；只在新Tab存在时接入RootBinding |
| `lib/app/modules/shortplay/controllers/shortplay_validation_controller.dart`（新） | 数据请求、状态机、切集、媒体/常亮及关闭所有权 |
| `lib/app/modules/shortplay/views/shortplay_validation_view.dart`（新） | 新Tab最小界面、主题和诊断折叠区；切换由Root协调 |
| `lib/app/modules/shortplay/views/shortplay_native_surface.dart`（新） | Texture 与首帧遮罩，不创建播放器 |
| `docs/testing/shortplay_mobile_validation.md`（步骤 1 新建） | 每步构建信息、自动结果、人工反馈、缺口及脱敏证据 |

原插件拟采用 `android/src/main/kotlin/com/danbo/shortplay/DanboShortplayNativePlugin.kt`、`NativePlaybackSession.kt`、`CryptoDataSource.kt`；保留 JNI 兼容桥 `android/src/main/kotlin/com/example/shortplay/CryptoNative.kt`（核对符号后定）和 `ios/Classes/DanboShortplayNativePlugin.swift`、`NativePlaybackSession.swift`、`CryptoNative.swift`。二进制放 `android/src/main/jniLibs/arm64-v8a/` 与 `ios/Frameworks/`。`README.md` 记录上游 commit、文件 SHA-256、库许可原文和平台限制。

插件 Dart 文件为 `lib/danbo_shortplay_native.dart` 与 `lib/src/native_types.dart`、`lib/src/method_channel_shortplay_native.dart`。接口固定如下，插件不反向依赖 Danbo app 模型：

```dart
Future<NativeCapabilities> probe();
Future<String> sign(String payload); // 返回值仅内存使用，不记录或展示
Future<NativeHandle> create(NativeCreateRequest request);
Future<void> cancelCreate(String requestId);
Future<void> play(int playerId);
Future<void> pause(int playerId);
Future<void> seek(int playerId, Duration position);
Future<void> dispose(int playerId);
Stream<NativePlaybackEvent> get events;
Future<NativeResourceStats> debugResourceStats(); // 非 Release 验证诊断
```

`NativeCapabilities` 含平台、ABI、两库可用性和不可用原因；`NativeCreateRequest` 含 requestId/generation/url/keyHex；`NativeHandle` 含 playerId/textureId；`NativePlaybackEvent` 含 requestId/generation/playerId/type 及该事件所需 position/duration/size/错误码；`NativeResourceStats` 为 activePlayers/pendingCreates/openStreams/activeRequests/activeTextures。诊断只代表包装层真实资源，不能代替黑盒 C 内存检查。

页面接口为 `enterTab()`、`prepareToLeaveTab()`、`loadCatalog()`、`loadEpisodes(String seriesId)`、`selectEpisode(int index)`、`play()`、`pause()`、`seek(Duration)`、`close()`，均返回 `Future<void>`；按步骤逐渐实现，未支持行为不得返回假成功。任务取消、迟到事件和关闭都通过同一generation管理。prepareToLeaveTab释放当前会话、保留内存中的剧集/位置；enterTab等待退出完成后创建新generation，按离开前播放意图恢复。close用于最终销毁，不可重入。Root只通知最后选定Tab，不能在清理中复活旧任务。

## 重点风险及测试归属

1. 初始化完成前退出又晚创建 native 对象：步骤 5/6 的 create-cancel 测试、步骤 8 真机重复退出。
2. 部分库/ABI不可用导致整个 App 启动崩溃：步骤 2/3 lazy-load 和异常映射，步骤 9 普通构建回归。
3. 快速切集时旧结果覆盖新标题/画面：步骤 4 请求乱序、步骤 7 原生事件乱序。
4. 退出或后台时旧会话抢回音乐/常亮：步骤 5 基础所有权、步骤 8 前后台/连续点击媒体Tab/新旧短剧交替测试。
5. 临时播放参数进入历史、日志或缓存：步骤 4 敏感值哨兵测试、步骤 9 游客/登录和关闭验证回归。

## 每步共同自动检查与交付规则

只检查当步涉及文件。下面的路径占位符执行时替换为实际清单，不执行全仓格式化。

```bash
fvm dart format --output=none --set-exit-if-changed <当步Dart文件>
fvm dart analyze <当步Dart文件或目录>
fvm flutter test --no-pub <当步相关测试>
git diff --check
git status --short
```

新增/改变依赖先 `fvm flutter pub get`，对应首次测试不加 `--no-pub`；跨模块节点再运行 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`，0 ERROR 且不新增诊断。原生代码还需真实平台构建，不能只靠 Dart mock。

测试安装优先使用原项目签名直接 `fvm flutter run -d <当前设备ID> --dart-define=SHORTPLAY_VALIDATION=true`。关闭验证做回归时不传该参数。先读取最新设备清单；用户安装包和数据保留，不卸载应用来绕过签名冲突。运行、界面操作和日志采集须遵循相应平台调试技能。

每步交付：修改文件、命令与结果、实际构建/设备、下面的人工脚本、当前限制。只有用户确认通过才更新人工验收复选框；明确“通过，继续”授权下一步。失败只修复当步并重新送测。每步记录结束后保留小而可回滚的差异，不把“已写代码”当“已验收”。

## 步骤 1：新增独立移动端Tab并保留首页旧短剧

**文件：** 新增RootTabDestination/ShortplayPlatformPolicy及`lib/app/modules/shortplay/`下的ValidationBinding/Controller/View；修改RootController/RootView/RootBinding/宽屏导航。测试为`test/app/modules/root/root_tab_destination_test.dart`、`test/app/services/shortplay/shortplay_platform_policy_test.dart`、现有`test/app/modules/root/controllers/root_controller_test.dart`、底栏/侧栏测试，补首页分类和旧短剧路由回归。新增验收记录文件。

**接口：** `RootTabId {home, live, shortplay, profile, tool}`；`RootTabDestination`保存id、标签和图标供底栏/侧栏共用；`buildRootTabIds({required bool reviewMode, required bool showShortplay}) → List<RootTabId>`返回审核[tool,profile]、验证普通[home,live,shortplay,profile]或普通[home,live,profile]。`ShortplayPlatformPolicy.showValidationTab({required TargetPlatform platform, required bool isWeb, required bool reviewMode, required bool enabled, required bool releaseMode}) → bool`仅非Web Android/iOS、非审核、enabled且非Release为true。平台逻辑不涉及旧短剧。

- [ ] 1.1 写失败测试：移动端验证4项、普通/桌面3项、审核2项，底栏/宽屏标签内容一致；我的刷新目标始终正确，首页原短剧入口和路由未改变。
- [ ] 1.2 实现统一导航列表与新模块惰性Binding；新Tab先展示真实阶段说明“短剧播放验证，原生库尚未接入”，不伪造目录/播放。不开库、不发请求；旧SHORT_VIDEO / SHORT_DRAMA_EPISODE两个路由和首页继续观看完全不改。
- [ ] 1.3 现有Root媒体切换判断改用TabId，保留电视的pending/retained逻辑；新Tab预留enterTab/prepareToLeaveTab生命周期，尚无原生资源时只处理可见状态。加入新Tab系统返回先切首页的清理协调，其他既有Tab返回策略保留。
- [ ] 1.4 跑上述导航/策略测试及原`test/app/modules/short_video/short_video_exit_test.dart`；完成共同检查。移动端验证构建可运行，Mac根导航无新Tab；禁止为演示新Tab修改首页入口。
- [ ] 1.5 人工验收：PELM00/iPhone17看到“首页、电视、短剧、我的”，新Tab展示验证说明；再从首页纪录片后的旧短剧分类进入，仍是旧独立页面。各Tab切10轮不串页、我的刷新正常；Mac首页旧入口仍在，导航未增加新Tab。移动端宽屏通过布局测试并尽可能设备横屏复核。
- [ ] 1.6 记录用户反馈；通过后停止，等待下一步许可。

**通过标准：** 两个短剧入口共存且互不替换；桌面旧功能未被隐藏，新Tab尚未宣称任何播放能力。

## 步骤 2：Android 原生库接入和自检

**文件：** 插件 pubspec/Dart 接口/Android 桥与二进制/README，宿主 `pubspec.yaml`、真实生成的 lockfile，新Tab View/Binding/Controller、Root接入。新增 `third_party/danbo_shortplay_native/test/method_channel_shortplay_native_test.dart`、`test/app/modules/shortplay/shortplay_validation_tab_test.dart`。

**接口：** `probe()` 与 `sign(String payload)`；create/play 在此阶段尚不提供 UI。插件注册不得执行 `System.loadLibrary`，实际进入验证页自检时才加载。此步插件仅声明 Android，步骤 3 再声明 iOS，避免半完成平台阻断原应用。

- [ ] 2.1 先写 Channel 测试：模拟缺库返回不可用；probe错误中文映射；验证关闭不调用probe；受控fixture输入签名只验证返回值结构，不输出值。确认测试预期失败。
- [ ] 2.2 固定上游 commit，记录导入库哈希和 JNI 导出；核对兼容桥、keep规则，惰性加载两库；签名 ABI 完全遵循上游 FFI 声明，包括内存释放方式。
- [ ] 2.3 在步骤1的新Tab增加“原生库检查”；不可用时可切到其他Tab，首页旧入口不变。读取当前 Android 实际 ABI/page size，仅记录型号、版本、数值，不持久化设备序列号。
- [ ] 2.4 执行 pub get、插件测试、Tab测试；构建 `fvm flutter build apk --debug --dart-define=SHORTPLAY_VALIDATION=true`；检查包内库和 ELF 对齐。对比 `./gradlew :app:dependencyInsight --dependency okhttp --configuration debugRuntimeClasspath`（在 android 目录）结果，不复制全局 ABI excludes。
- [ ] 2.5 人工验收：PELM00 打开验证页，点检查，看到两库真实成功；重复进入/退出 5 次，应用无崩溃。关闭开关运行一次，仅新Tab消失，首页旧短剧仍可进入。此步iOS新Tab仍展示尚未接入说明，不调用缺失插件。
- [ ] 2.6 记录实际 page size 和16 KB缺口，等待用户确认再进入步骤 3。

**通过标准：** 两库在 PELM00 真机加载及签名函数调用成功。仍不代表解密播放成功或16 KB兼容。若库无法加载停在此步。

## 步骤 3：iOS 原生库接入和自检

**文件：** 插件 iOS Classes/Frameworks/podspec、插件平台声明、Dart签名适配，宿主真实依赖产物；补步骤 2 的 Channel 和平台测试。

**接口：** 同一 `probe()` / `sign()`，iOS只使用现有Engine；在正常注册中不调用签名/解密初始化。

- [ ] 3.1 补测试：iOS capability 与不可用映射；相同fixture输入在两端的签名一致性按上游确定性规则核对，若签名含时间则固定时间输入；不输出结果。
- [ ] 3.2 核查 archive platform/minOS与导出符号，导入两XCFramework；实现桥接和精确链接，不改Bundle ID、最低版本或宿主全局link flags，不覆盖AppDelegate。
- [ ] 3.3 pub get后检查SPM/Pods回退产物；运行 `fvm flutter build ios --debug --no-codesign --dart-define=SHORTPLAY_VALIDATION=true`。重新检查设备连接与既有签名，用正常开发签名运行iPhone 17；不能将无签名构建算成真机启动。
- [ ] 3.4 人工验收：iPhone 17打开新短剧Tab的验证页，检查两库成功，进退5次；iPhone 11 Pro至少运行一次自检。PELM00复测自检一次，防共享桥变化破坏Android。
- [ ] 3.5 记录Xcode连接问题是否解决及真实启动结果，等待人工确认。

**通过标准：** 两台iPhone中主验收设备真实加载成功，另一个设备如受连接阻塞明确记待验收；本步骤要求的设备确认未完成不得默认为通过。

## 步骤 4：真实目录、剧集和播放解析

**文件：** `shortplay_models.dart`、`shortplay_api_client.dart`、验证Controller/View；新增 `test/app/services/shortplay/shortplay_api_client_test.dart`、`test/app/data/shortplay/shortplay_models_test.dart`。复用步骤2/3插件签名，不改原ShortDramaRepository。

**接口：** 设计文档中的 `fetchSeries`、`fetchEpisodes`、`resolve`；页面 `loadCatalog()` / `loadEpisodes(String)`，此时“检查播放资源”只调用解析，不提供播放按钮。

- [ ] 4.1 写失败测试：正常/空列表、可空字段、不支持编码、取消/乱序、HTTP失败/参数过期重试；使用哨兵假key/URL检验日志、缓存和序列化没有泄露，fixture不能复制真实秘密。
- [ ] 4.2 最小接入固定上游真实调用链；沿用宿主网络配置，签名限定目标域；敏感接口禁用日志/磁盘缓存。校验返回结构与编码，错误按阶段返回中文原因。
- [ ] 4.3 验证页展示真实剧名、海报与剧集；检查播放资源只展示成功/失败、编码及耗时；密钥与URL不进入UI。切离Tab取消所有请求，不向不可见旧会话更新状态。
- [ ] 4.4 跑上述测试和共同检查；运行两端验证构建。实际请求失败如需额外私有凭据，停在此处说明缺失项，不能硬编码有效URL代替解析。
- [ ] 4.5 人工验收：PELM00/iPhone17各选2部真实短剧，每部检查2集；临时断网后重试有错误，恢复网络可重试；加载时立即切到首页，不再回写不可见新Tab。记录接口成功与失败阶段，不记录响应体。
- [ ] 4.6 用户确认真实内容可加载、解析成功后进入播放步骤。

**通过标准：** 两端真实接口和签名链路可用。此时“解析成功”明确不等于视频可以解密播放。

## 步骤 5：Android 单集真实播放与基础释放

**文件：** Android `NativePlaybackSession.java`、`CryptoDataSource.java`、兼容Crypto桥；插件create/事件/控制接口；验证Controller、`shortplay_native_surface.dart`与View。新增 `test/app/modules/shortplay/controllers/shortplay_playback_controller_test.dart`，补目录/UI测试及原生请求/资源所有者测试。

**接口：** `create/cancelCreate/play/pause/seek/dispose/events/debugResourceStats`；Controller `enterTab/prepareToLeaveTab/selectEpisode/play/pause/seek/close`。此时只允许空闲状态选择一集，播放中换集UI留待步骤7；Tab切走释放、切回重建及后台暂停必须已可用。

- [ ] 5.1 先写失败测试：create先登记request再异步完成；created事件抢先到达不丢；pause Future在native确认前不完成；取消创建后晚完成被释放；重复dispose幂等；首帧等待30秒超时能够失败并清理。原生session测试用可控executor，不睡眠。
- [ ] 5.2 对比宿主Media3解析版本，选择兼容版本实现解密DataSource和Texture；流read/seek/close正确同步，网络取消与request绑定，不从主线程阻塞等待C读取。
- [ ] 5.3 实现单播放器状态机、首帧遮罩、暂停和拖拽；先接现有MediaPlaybackCoordinator/ScreenAwakeService、基础后台暂停和Root等待Tab清理；原表面释放前保持挂载，新媒体等待清理后激活。诊断从native实际创建/释放点计数。
- [ ] 5.4 跑插件/Controller测试、Android原生测试和Debug构建；`dependencyInsight --dependency media3 --configuration debugRuntimeClasspath`确认普通播放器未被降级。用异常注入测试清理失败不伪报成功。
- [ ] 5.5 人工验收PELM00：选2部短剧各播一集至少60秒，暂停/恢复3次、拖拽到中间和近结尾；播放中切到首页/我的再切回各5次；加载中切走至少3次。回首页无声音，native统计恢复0，再进入可播放；顺带普通影视播放一次。
- [ ] 5.6 保存冷启动首帧、正常退出耗时与失败记录。用户通过前不移植iOS播放。

**通过标准：** Android真实声画和基础退出正常，activePlayers最大1；已有关闭竞态不能留到步骤8才修。iOS此时仍仅有目录/解析界面。

## 步骤 6：iOS 单集真实播放与基础释放

**文件：** 沿现有 Objective-C++ 插件增加 iOS `SPNativePlayback.mm`、`SPResourceLoader.mm`、`SPHttpTransport.mm`、`SPPlaybackResources.mm` 和 `SPCancellation.hpp`，补共用Controller与C++/Objective-C++测试；不新增另一个FlutterEngine。原拟Swift文件名为实现建议，行为与协议保持本计划约定。

**接口：** 完全复用步骤5协议，首帧、buffering、error、completed事件语义两端一致。

- [x] 6.1 写/补失败测试：请求取消唤醒阻塞读取，ResourceLoader取消后不回写；KVO/周期进度observer/Texture释放对称；create过程中关闭、重复关闭与错误传播行为和Android一致。
- [x] 6.2 适配AVPlayer与原生解密流，注册现有Engine纹理；复用宿主音频协调，不在插件抢设全局AVAudioSession或强行保活后台声音。
- [ ] 6.3 跑共用测试、iOS无签名Debug构建及已配置签名真机启动；PELM00回归播放/退出一次，确认Dart协议共用未回归。
- [ ] 6.4 人工验收iPhone17：同步骤5的两部短剧/60秒/暂停拖拽/5次Tab切换/3次加载中切走；iPhone11 Pro重复至少一部播放和5次切换。新Tab是根导航内容，不要求独立路由侧滑返回；首页旧短剧的导航返回仍需回归。
- [ ] 6.5 记录两台iPhone的首帧/退出/资源统计，等待用户确认。

**通过标准：** 两端都有真实单集播放证据；无残留声音/画面/流句柄，退出后重新进入可靠。

2026-10-14 自动检查、两端构建和 iPhone17 安装/启动已完成；6.3 的本步 Android 真机播放回归仍待人工确认，6.4/6.5 先测 iPhone17，11 Pro 延期。原生自动测试覆盖取消、KVO和纹理资源；完整AVPlayer会话创建/清理超时及黑盒解密的设备行为不能由这些测试替代，详见验收记录。

## 步骤 7：切集一致性与失败重试

**文件：** 验证Controller/View、插件事件和pending-create管理；新增 `test/app/modules/shortplay/controllers/shortplay_episode_switch_test.dart`。

**接口：** `selectEpisode(int index)` 在任何非closing状态接受新目标；只保留最后目标，不并行创建播放器；先完成旧资源释放再创建新播放器。

- [x] 7.1 写失败测试：1→2→3的解析逆序返回，最终只create3；旧native完成事件不得自动连播/更新新集；首末越界禁用；失败重试重新resolve同集一次；切集中close取消全部。
- [x] 7.2 加入上/下一集与选集面板，复用Danbo主题；索引裁剪、标题/画面/generation一致，快速点击仅最后一次生效。初期不加入竖滑自动连播或预加载，以免扩大验证变量。
- [x] 7.3 跑新增与前述Controller/插件测试，构建运行两端验证版本；native统计任何时刻activePlayers≤1。
- [x] 7.4 人工验收PELM00/iPhone17：正常1→2→3各一次，快速1→2→3重复10轮，返回上一集、选首/末集；切集时断网，恢复后重试；切集中退出。最终集数、画面与声音一致，无上一集进度跳回来。
- [x] 7.5 用户已于2026-10-14确认第7步通过；步骤8尚未开始，等待用户明确授权开始。

**通过标准：** 切集结果唯一且可解释；所有失败路径能重试或返回，没有重复声音和持续增长的播放器数量。

## 步骤 8：退出、后台、媒体抢占与资源压力验证

**文件：** 验证Controller/View、两端session/网络桥；新增 `test/app/modules/shortplay/controllers/shortplay_lifecycle_test.dart`，复用 `test/app/services/media_playback_coordinator_test.dart`、`screen_awake_service_test.dart`；在验收记录中补资源样本。

**接口：** `prepareToLeaveTab()`幂等且失败后可重试未完成清理，`enterTab()`等待清理后建立新会话，`close()`最终销毁；Root latest-target决定唯一恢复目标，后台恢复需同时检查priorPlaying、tabVisible、rootVisible、generation与mediaOwner。

- [ ] 8.1 写失败测试：解析/create中切走、重复点Tab、清理中点回、shortplay→live→home→shortplay连续切换、根路由强制移除或被覆盖、释放失败再重试、后台时完成创建、用户暂停后回前台、其他媒体抢占后不能恢复；模拟原生操作延迟但不使用固定sleep。
- [ ] 8.2 补齐native pending注册、取消/串行close和engine detach兜底；Root等待清理后卸载旧表面或激活新媒体；计时器/listener/Worker对称清理；仅最新可见Tab可新建会话，最终close后只允许诊断查询。
- [ ] 8.3 自动跑生命周期、媒体协调、常亮和原短剧退出测试；Android/iOS构建；检查日志无未处理异常、重复cancel警告、disposed后状态写入或native崩溃。
- [ ] 8.4 人工验收两主设备：新Tab播放中切走10次、加载/切集中切走10次；每轮清理完成后新引擎统计均回0。加测新Tab→电视→首页→新Tab快速连续点击10轮，最后目标正确且无重复声音。播放→后台→回来、手动暂停→后台→回来、锁屏解锁各3次；播放音乐→新Tab→首页→旧短剧独立页→返回首页→新Tab→音乐，两套短剧各自目录/位置独立且不抢回声音；手动暂停后切走切回保持暂停。
- [ ] 8.5 iPhone11 Pro补20次进出及10分钟播放；记录第1/5/10/20轮稳定后的内存样本、native计数、首帧和退出时间。仅内存未立刻下降不直接判泄漏；持续无界阶梯增长且无法解释则失败。异常断网退出单列耗时与未完成请求。
- [ ] 8.6 用户确认没有残留声音、卡返回或再次进入异常后，进入最后回归。

**通过标准：** 人工体验正常且包装层五类资源计数归零，内存无无法解释的持续增长；正常退出目标2秒内，超时/资源无法收敛必须解决或明确判失败，不能直接带入预加载。

## 步骤 9：两端闭环与回滚回归

**文件：** 验收记录与必要的收尾修复；新增 `test/app/modules/shortplay/shortplay_validation_isolation_test.dart`，补两个入口独立/普通构建测试。只修本范围发现的问题。

**接口：** 无新增能力，检查步骤1–8既定契约。

- [ ] 9.1 验证不写业务历史/追剧：用隔离的本地存储和fake业务服务断言调用次数为0；游客/登录模拟均覆盖。普通构建不调用新库，Release开关强制不生效；桌面不会创建新shortplay Controller；旧短剧Controller仍按原路由正常使用。
- [ ] 9.2 完成相关测试、全仓analyze与必要全测试；Android/iOS Debug构建，检查普通构建可运行。Mac检查入口和插件平台隔离；Windows/Linux记录策略测试与缺少本机构建环境，不能填“已通过真机”。
- [ ] 9.3 人工验收：两主设备走完整“新短剧Tab→目录→播放→切集→切到首页→旧短剧独立页→返回→再切新Tab”，各连续使用10分钟；八套主题做自动布局/颜色来源检查，人工抽深/浅主题；iPhone11 Pro复测最终版本。
- [ ] 9.4 不传验证开关重启移动端：原短剧、旧历史/追剧仍可用；普通影视、直播、音乐各播放并退出一次，后端偏好未被改。验证过程不新增测试历史、不要求清缓存/退出账号。
- [ ] 9.5 汇总每台设备自动/人工证据、16KB等未覆盖项和外部接口限制。等待用户最终确认；只能宣布“这些设备的最小播放验证通过”，不能宣布新Tab完整功能已完成。

**通过标准：** 用户确认两端最小闭环；新Tab可独立关闭，首页旧实现和旧数据始终完好，无本次引入的其他播放回归。禁止自动开启预加载或正式发布新Tab。

## 人工反馈与进度记录格式

每步反馈建议包含：`第N步；设备；通过/失败；具体操作；现象；是否允许继续`。失败可附控制台片段，但不要贴签名、解密参数或完整播放地址；执行者先脱敏再保存证据。

`docs/testing/shortplay_mobile_validation.md` 每个步骤记录：

| 项目 | 记录内容 |
|---|---|
| 状态 | 未开始 / 实施中 / 自动通过待人工 / 人工失败待修复 / 人工通过 |
| 环境 | 日期、设备型号、OS、实际构建标识、验证开关、上游commit |
| 自动 | 命令、退出码、通过/失败数量、缺失覆盖 |
| 人工 | 用户原反馈、操作序列、可见结果、对应设备 |
| 生命周期 | 原生计数、退出耗时、内存趋势，仅必要脱敏值 |
| 门禁 | 用户是否明确通过并允许下一步，引用当前会话反馈 |

未收到用户人工结果时不得推断“没有报错就是通过”。

## 最小验证通过后的后续路线（本轮不执行）

1. **预加载第一轮：** 只加入当前+下一集两个播放器；下一集静音到首帧后暂停。分别人工测试正常滑动、快速滑动、弱网、后台和退出池清理，对比本轮首帧数据，不承诺上游README性能数字。
2. **完善新Tab：** 按需求为新Tab增加目录/搜索、历史续播、追剧、分享、倍速与定时关闭；采用独立来源标识，不复用旧短剧的可写状态，不迁移或覆盖旧数据。UI参考shortplay，适配Danbo八套主题和根导航；首页旧短剧持续独立保留。
3. **进一步优化：** 在两播放器稳定且有真机性能证据后，再决定是否保留上一集、增加更远集头部预热与网络/内存预算。每个优化继续独立人工验收。
4. **正式开放新Tab：** 完整业务和依赖分发条件满足后，移除验证UI并默认开放移动端新Tab；桌面仍不增加新Tab，直到取得相应库并另行验证。首页旧短剧保持原样。

此路线用于说明最终方向，不是对后续阶段的实施授权；每阶段都以届时实际证据更新计划。
