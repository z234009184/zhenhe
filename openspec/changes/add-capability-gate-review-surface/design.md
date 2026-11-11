# Design

## Context

**这是全新应用，不是老应用的延续。** Bundle ID `com.zhenhe.app`（`ios/BundleIds/com.zhenhe.app.xcconfig`），版本已对齐为 `1.0.0+1`，第一次 TestFlight 外部公测。由此得出三条与「存量兼容」无关的判断：不需要兼容旧客户端、不需要保护历史用户数据、不需要靠「版本号匹配」才敢收口——**首次发布可以把审核面设成默认**。

- 版本链路：`pubspec.yaml:19` 是唯一真源。iOS 主应用 `Info.plist` 用 `$(FLUTTER_BUILD_NAME)`/`$(FLUTTER_BUILD_NUMBER)`；扩展用 `$(MARKETING_VERSION)`/`$(CURRENT_PROJECT_VERSION)` 且 `Widget.xcconfig` 继承 `Flutter/Generated.xcconfig`，所以主应用与扩展版本自动一致；macOS `Info.plist` 同样用 `$(FLUTTER_BUILD_NAME)`；Android 用 `flutter.versionName/versionCode`；Windows 由 CI 把 pubspec 版本传给 `packaging/windows/setup.iss`（本地默认值已改为 `1.0.0`）；Linux 由 Flutter 生成。`ios/Flutter/Generated.xcconfig` 与 `macos/Flutter/ephemeral/*` 是忽略文件，由构建自动刷新，不得手改。
- 审核判定现状：`lib/app_session.dart:211` 定义 `isReviewing`，`checkIsReview()`（`:1353`）要求 `config.reviewVersion` 与 `版本+build` 完全相等；`config` 只在 `fetchConfig()`（`:1261`）内拉取，唯一调用点是 `refreshResources()`（`:390`），而该函数未登录直接返回（`:382`）。游客、离线、未登录审核设备都拿不到判定。
- 登录墙现状：`lib/main.dart:46` 在无会话时 `initialRoute = Routes.LOGIN`，`lib/app_session.dart:534` 在 `signedOut` 时强制回登录页。审核员首启看到的是登录页。
- 后台现状：`public.config` 是单行配置表，`config_read` 允许 `anon, authenticated` SELECT（`database/migrations/000_baseline.sql:2385`）。`AppConfigEntity` 与其生成文件使用 snake_case 映射。
- 根导航现状：`buildRootTabIds()` 返回固定五项（`lib/app/modules/root/models/root_tab_destination.dart:5`）；`RootController.tabIds` 构造即定型、`widgets` 为 `late final`（`lib/app/modules/root/controllers/root_controller.dart:29,121`）；媒体 Tab 依赖 `retainedMediaIndex`/`pendingMediaIndex` 保证释放顺序（`lib/app/modules/root/views/root_view.dart:157`）。
- 路由现状：`AppPages.routes` 是手写 `GetPage` 列表，阅读模块已用 `middlewares: [ReadingAuthGuard()]`（`lib/app/routes/app_pages.dart:111`），`GetPage.copy` 在 get 4.7.3 可用。
- 审核面现状反了：`setting_view.dart` 在审核态隐藏隐私政策、用户协议、关于与支持设备（`:154-209`）。iOS 扩展显示名是「短剧继续观看」（`ios/ShortplayResumeWidget/Info.plist:10`）。
- 提交要件缺口：仓库里只有 Pods 与 `third_party/danbo_shortplay_native/ios/Resources/PrivacyInfo.xcprivacy`，**主应用没有 `PrivacyInfo.xcprivacy`**；`ios/Runner/Info.plist:86` 的 `NSAllowsArbitraryLoads = true` 需要说明或收窄；`ITSAppUsesNonExemptEncryption = false` 已配置。
- 播放能力现状：`PlayerController.setDataSource({movieEntity, isLive})` + `playChange({index})`（`lib/app/common/video_player/player_controller.dart:1360,1399`）；`_localPlaybackPath()` 支持 `file:` 与绝对路径（`:1814`）；`MovieDetailEntity.getEpisodeList()` 在 `episodeList` 非空时直接复用（`lib/app/data/movie_detail_entity.dart:243`）。

## Goals / Non-Goals

目标：把「用户能看见什么业务面」收敛为一份后台可改、客户端只读的能力结果；首次发布即以播放器工具形态通过 TestFlight 审核；游客首启可用；通过后不重新打包即可恢复完整业务。

非目标：不改 `PlayerController` 内部播放与释放逻辑；不做内容级鉴权；不新增账号、会员、金币规则；不隐藏合规能力；不引入 Web 支持；不改签名团队、包名与最低系统版本；不升级依赖。

