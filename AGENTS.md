
# 帧盒文音（zhenhe）AI 维护规范

本文件是后续 AI 修改本仓库时的执行约束。目标不是追求一次性大改，而是在保留已有行为、跨平台能力和用户数据的前提下，做范围清晰、可验证、可回滚的增量修改。

## 语言

- 所有回答、解释、分析和总结必须使用简体中文。
- 用户可见文案和代码注释优先使用简体中文，只有技术标识、API、命令和必要术语保留英文。

## 1. 规则优先级与任务开始方式

- 规则优先级：用户本次明确要求 > 已批准的 OpenSpec 变更 > 本文件 > 相关测试 > 当前实现 > README 或历史注释。文档与代码冲突时先核实现状，不要用旧文档覆盖新实现。
- 每次开始先执行 `git status --short` 和针对目标文件的 `git diff`。工作区经常包含用户未提交的依赖、平台工程或功能修改；这些修改必须保留，不得顺手重置、覆盖、格式化或纳入本次结论。
- 先定位完整调用链再修改：入口/路由 -> Binding -> Controller/View -> Service -> 网络/存储/平台实现 -> 对应测试。不要只修复可见 UI 而遗漏真实状态所有者。
- 用户说“先分析”“先讨论”“先不要改代码”时保持只读，直到用户明确授权实现。
- 明确任务分流：小修复不走 OpenSpec 提案，直接定位、修改和验证；只有新能力、破坏性变更、跨模块架构调整、重大性能或安全工作才需要先创建提案。
- “小修复”包括恢复既有预期行为的缺陷、文案/样式微调、补充现有行为测试、日志或注释修正，以及不改变对外契约的兼容性配置调整。若修复过程中发现必须改变用户行为、API/schema、持久化格式或核心架构，应立即停止直接实现并转入 OpenSpec。
- 涉及 OpenSpec 时，使用 `.agents/skills/openspec-*` 中对应的新版工作流，并读取 `openspec/config.yaml` 注入的项目上下文。开始前运行 `openspec list`、`openspec list --specs` 检查同一能力的活动变更；提案未获用户批准前不得开始实现。
- OpenSpec 1.13 在 Codex 中使用 `$openspec-explore`、`$openspec-propose`、`$openspec-apply-change`、`$openspec-archive-change` 等技能。不要继续使用已移除的旧命令或依赖旧 `openspec/AGENTS.md`。
- 不要自行扩大任务范围。发现相邻问题时记录证据并说明，除非它阻塞当前目标，否则不要顺手重构。

## 2. 当前技术基线

- 本仓库是单一 Flutter 应用包，不是 monorepo。入口是 `lib/main.dart`，应用 UI 创建前会先调用 `lib/app_session.dart` 中的 `initServices()`。
- `.fvmrc` 是 Flutter 版本唯一真源，当前固定 Flutter `3.44.9`；Dart 约束见 `pubspec.yaml`，当前为 `^3.9.2`。项目命令统一优先使用 `fvm flutter ...` / `fvm dart ...`。
- 状态管理、依赖注入和路由使用 GetX；网络主要使用 Dio；后端身份与业务数据使用 Supabase；本地持久化包含 GetStorage、Hive HTTP cache 和下载文件。
- 播放器并非单一实现：标准 `video_player`、FVP、MediaKit 会根据用户设置和平台切换。音频另有 `just_audio`/`just_audio_media_kit` 链路。
- 移动与桌面行为都属于产品范围。当前最低 iOS 版本为 13.0，Android `minSdk` 为 24；Windows/Linux 发布由 GitHub Actions 构建。不要把只在当前 Mac 上能运行视为完成跨平台修改。
- 当前 Apple 依赖管理在 `pubspec.yaml` 中启用 Swift Package Manager；支持的插件优先走 SPM，其余由 Flutter 回退到 CocoaPods。保留回退所需的 Podfile 和权限配置，不得在普通修复中全局关闭 SPM 或移除 CocoaPods。
- 本项目原生插件较多，且入口与多处实现直接依赖 `dart:io`/平台 API；不要未经验证宣称或实现 Web 支持。

## 3. 架构与代码归属

