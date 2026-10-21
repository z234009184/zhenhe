# 短剧分享识别实施任务

## 1. 分享解析契约

- [x] 1.1 新增 `test/app/services/shortplay/shortplay_share_api_test.dart`，使用现有 FixtureAdapter 覆盖整段文本 POST、正文签名、空输入、业务失败、错误结构、正整数 ID 校验、大 ID 精度、无剧名、请求取消和敏感标记；在新增接口实现前运行并确认因缺失能力失败。
- [x] 1.2 在现有 API 客户端增量实现独立分享接口及不可变结果模型，沿用敏感请求客户端和固定目标；确认 1.1 测试通过，且原有 API 客户端、搜索和目录测试继续通过。

## 2. 识别会话与首集请求

- [x] 2.1 新增 `test/app/modules/shortplay/controllers/shortplay_share_controller_test.dart`，以可控 Future 覆盖读取剪贴板、空/拒绝读取、自动仅一次、手动输入与重试、剧名兜底、重复提交和精确 ID 传递；先运行确认未实现时失败。
- [x] 2.2 实现页面 Controller 的单任务状态、可注入剪贴板/API/导航回调、输入与错误恢复，并生成 `ShortplayPlayerRequest(episodeIndex: 0, initialPositionMs: 0)`；确认 2.1 测试通过，分享全文不写入日志或历史。
- [x] 2.3 补充退出、返回动画窗口、读取迟到、服务响应迟到、退后台、关闭时取消与释放，以及播放器返回不自动重识别的测试；实现 generation、CancelToken 和可见性保护后全部通过。
- [x] 2.4 为既有 `shortplay_player_route_controller_test.dart` 补充分享请求覆盖旧历史的场景，验证有第十集续播记录时仍从第一集 0 秒开始，并运行已有播放请求与历史回归测试。

## 3. 页面、路由与首页入口

- [x] 3.1 新增 `test/app/modules/shortplay/shortplay_share_view_test.dart`，以平台 channel mock 和测试路由覆盖进入后自动识别、手动粘贴/清空/重试、忙碌禁用、错误文案、退出动画及返回；实现前确认对应测试失败。
- [x] 3.2 新增识别 View 与 lazy Binding，并在集中路由补齐 `SHORTPLAY_SHARE`；复用导航 Scaffold 和主题，确认 3.1 测试通过，只有新建页面触发自动流程。
- [x] 3.3 为目录标题区增加分享识别导航按钮，并扩展 `shortplay_catalog_view_test.dart` 验证入口、按钮语义、返回保留目录状态；验证 320 宽、2 倍字体与八套明暗主题无溢出且所有导航动作可操作。
- [x] 3.4 补充路由集成与平台门禁回归，确认目录 → 识别 → 现有独立播放器 → 返回链路不产生重复路由/播放器，不改变桌面、Web、审核模式和 Release 的现有门禁。

## 4. 自动检查与移动端构建