## Decisions

### D1 能力模型：预设 + 覆盖 + 单一服务

新增 `lib/app/services/capability/`：

- `app_capability.dart`：`enum AppCapability { moviesHome, live, shortplay, mediaReading, mediaMusic, localPlayer, tool, downloads, invite, vip }`。
- `capability_preset.dart`：`full`（当前行为）与 `review`（只开 `localPlayer`、`tool`）。
- `capability_resolver.dart`：纯函数 `resolveCapabilities({preset, overrides, reviewBuildMatched, platform, isWeb})`。
- `capability_service.dart`：`GetxService`，持有 `RxMap<AppCapability, bool> flags`、`RxString presetId`、`RxBool reviewSurface`、`bool allows(AppCapability)`、`Future<void> refresh({bool force})`。

`app.isReviewing` 保留为 `RxBool`，唯一写入方改为 `CapabilityService` 的镜像；`profile`/`setting`/`live`/`tool` 等 25 处旧调用点不强制改造，但约定：**它只表示「当前是否为审核面」，不得再用来判断业务可见性**，可见性一律读 `allows()`。

### D2 读取通道：独立轻量查询，不动生成实体

```dart
supabase.client.from('config')
  .select('capability_preset, capability_overrides, review_mode_builds')
  .single()
```

`AppConfigEntity` 的 JSON 映射由生成器产出，按 AGENTS.md §7 不批量手改；新增列只被能力服务消费，用原始 Map + 显式类型校验即可。

后台 schema（`database/migrations/004_capability_gate.sql`，幂等）：

```sql
alter table public.config
  add column if not exists capability_preset text not null default 'review',
  add column if not exists capability_overrides jsonb not null default '{}'::jsonb,
  add column if not exists capability_updated_at timestamptz;

-- 旧审核字段退出历史舞台，客户端已不再读取
alter table public.config drop column if exists review_version;
```

**默认值取 `review`**：这是新应用、首版即审核期，默认收口比默认放开安全；通过审核时改成 `full` 一行 SQL 即可。只加列、不改 RLS；`config_read` 已允许匿名读，游客首启可读到。

### D3 解析优先级（不依赖任何版本号匹配）

1. `capability_preset` 是唯一主依据（首次发布默认 `review`）。
2. `capability_overrides` 在该预设之上逐项覆盖。
3. 平台门禁最后叠加（桌面不出现短剧 Tab 等）。
4. 仅 Debug 生效的本地覆盖（`--dart-define=CAPABILITY_PRESET=full`）用于自测。

未知预设/非法覆盖值按 `review` 处理（新应用宁严不宽），记录预设名、能力数量与错误类型，不打印行数据。旧字段 `review_version` 已从客户端与数据库一并删除：本应用没有任何旧客户端，匹配机制只会带来「匹配失败即失效」的风险。

### D4 缓存与启动时序

- 缓存键 `capability_snapshot_v1`（常量放 `AppConstants`），内容 `{preset, overrides, reviewSurface, resolvedAt}`。
- `register()` 在 `initService()` 中、`Supabase.initialize` 之后、`runApp` 之前调用：**有缓存 → 同步 seed，零等待**；**无缓存 → 最多等 1.2 秒做一次查询**，成功后按结果开屏，失败则按 `full` 开屏并记录失败原因。
- 为什么无缓存时要等：审核设备首启必须一次就落在审核面；离线普通用户最多多等 1.2 秒，随后正常进入，不需要重新打包。
- 有缓存时不阻塞：即使后台刚把预设改成 `full`，用户下一次前台刷新就会生效。

### D5 生效时机与竞态

复用 `VipService` 既有模式：前台激活开关 + 10 分钟周期刷新 + 回前台 `refresh(force: true)`；`int _generation` 保证只有最后一次发起的响应可写状态；超时/异常不修改当前值；生命周期复用 `AppSession` 已有 observer，不新增第二个。

### D6 根导航：由能力生成的响应式入口集合

- `buildRootTabIds({required CapabilityView caps})`：审核面 `[player, profile]`；完整面沿用 `[movies, shortplay, live, media, profile]` 并按能力与平台裁剪；`moviesHome` 关闭时不出现 `movies`。
- `RootController`：`_tabIds` + `RxInt tabRevision`；`Map<RootTabId, Widget Function()>` 懒构建，`widgets` getter 按顺序映射且保留可赋值（兼容 `root_controller_test.dart` 的注入）；能力变化时 `_syncTabs()` 按当前 Tab 的 id 找回新索引（找不到取 0），重建 `visitedNonMediaTabs`、清空 `pendingMediaIndex`/`retainedMediaIndex`，**先 `prepareToLeaveMediaTab` 释放播放器再提交**。
- `RootView`：`items` 与页面集合同步挪进 `Obx`（读 `tabRevision`），其余结构不动；仍禁止写死下标。