- 全局会话唯一入口是 `late AppSession app`。网络初始化、GetStorage boxes、Supabase、用户状态、资源源列表、播放器后端、下载、历史/收藏、VIP、更新和平台窗口初始化都要尊重 `AppSession.initService()` 的顺序。
- 新的跨页面、长生命周期能力放在 `lib/app/services/` 或明确的全局 GetX Service 中；页面临时状态留在模块 Controller。不要继续把无关职责堆进 `AppSession`。
- 功能模块位于 `lib/app/modules/<feature>/`，遵循 `bindings/`、`controllers/`、`views/` 的现有结构。共享 UI 放 `lib/app/common/`，共享业务服务放 `lib/app/services/`，数据模型放 `lib/app/data/`，通用工具放 `lib/app/utils/`，设计令牌与主题放 `lib/app/design/`。
- 路由集中在 `lib/app/routes/app_pages.dart` 和其 `part` 文件 `app_routes.dart`。新增页面时同时补齐路径常量、`GetPage`、Binding 和必要的参数校验，禁止在业务代码中散落新的字符串路由。
- View 负责渲染和收集交互；Controller 负责页面状态和编排；Service 负责可复用业务、网络、存储或平台能力。不要在 `build()` 中发请求、注册永久依赖或创建无法释放的控制器。
- 复用已有 Service/Controller，不要为同一份状态再造第二个真源。例如 VIP 以 `VipService`/`app.isVipUser` 为准，观看记录以 `HistoryService` 为准，播放器后端由 `AppSession.switchPlayer()` 统一注册。

## 4. GetX 与状态管理

- 页面依赖通过对应 Binding 注册。短生命周期 Controller 优先 `Get.lazyPut`；真正应用级服务才允许 `Get.put(..., permanent: true)`，且重复注册前用 `Get.isRegistered<T>()` 判断。
- 不要在 Widget 的 `build()`、列表 item builder 或频繁回调中执行 `Get.put`。不要用全局变量绕开 Binding 解决依赖时序问题。
- 响应式状态统一使用已有 `.obs`、`Rx<T>`、`Obx`/`GetBuilder` 模式；一个状态只保留一个可写所有者，其他模块通过方法、只读 getter 或 Worker 观察。
- 创建 `ever`、`debounce`、`interval` 等 Worker 后必须保存引用，并在 `onClose()`/`dispose()` 中释放。
- 路由参数、Supabase 当前用户和 `Get.context` 都可能为空。异步回调返回时要重新检查页面/Controller 是否仍有效，不要依赖启动时的非空判断。

## 5. 异步任务与资源生命周期

- 播放、搜索、分页、WebView 抽取、下载等可能重入的流程必须处理竞态。优先沿用任务 ID/generation token、`CancelToken`、互斥锁或“最后一次请求生效”模式；不要让旧 Future 覆盖新状态。
- 每个资源都要有对称清理：`Timer`、`StreamSubscription`、GetX Worker、动画/滚动/文本/页面控制器、FocusNode、WidgetsBinding observer、键盘 handler、音量监听、播放器监听和原生控制器必须在 `onClose()`/`dispose()` 中取消或释放。
- 异步回调写 UI/Rx 状态前检查 `mounted`、Controller 的关闭标记或任务 token。销毁后的回调必须自然失效，不能靠捕获异常掩盖。
- `unawaited(...)` 只用于明确允许后台执行、调用方无需结果且内部已有错误处理的任务。影响导航、持久化一致性、播放器切换或用户确认结果的操作必须 `await`。
- 不要用随意增加固定延时修复竞态。若底层原生播放器确实需要释放窗口，沿用已有有注释的 pause -> 移除监听 -> dispose 顺序，并用测试/日志说明原因。

## 6. 网络、缓存与 Supabase