- [x] 4.1 仅对本次 Dart 文件执行 `fvm dart format --output=none --set-exit-if-changed <本次文件>` 与 `fvm dart analyze <本次文件>`；确认格式通过且没有新增诊断、0 ERROR。
- [x] 4.2 执行 `fvm flutter test --no-pub test/app/services/shortplay test/app/data/shortplay test/app/modules/shortplay` 和 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`；记录测试结果及历史告警，确认 0 ERROR、本次不新增诊断。
- [x] 4.3 执行 `fvm flutter build apk --debug` 与 iOS 已签名真机构建（本轮执行 Debug 构建及 Profile 构建）；确认产物或记录实际环境阻塞，不改依赖/签名、不运行正式打包脚本，不安装其他 iOS 模拟器运行时。
- [x] 4.4 检查 `git diff --check`、`git status --short` 及目标 diff；确认没有分享全文、调试开关、临时文件或无关改动，并以 `openspec validate add-shortplay-share-recognition --strict --no-interactive` 校验文档。

## 5. 真实接口与设备验收

- [ ] 5.1 在可用 Android/iOS 设备上用真实来源分享内容验证剪贴板读取、接口解析、第一集起播、无剧名兜底与播放后元数据；仅记录来源、阶段和结果，不输出私有链接、全文或签名。缺失设备/样本时保留本项未完成并说明。
- [ ] 5.2 在真实设备验证系统剪贴板拒绝、网络失败重试、请求中返回/返回手势、退后台及播放器返回，确认无迟到跳转、重叠声音或页面状态丢失；交付时分开列明静态/测试/构建与设备证据，不替其他短剧变更补记验收。


## 本轮验证记录（2026-10-15）

- 分享 API 测试已观察到缺失接口失败，接口实现后连同原有 API/搜索/目录共 29 项通过。
- 识别 Controller 测试已观察到能力缺失失败，实现后 12 项通过。
- 短剧范围回归：`fvm flutter test --no-pub --reporter compact test/app/services/shortplay test/app/data/shortplay test/app/modules/shortplay`，288 项通过。
- 全仓回归：`fvm flutter test --no-pub --reporter compact`，911 项通过、1 项跳过。
- 随后新增返回手势未提交时的复现测试，观察到 token 未取消的失败；修复后识别页与 Controller 共 17 项通过，并经同一审查者只读复核关闭问题。
- 13 个涉及的 Dart 文件格式校验通过。目标分析仅包含 96 条原有路由常量命名 info；最终识别 Controller、Binding、View 与页面测试分析为 `No issues found`。
- 全仓分析：`fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` 退出码 0，0 ERROR、10 warning、342 info；未修改历史诊断。
- Android：`fvm flutter build apk --debug --no-pub` 通过，产物 `build/app/outputs/flutter-apk/app-debug.apk`；未在 Android 真机验收。
- iOS：已签名 Debug 构建通过，但 Flutter 启动连接未完成，未据此声明安装成功。随后 Xcode Profile 构建通过（99.6 秒）；Flutter 提示默认 iphoneos 产物路径缺失，实际产物位于 `build/ios/Profile-iphoneos/Runner.app`。该实际 App 已通过 `codesign --verify --deep --strict`，二进制包含 `/shortplay-share`，并由 `devicectl device install app` 返回安装 success。未更改工程输出路径或签名配置。
- `git diff --check`、新增文件空白检查及 `openspec validate add-shortplay-share-recognition --strict --no-interactive` 通过。
- 原始分享内容不进入日志、搜索历史或云端；设备实际分享解析、播放、授权与手势验收保留第 5 节未完成状态，等待用户反馈。
- 本轮只增量修改分享 API/结果模型、目录入口和集中路由，新增识别 Controller/Binding/View，新增三份分享测试并扩展目录和首集播放测试。修改前副本核对确认未覆盖既有短剧实现；构建工具产生的 Gradle 缓存变化保留，不作为功能代码。

- iPhone 17 最终安装和启动：`devicectl device install app`、`devicectl device process launch --terminate-existing` 均返回 `success`，目标沿用 `com.danbo.dbxq3`，新进程 ID 为 20434。此证据只证明新包已安装并启动，不代替用户的分享解析与播放验收。

### 本轮代码文件

- 新增 `lib/app/modules/shortplay/controllers/shortplay_share_controller.dart`。
- 新增 `lib/app/modules/shortplay/bindings/shortplay_share_binding.dart`。
- 新增 `lib/app/modules/shortplay/views/shortplay_share_view.dart`。
- 扩展 `lib/app/services/shortplay/shortplay_api_client.dart` 和 `lib/app/data/shortplay/shortplay_models.dart`。
- 修改 `lib/app/modules/shortplay/views/shortplay_catalog_view.dart`、`lib/app/routes/app_pages.dart`、`lib/app/routes/app_routes.dart`。
- 新增 `test/app/services/shortplay/shortplay_share_api_test.dart`、`test/app/modules/shortplay/controllers/shortplay_share_controller_test.dart`、`test/app/modules/shortplay/shortplay_share_view_test.dart`。
- 扩展 `test/app/modules/shortplay/shortplay_catalog_view_test.dart`、`test/app/modules/shortplay/controllers/shortplay_player_route_controller_test.dart`。
- Windows/Linux/macOS 未做设备验收：本功能沿用现有移动端入口门禁，未新增桌面入口或改动平台工程。Android 已通过构建，真实剪贴板与播放仍需相应设备验收。


### 真机反馈修正：分享识别页顶部安全区（2026-10-15）

- 用户反馈原生导航下正文贴顶；`SafeArea(top: false)` 忽略了导航外框通过 MediaQuery 传入的状态栏与原生标题栏避让距离。恢复默认顶部 SafeArea，业务内容与导航结构不变。
- 先补布局回归并复现：原生导航下正文实际 y=20，期望 y=126（62 状态栏 + 44 导航栏 + 20 正文内边距）。修复后原生路径正确避让，Flutter 导航路径保持 y=154，不重复留白。
- 本轮代码只修改 `lib/app/modules/shortplay/views/shortplay_share_view.dart` 和 `test/app/modules/shortplay/shortplay_share_view_test.dart`。
- `fvm flutter test --no-pub --reporter compact test/app/modules/shortplay/shortplay_share_view_test.dart test/app/modules/shortplay/controllers/shortplay_share_controller_test.dart test/app/modules/shortplay/shortplay_navigation_safe_area_test.dart`：21 项通过。
- `fvm dart analyze` 两个涉及文件：No issues found；格式与 `git diff --check` 通过。真机视觉仍待更新安装后用户复测。

- 本次安全区修复的已签名 iOS Profile 构建通过（67.9 秒），实际产物晚于源文件修改时间，`codesign --verify --deep --strict` 通过。
- 更新安装时 CoreDevice 返回 4016，目标 iPhone 17 的 tunnelState 为 unavailable、DDI 服务不可用。本次尚未安装到手机，等待用户恢复连接并解锁后继续；不把构建成功记为真机视觉通过。

- 用户恢复连接并解锁后，顶部安全区修复版重新安装与前台启动均由 devicectl 返回 success；真机视觉效果仍等待用户复测。