### D7 路由门禁：一次注入的中间件

`AppPages` 增加一次性装饰：

```dart
static final List<GetPage> routes = [
  for (final page in _declaredRoutes)
    page.copy(middlewares: [...?page.middlewares, const CapabilityRouteMiddleware()]),
];
```

- `priority = -100`，先于 `ReadingAuthGuard`，避免为已关闭能力弹登录。
- 关闭能力的路径 → `RouteSettings(name: Routes.ROOT)`，并用 `ToastUtil` 提示一次。
- 备选 `routingCallback` 二次导航会产生双导航与栈污染，不采用；`routingCallback` 继续只做 `currentRoute` 与 `ShortplayResumeNavigation.routeReady`。
- 绑定层同步防御：`RootBinding` 按能力注册短剧/文音绑定；`ShortplayResumeNavigation.register()` 与 `MethodChannelShortplayResumeCard.prepare/show` 在 `shortplay` 关闭时直接返回。

### D8 审核面结构：播放器 + 我的

| 入口 | 内容 |
| --- | --- |
| 播放器 | 本机视频、链接播放、最近播放（新增 `local_player` 模块） |
| 我的 | 游客态显示登录卡 + 播放器/工具/设置；登录态显示账户服务（个人资料 / 扫描二维码 / 账号安全 / 隐私安全 / 退出登录）、工具、设置 |

设置页改白名单：审核面保留隐私政策、用户协议、关于、支持设备、主题、播放设置、账号安全；隐藏内部项。`invite`、`vip` 默认关闭，通过审核后按需打开。

为什么不是「工具 + 我的」（历史审核模式）：纯工具容易被判 4.2 功能不足；播放器能真实演示。为什么不是保留影视首页：首页聚合第三方片源与豆瓣元数据，是审核最敏感形态；`moviesHome` 开关留给通过后。

### D9 首次发布的游客入口

新应用首启不应该卡在登录墙：`lib/main.dart:46` 改为按能力判定——审核面 `initialRoute = Routes.ROOT`（游客可进播放器），完整面保持现状（无会话进登录页）；`lib/app_session.dart:534` 的 `signedOut` 同理：审核面回 `ROOT`，完整面回 `LOGIN`。

登录不是被去掉：账户服务、邀请、会员等仍要求登录，只是**不再作为进入播放器的前置条件**。审核备注里仍附一个演示账号，覆盖「登录后」的路径。绑定层与资源刷新保持现状（未登录不刷影视资源），审核面本来也不加载它们。

### D10 本机播放：复用而不新造

新增 `lib/app/modules/local_player/`：`views/local_player_home_view.dart`、`views/local_player_view.dart`（挂 `PlayerWidget()`）、`controllers/local_player_controller.dart`、`bindings/local_player_binding.dart`、路由 `Routes.LOCAL_PLAYER`。

```dart
final entity = MovieDetailEntity(vodName: title)
  ..sourceName = '本地'
  ..episodeList = [MovieEpisodeEntity()..name = title..url = uri];
player.setDataSource(movieEntity: entity);
await player.playChange(index: 0);
```

- 所有权：`LocalPlayerController` 持有唯一 `PlayerController`（`Get.isRegistered` 判重），与影视详情共用 `MediaPlaybackCoordinator` 的单一播放表面约束。
- 竞态：切换文件/链接用自增 token，旧结果写回前校验。
- 清理：`onClose()` 顺序为暂停 → 移除监听 → 释放原生控制器 → 清空引用与 token。
- 最近播放：GetStorage 独立键，最多 30 条，`{kind: file|url, target, title, positionMs, updatedAt}`，只在本机，不写云端与豆瓣表；清除只删该键。
- 文件选择用已在依赖内的 `file_picker`；Web 不展示文件入口。

### D11 新应用首次提交的商店要件