- 普通 HTTP 请求优先复用 `lib/app/utils/network/http_manager.dart` 及现有拦截器；Supabase 复用 `app.supabase`；领域请求放入 Service，禁止 View 直接拼装业务请求。
- 修改接口前先核对真实响应、字段可空性、错误结构和调用方。模型解析要容忍已存在的 snake_case/camelCase 兼容字段，不要因为一份新响应就删除旧字段兼容。
- 保留离线与降级语义。历史、收藏、资源配置等已有本地/云端协作逻辑时，修改一侧必须检查登录、退出、合并、删除、失败重试和游客数据迁移的另一侧。
- 搜索或接口异常时不要默认“清缓存”或直接删除缓存目录。先确认请求的 `CachePolicy`、Hive cache store 状态、缓存 key、网络失败回退和包版本；只有证据表明缓存损坏时才做可控恢复。
- WebView 新版错误回调会包含子资源失败。若产品语义只关心整页加载，必须保留 `request.isForMainFrame == true` 过滤，避免图片/脚本错误误判为页面失败。
- Supabase 表、RPC、RLS、认证用户和 `profiles` 是同一业务链。修改 VIP/账号逻辑时要核对真实 schema 和脚本；`profiles.id` 必须继续对应 `auth.users.id`。不得凭客户端模型猜数据库约束。
- 会员体系以金币为唯一来源：管理员按充值套餐给用户入账金币（`admin_recharge`）或带备注调整金币（`admin_adjust_coins`），用户用金币兑换会员（`exchange_vip`），被邀请人首充按比例给邀请人发放奖励。余额只能经 `SECURITY DEFINER` 函数写入且 `coin_ledger` 流水为账目真源；客户端钱包状态以 `CoinService` 为准。不得恢复管理员直接加减会员时长的接口，套餐与邀请参数改后台配置而非写死在客户端。迁移见 `database/migrations/002_coin_invite_membership.sql`、`003_remove_legacy_vip.sql`。
- 本项目已经在 `.codex/config.toml`（Codex）和 `.mcp.json`（Claude）配置项目级 MCP `supabase_zhenhe`，本机入口为 `http://127.0.0.1:8081/api/mcp`。涉及 Supabase 的 schema、表、迁移、SQL、日志、Advisor、项目 URL、publishable key 或类型生成时，应先检查并优先使用该 MCP 获取真实状态；用户明确要求修改数据库时，可直接通过 MCP 执行已授权范围内的操作，不要仅因新会话缺少历史上下文就让用户手工执行 SQL。
- 自托管 Supabase 位于 SSH 别名 `zhenhe-server`（`root@38.76.202.224:22`，仅密钥登录）的 `/www/supabase-project`（Docker Compose），对外 API 为 `https://supabase.zhenhewenyin.top`（宝塔 nginx 反代到 `127.0.0.1:8000` 的 Kong）。MCP 只允许经 SSH 隧道访问：Kong 的 `/mcp` 路由保持默认 403，禁止为 MCP 修改 Kong 白名单或 nginx 暴露到公网（反代后 Kong 无法区分公网与隧道来源）；隧道不可用时，先检查 `codex mcp list` 和本机 `127.0.0.1:8081`，再运行 `scripts/zhenhe_mcp_tunnel.sh` 重建 `127.0.0.1:8081 -> supabase-studio 容器 :3000` 隧道。不得在仓库、命令输出或回复中记录密码、数据库凭据、私钥或 service-role key。
- 旧项目 danbo 的服务器（SSH 别名 `danbo-server`）与数据库与本项目无关，仅在迁移任务中只读导出，禁止对其做任何写操作；本项目不得再使用其地址、密钥或 anon key。
- Supabase MCP 不扩大任务授权。查看、分析、核对类请求默认只读；只有用户明确要求修改时才执行 `execute_sql` 写操作、`apply_migration` 或其他数据库变更。执行前核对真实 schema、现有迁移和调用方，说明影响并保留回滚方案；删除数据、删表、修改 RLS/权限、认证或凭据等高风险操作必须再次确认精确目标，完成后验证真实数据库结果。
- 当前 HTTP 层存在兼容性 TLS 处理。安全调整属于高风险变更，必须先梳理所有调用方并走 OpenSpec；普通功能修改不得扩大不安全证书信任范围。

## 7. 持久化与模型兼容

