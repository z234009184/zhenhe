# 短剧后台继续观看卡片：实现与验证

日期：2026-10-16。对应 OpenSpec：`add-shortplay-resume-card`。用户已批准实时活动扩展、App Group 和 Android 通知权限配置。

## 实现范围

- 新 shortplay 播放退到后台保持暂停，系统卡片展示应用品牌、真实封面、剧名、观看集数和“继续播放”。
- 点击正文/按钮后在 App 前台恢复；现有会话复用，进程回收后按当前身份的本地历史重新走目录、解析或缓存链路。
- iOS 16.2+ 使用实时活动与灵动岛；前台先准备活动，后台更新快照。Android 使用独立、安静、可滑走的通知频道，不新增前台服务。
- 保存一条独立版本化恢复索引；不改变旧记录格式，不持久化播放 URL/解密参数。账号切换、历史关闭/删除、退出播放、定时停止及其他媒体取得所有权后使入口失效。
- 处理重复点击、上轮 Scene 点击迟到、前台点击后的标识轮换、切集期间无有效快照、后台/前台交错、冷启动导航未就绪、等待旧页面关闭时外部取消。
- 续播等待已有登录和应用隐私锁退出；保留正式短剧入口门禁、主 Bundle ID、原签名团队和主 App iOS 15.0。桌面不初始化移动端卡片通道。

## 文件归属

| 范围 | 主要文件 |
| --- | --- |
| Flutter 卡片与导航 | `lib/app/services/shortplay/shortplay_resume_card_service.dart`、`shortplay_resume_navigation.dart` |
| 本地索引与媒体互斥 | `lib/app/services/shortplay/shortplay_library_service.dart`、`lib/app/services/media_playback_coordinator.dart` |
| 播放与启动接线 | 新短剧 player Binding、Route/Playback Controller、`lib/app_session.dart`、`lib/main.dart` |
| iOS | `ios/Runner/ShortplayResumeCardBridge.swift`、`ShortplayResumeProtocol.swift`、`ShortplaySceneDelegate.swift`、`ios/ShortplayResumeWidget/`、主/扩展 entitlements、Info.plist、Xcode 工程 |
| Android | `ShortplayResumeCardManager.kt`、`ShortplayResumeCardState.java`、MainActivity、Manifest、两套通知布局和文案资源 |
| 测试 | 卡片服务/真实播放路由测试、library/media 回归、`ios/ResumeCardTests/`、`android/app/src/test/` 与原生测试脚本 |

## 已验证

- 最终目标 Flutter 回归 **45 项通过**，包括新卡片服务、真实短剧播放路由、library、媒体协调、身份切换记录路由、播放器退出界面。
- `bash android/scripts/test-shortplay-resume-card.sh`：**30 条原生断言通过**。
- `xcrun swiftc ios/Runner/ShortplayResumeProtocol.swift ios/ResumeCardTests/main.swift ...`：原生协议测试通过，包括受控 URL、过期/未知标识、单次消费、上轮迟到点击和手动移除策略。
- 本次 13 个 Dart 文件格式检查通过；目标 `fvm dart analyze` 无诊断。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR。与 HEAD 独立源码副本比较，无新增唯一诊断；既有兼容插件的 `include_file_not_found` 两条可能重复输出。
- `fvm flutter build apk --debug`：成功，最终增量 59.2 秒。APK 实际包含 `POST_NOTIFICATIONS`、非导出的滑走 Receiver 和两套布局；调试内核包含最终导航门禁源码。
- `fvm flutter build ios --debug --no-codesign`：成功，最终增量 Xcode 60.0 秒。最终调试内核晚于源码，已嵌入 `Runner.app/PlugIns/ShortplayResumeWidget.appex`。
- 主 App/扩展均为 `1.0.2+26101001`；主 App iOS 15.0、扩展 iOS 16.2；App Group 双方均为 `group.com.danbo.dbxq3.shortplay`，ActivityKit 弱链接，保留旧系统启动兼容。
- Widget 扩展单独通过真机 SDK 无签名构建和现有 iOS 27.0 Simulator SDK 构建。未安装其他模拟器运行时。
- 独立代码检查发现的切集旧卡片、快速前后台缺卡片、导航取消和前台已消费标识复用问题已修复，并补入回归测试。

## 全仓测试的既有失败

全仓命令为 `fvm flutter test --no-pub --reporter compact`，最终冻结源码运行结果为 **955 项通过、1 项原有跳过、1 项失败**。分享页测试 `shortplay_share_view_test.dart` 的“窄屏大字体识别页可滚动且不溢出”断言失败：滚动后“开始识别”未命中可点击区域。

已使用 `git archive HEAD lib test` 建立独立源码副本和独立包配置，在该未修改源码上运行同一测试，同样失败（6 项通过、1 项失败）。本次不修改分享页或降低断言。全仓运行结果不记为全部通过。

## 设备与签名验收

以下不能由单元测试或无签名构建替代，仍需实机验收：