| 项 | 处理 |
| --- | --- |
| 应用级隐私清单 | 新增 `ios/Runner/PrivacyInfo.xcprivacy` 并加入 Runner target resources：声明 `NSPrivacyTracking=false`、收集的账号类数据、使用的 required-reason API（UserDefaults `CA92.1`、文件时间戳 `C617.1` 等），与 Pods 内 SDK 声明保持一致 |
| ATS 例外 | `NSAllowsArbitraryLoads` 收窄为 `NSAllowsArbitraryLoadsForMedia` + `NSAllowsLocalNetworking`（播放器只需媒体加载），并在审核备注说明用户可输入自有 http 链接 |
| 出口合规 | `ITSAppUsesNonExemptEncryption=false` 已配置，保持 |
| 扩展显示名 | 改为 `$(ZHENHE_WIDGET_DISPLAY_NAME)`，审核面用中性名；`shortplay` 关闭时不写 App Group、不启动实时活动 |
| App Store Connect | 名称/副标题按播放器工具定位；分类 Photo & Video；隐私政策与支持 URL 必须可达；年龄分级按「无内置内容」填写；审核备注含演示账号、审核面说明与内容开关说明 |
| 版本 | 首次上传 `1.0.0 (1)`；后续构建号只增不减（正式发布脚本会规范为 `1.0.0+YYMMDD01`，需大于已上传构建号） |

提交前用 `python3 ios/ResumeCardTests/check_build.py --bundle-id com.zhenhe.app --app <Runner.app> --signed` 核对包名、App Group、扩展版本与主应用一致（`docs/ios_bundle_variants.md`）。

### D12 可观测与文案

日志只记录预设名、审核面是否命中、能力数量、错误类型；不记录配置行、用户标识与链接。用户提示统一走 `ToastUtil` / `showZhToast`，中文一句。

## Risks / Trade-offs

- 「审核面切换」可能被认定为隐藏功能（Guideline 2.3.1）。取舍：审核面必须能独立成立（真实可用的播放器 + 合规项齐全），后台开关只用于业务开放节奏。
- 无缓存首启多等最多 1.2 秒：只在首次安装且联网时发生，换取审核设备一次命中。
- 缓存陈旧：切回 `full` 后最长 10 分钟或下一次前台刷新生效。
- 索引入口变化会走一次媒体释放路径：既有 `root_controller_test` 语义必须保持，另增能力切换用例。
- 门槛收窄后的 ATS 可能影响部分第三方 http 直链：属于预期取舍，审核面只用用户输入链接与本地文件；完整面业务在通过后按需评估。
- 隐私清单与实际 SDK 行为不一致会直接驳回：必须按 Pods 内实际 SDK 与网络行为逐项核对，不照抄模板。

## Migration Plan

1. 版本对齐：`pubspec.yaml` → `1.0.0+1`（已完成），`packaging/windows/setup.iss` 默认值 → `1.0.0`（已完成）；构建时重新生成 `Generated.xcconfig`。
2. 执行 `004_capability_gate.sql`：加列，`capability_preset` 默认 `review`。
3. 实现能力服务、根导航、路由门禁、播放器工具面、游客入口、商店要件。
4. 构建 `1.0.0 (1)` → 上传 App Store Connect → 内部 TestFlight 自测审核面。
5. 提交外部测试（Beta App Review）。
6. 通过后 `update public.config set capability_preset='full'`，用户下次刷新恢复完整业务；回滚同理（改回 `review`）。

## Test Plan

- 纯逻辑：`capability_resolver_test.dart` 覆盖预设、覆盖、应急锁定、非法值、平台门禁。
- 服务：`capability_service_test.dart` 覆盖缓存优先、游客可读、无缓存 1.2 秒查询与失败回退、超时沿用上次值、generation 丢弃旧响应。
- 导航：`root_controller_test.dart` 增补能力切换下的 Tab 收敛与媒体释放顺序；`root_view_test.dart` 增补审核面两入口。
- 路由：新增 `capability_route_middleware_test.dart`，覆盖关闭能力重定向、与 `ReadingAuthGuard` 顺序。
- 入口：新增首启路由用例，覆盖审核面游客直达 `ROOT`、完整面无会话进 `LOGIN`、`signedOut` 两种回落。
- 播放器工具：`local_player_controller_test.dart` 覆盖非法链接拒绝、最近播放写入/清除、切换 token 失效。
- 页面：`profile_view`/`setting_view` 审核面白名单源码断言（复用 `test/support_style_source.dart` 范式）。
- 静态与构建：`fvm dart format`、`fvm dart analyze`、相关 `flutter test`，Android Debug、`fvm flutter build ios --debug --no-codesign`、macOS Debug；Windows/Linux 交由现有 workflow。
- 商店：扩展版本一致性脚本、隐私清单随包存在性检查、TestFlight 上传成功回执。

## Open Questions

- 审核面是否需要内置示例视频？当前不放任何自带媒体，避免版权与包体争议。
- 审核构建是否要在 target 层隐藏扩展（而非仅中性显示名）？先做「不写数据 + 中性显示名」，若审核反馈提示扩展再评估双 target。