- 新增 GetStorage box 必须在首次读取前完成 `GetStorage.init('<box>')`，通常放在 `AppSession.initService()`。测试中也必须显式初始化并清理隔离目录。
- 存储 key 优先集中到 `AppConstants` 或对应 Service 的私有常量，禁止在多个模块复制同一个裸字符串。
- 改名或改结构不能只写新格式：至少提供旧 key/旧 JSON 的读取兼容、一次性迁移或明确的回退策略。不得通过清空用户数据完成迁移。
- 观看历史按登录用户与 guest 分区，并会与云端合并；内容身份优先使用豆瓣 ID，其次名称+年份，最后才是源 URL+vodId。修改历史逻辑必须覆盖跨源同片、短剧剧集、进度、退出登录和同步场景。
- 修改 `MovieDetailEntity` 等核心实体时，必须检查 `copyWith`、`fromJson`、`toJson`、历史/收藏/下载序列化以及 snake_case 映射，不能只改字段声明。
- `lib/generated/json/**` 标记为生成文件。仓库目前没有可靠文档化的一键生成命令；不要批量手改或盲目运行生成器。确需改模型映射时，先确认生成来源，做最小兼容修改，并用实体往返测试锁定行为。

## 8. 视频、音频、直播与下载

- 播放器是最高风险区域。修改前至少检查 `PlayerController`、`VideoDetailController`、短剧播放器、直播播放器、画中画、历史保存和后端切换是否共享同一资源或状态。
- 快速切集、切源、滑动短剧和失败重试必须保证旧初始化任务失效；任何时刻同一播放表面只能有一个有效播放器和一个进度写入者，避免重叠声音、旧画面回写和 native use-after-free。
- 释放播放器时先停止/暂停，再移除 listener，最后 dispose；完成后清空引用、定时器和异步 token。不能只从 Widget 树移除视频组件。
- 修改播放进度时要同时核对普通影视与短剧：剧集索引必须裁剪到有效范围，短剧要保留 `isShortDrama`、当前剧集和断点续播信息。
- 后端切换必须通过现有播放器类型常量和注册路径完成，保留用户偏好与临时故障回退后的恢复逻辑。不要在单个页面偷偷覆盖全局后端。
- 直播、DLNA、PiP、后台音频、亮度/音量、横竖屏和桌面全屏都包含平台资源；新增入口必须有退出、后台、页面销毁和异常路径的恢复。
- 下载改动必须验证任务持久化、重启恢复、暂停/继续、临时文件、磁盘权限、移动端与桌面端目标目录，并优先复用现有测试的临时目录与平台 channel mock 模式。

## 9. UI、交互与平台分支

- 用户可见文案、错误提示和主要日志使用简体中文。代码命名遵循 Dart：文件 `snake_case`，类/枚举 `PascalCase`，变量/方法 `camelCase`。
- 优先复用 `lib/app/design/`（令牌与 `Zh` 组件）和 `lib/app/common/`，避免在页面中复制颜色、字号、圆角和平台判断。
- 所有页面至少考虑：手机窄屏、平板/大屏、桌面窗口、深浅色、键盘/遥控器焦点和返回键。平台特有 UI 用明确的 `GetPlatform`/`Platform`/`kIsWeb` 门禁，不能在不支持的平台提前初始化插件。
- 视觉控件全平台统一自绘（见 §15），不要在业务页面按系统版本分支实现不同外观。
- 修改路由、弹窗、播放器全屏或系统方向后，必须验证返回/关闭能恢复导航栈、System UI、方向、窗口全屏和输入焦点。
- 新增交互控件应提供合理的 tooltip/语义标签、禁用态、加载态、空态和失败重试，不以仅能点击的无说明图标作为唯一入口。

## 10. 依赖、平台工程与安全