- iOS 锁屏/灵动岛实际外观、长标题/大字体、真实海报共享、解锁后继续当前集及进度；系统回收后冷启动、手动结束进程、滑走卡片和系统活动寿命。
- Android 13+ 首次授权/拒绝/撤销、通知频道关闭、锁屏隐私、正文/按钮热冷启动、返回栈、字体缩放及厂商系统差异。
- 两端实际短剧与其他媒体切换、定时停止、账号变化/清空历史、断网/缓存续播和快速反复前后台的设备表现。
- 用户指定直接运行在 iPhone 17，不使用模拟器。已停止模拟器验证并关闭模拟器，未在模拟器安装或运行本 App。
- 初次真机 Profile 构建因 Xcode 未登录开发者账号、现有描述文件缺少 App Group 而失败。用户随后自行登录，Xcode 自动更新了主 App/扩展描述文件；实际签名 entitlements 与描述文件均包含 `group.com.danbo.dbxq3.shortplay`，团队保持原团队且两份描述文件均包含目标 iPhone 17。
- 登录后 `fvm flutter build ios --profile` 成功，Xcode 构建 100.2 秒，产物 103.9 MB；`codesign --verify --deep --strict build/ios/iphoneos/Runner.app` 通过。主 App/扩展版本保持 `1.0.2+26101001`。
- 使用 `devicectl device install app` 在物理 iPhone 17 覆盖安装成功，随后 `device process launch` 成功。进程列表确认本次安装路径下的 Runner 持续运行，截图确认已进入真实首页。未卸载应用或清除数据，未更换证书/团队；Profile 版本可脱离调试器运行。
- 真机证据目前覆盖签名、安装和正常启动。锁屏卡片展示、点击续播和其他设备交互清单仍待逐项实测，不以启动截图代替。
- 用户随后确认：iPhone 17 已能正常看到卡片并点击继续播放。该反馈覆盖基本展示与点击链路，冷启动、权限变化和其他边界清单仍待单独验收。
- Windows/Linux 未在当前 Mac 真实构建；本能力由移动端门禁隔离。既有桌面不调用移动插件的回归仍保留。

## 产物与证据

- Android：`build/app/outputs/flutter-apk/app-debug.apk`。
- iOS 真机签名 Profile：`build/ios/iphoneos/Runner.app`（已覆盖之前的无签名调试产物）。
- 最终目标测试：`/private/tmp/shortplay-resume-target-tests-delivery.log`。
- 全仓测试：`/private/tmp/shortplay-resume-stable-all-tests.log`。
- HEAD 分享页基线：`/private/tmp/shortplay-resume-head-share.log`。
- 目标分析：`/private/tmp/shortplay-resume-delivery-analyze.log`。
- 全仓/HEAD 分析：`/private/tmp/shortplay-resume-full-analyze-final.log`、`/private/tmp/shortplay-resume-head-analyze.log`。
- Android 最终构建/Manifest：`/private/tmp/danbo-resume-android-final-incremental-build.log`、`/private/tmp/danbo-resume-android-apk-manifest-final.txt`。
- iOS 最终构建：`/private/tmp/danbo-resume-ios-final-incremental-build.log`。
- iPhone 17 Profile 签名构建失败：`/private/tmp/danbo-resume-ios-profile-iphone17-build.log`。
- 登录后签名构建：`/private/tmp/danbo-resume-ios-profile-iphone17-signed-build.log`。
- iPhone 17 安装/启动/进程记录：`/private/tmp/danbo-resume-iphone17-install.json`、`/private/tmp/danbo-resume-iphone17-launch.json`、`/private/tmp/danbo-resume-iphone17-processes.json`。
- iPhone 17 启动截图：`/private/tmp/danbo-resume-iphone17-launch.png`。

## 回滚

先停用卡片发布，并在启动时清理本功能的系统活动/通知，再移除桥、扩展与相关能力配置。只删除独立卡片索引及共享海报，保留全部短剧历史、缓存和原模块数据；不重置播放器后端或全局媒体设置。

## 应用图标显示修复

用户反馈锁屏/通知区域与灵动岛缺少应用图标。原扩展资源虽包含 `DanboBrand`，但实际编译为 1024×1024 的 1x 图，原始尺寸达 1024pt，而显示区域只有 20pt；灵动岛最小与展开样式也未放置应用图标。

将既有应用图标制作成 20/40/60 像素的 1x/2x/3x 资源，统一为 20pt，明确使用原色渲染；锁屏头部、灵动岛紧凑/最小/展开样式共用 `ResumeAppIcon`。不改主 App 图标、权限、播放和续播协议。Apple 文档说明实时活动图片过大可能影响呈现：[Displaying live data with Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)。

本次核对源码及最终 `Assets.car` 三档资源均为 20pt，原生续播协议测试通过；`fvm flutter build ios --profile` 成功（Xcode 49.6 秒），`codesign --verify --deep --strict` 通过。已在 iPhone 17 覆盖安装并启动，保留用户数据。图标最终外观仍需用户重新播放短剧、退后台生成新卡片后确认，不把资源检查当成设备显示验收。

证据：`/private/tmp/danbo-resume-icon-profile-build.log`、`/private/tmp/danbo-widget-assets-after.json`、`/private/tmp/danbo-resume-icon-iphone17-install.json`、`/private/tmp/danbo-resume-icon-iphone17-launch.json`。