- 包 API 或初始化方式不确定时，先使用已配置的 Context7 查询当前官方文档，重点包括 Flutter、GetX、Supabase、FVP、media_kit、video_player、GetStorage 和 InAppWebView；不要凭旧记忆猜 beta/新版 API。
- 依赖升级必须先看 `pubspec.lock` 的传递依赖和各平台最低系统要求。尤其注意 Plus 系列、`file_picker`、`flutter_inappwebview`、Apple CocoaPods/SPM 和 Windows `win32` 约束。
- 插件变更不能只提交 `pubspec.yaml`：运行 `pub get` 后检查 lockfile、iOS/macOS Pods、Linux/Windows generated plugin 文件和平台工程差异，只保留工具真实生成且与目标相关的修改。
- 不要直接编辑 Flutter 生成的 plugin registrant、`Generated.xcconfig` 等文件来“修复”依赖；应修正依赖或配置后重新生成。
- 不记录或输出密码、验证码、完整 access/refresh token、Authorization header、Cookie、私有下载地址或用户隐私。日志应包含阶段、对象 ID/数量、错误类型和必要上下文，不打印大响应体或二进制内容。
- Supabase anon/publishable key 是客户端配置，不等于允许加入 service-role key。任何服务端密钥、签名证书或管理员凭据都不得写入仓库。
- 不要在无明确授权时修改签名、Bundle ID、包名、entitlements、权限声明、最低系统版本、应用商店审核开关或发布渠道。
- 客户端可见业务面由后台能力开关决定（`docs/capability-gate.md`）：完整面固定五项入口，审核面为播放器 + 我的。页面按 `CapabilityService` 的能力结果渲染，不得用 `app.isReviewing` 判断业务可见性。首次 TestFlight 以审核面上架，通过后由后台切回 `full`。目标平台运行、安全、用户数据及内容授权仍须验证。

## 11. 修改与验证流程

- 修改应保持最小闭环：先写/补能复现问题的测试，再实现；若 UI 或原生行为无法自动测试，至少写可测试的纯逻辑并说明需要的设备验证。
- 使用 `dart format` 只格式化本次涉及的 Dart 文件，禁止对全仓库做无关格式化。
- 推荐验证顺序：
  1. `fvm dart format --output=none --set-exit-if-changed <touched.dart ...>`
  2. `fvm dart analyze <touched.dart 或相关目录>`
  3. `fvm flutter test <最相关测试文件>`
  4. 跨模块修改再运行 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`
  5. 依赖已安装时运行 `fvm flutter test --no-pub --reporter compact`；依赖有改动时先执行 `fvm flutter pub get`，不要加 `--no-pub`
- 全仓库 analyzer 目前可能含历史 info/warning；验收标准是本次不新增诊断且 0 ERROR。不能用“已有告警很多”跳过目标文件分析。
- 测试位于 `test/`。优先运行与修改直接对应的测试，例如：
  - 历史：`fvm flutter test test/app/services/history_service_test.dart`
  - 收藏：`fvm flutter test test/app/services/favorite_service_test.dart`
  - 搜索：`fvm flutter test test/app/modules/search/controllers/search_controller_test.dart`
  - 多源：`fvm flutter test test/app/modules/video_detail/controllers/multi_source_controller_test.dart`
  - 短剧/模型：`fvm flutter test test/app/data/movie_detail_entity_test.dart`
  - 下载：`fvm flutter test test/app/modules/music_player/services/music_download_service_test.dart`
- GetStorage/文件测试沿用现有范式：`TestWidgetsFlutterBinding.ensureInitialized()`、mock `plugins.flutter.io/path_provider`、独立临时目录、每个 case 前后清理，不能读写真实用户目录。
- 涉及插件、播放器后端、平台工程或依赖时，按影响平台至少补一个构建验证：Android Debug、iOS `--no-codesign` Debug、macOS Debug；Windows/Linux 在当前 Mac 无法真实验证时，必须说明并依赖对应 GitHub workflow，不能声称已通过。
- 完成前检查 `git diff --check`、`git status --short` 和目标 diff，确认没有临时日志、假数据、调试开关、意外生成文件或用户原有修改被覆盖。

## 12. 常用命令

- 安装依赖：`fvm flutter pub get`
- 查看设备：`fvm flutter devices`
- 运行应用：`fvm flutter run -d <device_id>`（入口 `lib/main.dart`）
- 静态检查：`fvm flutter analyze`
- 全部测试：`fvm flutter test`
- 指定测试：`fvm flutter test test/app/services/favorite_service_test.dart`
- 按名称聚焦：`fvm flutter test --plain-name "restores downloaded records" test/app/modules/music_player/services/music_download_service_test.dart`
- Android 调试构建：`fvm flutter build apk --debug`
- iOS 无签名调试构建：`fvm flutter build ios --debug --no-codesign`
- macOS 调试构建：`fvm flutter build macos --debug`

## 13. 构建发布禁区

- `scripts/build-zhenhe.sh` 是会修改状态的正式打包脚本，不是验证命令。它会执行 `flutter clean`、`pub get`、修改 `pubspec.yaml` 版本、构建 Android split APK 与 macOS ARM64 DMG，并写入 `~/Downloads/帧盒文音安装包/{MM-dd}/`。没有用户明确要求不得运行。
- 该脚本还会同步 `android/local.properties` 的 Flutter SDK 并使用代理环境变量；执行前必须再次确认工作区、版本号、签名环境和输出目录。
- Apple Silicon 本地不构建 Windows；正式 Windows 安装包以 `.github/workflows/build-windows.yml` 和 `packaging/windows/setup.iss` 为准。Linux 以 `.github/workflows/build-linux.yml` 为准。
- Flutter 版本调整时至少同步 `.fvmrc` 与活跃 workflows，并检查本地打包脚本是否还有硬编码。
- Android 发布签名只从本机 `android/key.properties` 读取（见 `docs/android_signing.md`）；keystore、密码和 `key.properties` 不得写入仓库、日志或回复，也不得为了能出包把签名值写回 `build.gradle.kts`。
- 不执行 `flutter clean`、删除 Pods/lockfile、清空缓存、重建平台目录或升级全部依赖来解决普通代码问题，除非证据表明它是必要步骤且不会破坏用户现有工作。

## 14. AI 交付标准

- 最终说明必须包含：完成了什么、修改了哪些文件、验证命令与结果、未能验证的平台/原因、仍需设备或后端确认的风险。
- “编译通过”不等于功能完成；播放、后台、投屏、权限、窗口、认证和云同步问题要明确区分静态检查、单元测试、构建、模拟器和真机证据。
- 不使用假数据或空实现冒充完成。若后端 schema、真实接口、账号、硬件或签名环境缺失，应保留能力门禁并准确说明阻塞项。
- 任何临时调试代码都应默认移除；若用户明确要求保留，必须限制在 Debug、避免敏感信息，并在交付中标注清理位置。

## 15. 视觉与导航规范

- 新增或改造页面时遵循 `docs/design/zhenhe_design.md`（沉浸影院风格）。只有一套品牌主题，外观为「跟随系统 / 浅色 / 深色」，由 `ThemeManager.currentAppearance` 管理、`currentBrightness` 为生效亮度。
- 颜色、字号、间距、圆角、动效只从 `lib/app/design/tokens/`（`ZhColors.of(context)`、`ZhTypography`、`ZhSpace`、`ZhRadius`、`ZhSize`、`ZhMotion`）或已映射令牌的 `AppColors` 读取；页面中不得写字面色值、`Colors.*`（透明除外）或 `withOpacity(`。确需新值时先补令牌并更新规范。
- 交互控件优先复用 `lib/app/design/components/` 的 `Zh` 组件（按钮、输入、分段、标签、海报卡、列表行、状态组件、标题栏、底栏、侧栏、弹层）；全平台统一自绘，不再引入液态玻璃或系统原生控件包。旧的 `LiquidGlass*`、`AppGlass*` 封装仅为兼容保留、内部已改用 `Zh` 组件，新代码不要再使用。
- 海报、视频画面、二维码保持清晰底面：海报文字只用 `ZhColors.scrim` 压暗渐变，二维码固定白底深码；叠在视频或封面上的播放控件可保留白 / 黑语义色。
- 根导航由能力结果生成：完整面为影视、短剧、直播、文音、我的五个入口，审核面为播放器、我的两个入口（`RootTabId`）。手机用 `ZhBottomBar`，宽度 ≥ 600 用 `ZhSideRail`（≥ 900 展开）；判断当前 Tab 一律用 `RootTabId`，不得写死下标。
- 媒体 Tab 切换时先等待播放器停止与原生控制器释放，再从 Widget 树移除视频画面；异步清理期间连续点击只保留最新目标 Tab，不能让旧初始化任务在切走后重新创建渲染表面。
- 共用确认、输入、面板、轻提示用 `showZhConfirm`、`showZhInput`、`showZhSheet`、`showZhToast`；输入控制器在弹层退出动画结束后释放。
- 视图样式可用 `test/support_style_source.dart` 的 `expectStyleClean` 做源码检查。
