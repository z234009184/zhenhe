# 普通影视继续观看卡片：实现与验证

日期：2026-10-16。对应已批准变更 `add-video-resume-card`。用户确认保留画中画、定时后台播放和投屏；完成测试与构建后直接覆盖安装至物理 iPhone 17，不使用模拟器。

## 实现

- 普通影视在有效播放后常规退后台暂停，系统卡片展示应用图标、真实海报、片名、实际剧集/播放条目及原片时间轴进度，点击回到 App 续播。
- 普通影视和新短剧共用一个原生桥、一个系统目标及发布/点击队列；保留短剧既有离线恢复、正式入口门禁和修正后的 20pt 三档图标。
- 新通用版本化索引仅引用真实历史，最长 8 小时，旧短剧索引校验后一次性接管；迁移与写盘失败降级卡片，不阻断应用启动。
- HistoryService 增加真实落盘确认、身份/删除会话和变更通知，保留旧 JSON、分区和云端格式。普通播放页面的进度、后台、刷新与退出保存统一绑定原身份会话，避免退出账号或删除后被迟到写入恢复。
- 保留 PiP starting/active/stopping、定时后台播放与投屏；iOS 通过只读 AirPlay 输出路由检测排除，未知状态保守不发卡片。系统后台 Play 门禁独立于历史开关和卡片可用性。
- 失效操作核对调用 owner，旧短剧页面与异步销毁不得清除新目标。冷热点击仍等待隐私锁/登录退出和导航就绪，异步操作后复核取消代次。

## 主要文件

| 范围 | 文件 |
| --- | --- |
| 共享核心、索引、桥和普通记录适配 | `lib/app/services/playback/` |
| 短剧兼容与启动/路由接线 | `lib/app/services/shortplay/shortplay_resume_card_service.dart`、`shortplay_resume_navigation.dart` |
| 普通播放与历史 | `lib/app/common/video_player/player_controller.dart`、`lib/app/modules/video_detail/controllers/video_detail_controller.dart`、`lib/app/services/history_service.dart` |
| 短剧 owner 清理 | `lib/app/modules/shortplay/controllers/shortplay_player_route_controller.dart` |
| iOS | 既有 `ShortplayResumeCardBridge`/协议、共享 Activity 状态、Widget 视图及原生测试 |
| Android | 既有 State/Manager、通知副标题布局/文案与原生测试 |
| 测试 | `test/app/services/playback/`、`history_resume_persistence_test.dart`、`player_controller_resume_card_test.dart` 及短剧回归 |

## 验证记录

- Android 原生脚本：39 条断言通过；Kotlin 与资源单独编译通过。
- Swift 原生协议：旧/新副标题、旧 Activity 解码、AirPlay/本地/未知路由及已有 token 协议测试通过。执行时须包含 `ios/ShortplayResumeWidget/ShortplayResumeAttributes.swift`。
- 真实 GetStorage 测试覆盖提交前不可见、串行写/清除、主文件失败回滚、迁移标记失败、未知 schema、畸形 token、过期与单次迁移。
- 真实 PlayerController 接线测试覆盖暂停完成后发布、前台恢复、inactive、hidden/paused 幂等、历史关闭后的后台 Play 防护、PiP/定时排除、等待资源释放及切号/删除/清空后的迟到保存拒绝。
- 最终目标回归 **113 项通过**（包含新原生通道查询/事件、普通播放器、真实历史/索引、共享核心、路由替换与原短剧/HLS/媒体协调回归）。
- 全仓冻结源码测试 **1011 项通过、1 项原有跳过、1 项原有失败**；唯一失败仍为下述 HEAD 已复现的分享页大字体用例。全仓发现测试文件后另加的两项原生桥 Dart 通道测试已包含在最终目标回归中。
- 本次 19 个 Dart 文件格式确认通过；目标 `fvm dart analyze` 无诊断。全仓 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` 为 0 ERROR、350 条原有诊断，与上一轮基线规范化比较无新增唯一诊断。
- `fvm flutter build ios --profile` 成功（Xcode 109.6 秒，103.1 MB）；主/扩展签名与 `codesign --verify --deep --strict` 通过，App Group/团队/设备描述文件正确，版本保持 `1.0.2+26101001`，AOT 二进制晚于最终生产源码。扩展实际 `Assets.car` 含 20/40/60 像素三档图标，均为 20pt。
- `fvm flutter build apk --debug` 成功（Gradle 82.8 秒），产物 `build/app/outputs/flutter-apk/app-debug.apk`，320438074 字节，SHA-256 为 `2dff1645ceedd932e939afed28921aff39c1323e538edfc0d08d90ff2b56e103`。实际 APK 含通知权限、既有私有滑走 Receiver 及两套通知布局。保留原有 AGP、Java 兼容与 SPM 回退提示，不为消除既有提示升级依赖。
- 初次安装因 iPhone 17 连接不可用报 CoreDevice 4016；用户重新连接并解锁后，已成功覆盖安装同一签名产物并启动 `com.danbo.dbxq3`。核对安装目录对应的 Runner 进程，随后重新启动并截图确认 App 首页已显示。保留用户数据，没有卸载、改版本或使用模拟器；安装/启动不代替下述系统卡片交互验收。

## 已有基线与其他修改

前一轮短剧交付已在独立 HEAD 副本复现 `shortplay_share_view_test.dart` 的“窄屏大字体识别页可滚动且不溢出”失败，证据 `/private/tmp/shortplay-resume-head-share.log`。本轮不降低该断言或修改分享页。

工作中另有 `third_party/danbo_shortplay_native/android/` 三个原有文件出现修改，不属于本轮续播卡片实现；保留其当前内容，不重置、不归为本轮修复。

## 仍需设备验收

- iPhone 17：普通电影/电视剧锁屏及各岛样式、热/系统回收后冷启动、真实海报/条目/进度、正文与按钮、快速切集切源和新短剧回归。
- 真实 PiP、定时到期、DLNA/AirPlay 接收端、网络/下载缓存、账号与隐私锁实际交互。
- Android 13+ 通知授权、拒绝/撤销/频道关闭、系统返回栈、锁屏隐私和厂商差异；当前没有已确认可用 Android 真机。
- Windows/Linux 无当前 Mac 本地构建证据；本能力保持移动端门禁，不声明 Web 支持。

## 回滚

先停用普通影视发布并清理通用系统入口，再撤回普通影视适配；保留可工作的短剧通路、真实历史和缓存。仅清除独立通用索引，不修改用户历史格式、云端 schema 或播放器偏好，不卸载应用或清数据。

## 证据路径

- 最终目标测试：`/private/tmp/video-resume-delivery-target-tests.log`。
- 最终全仓测试：`/private/tmp/video-resume-all-tests-final.log`。
- 目标/全仓分析：`/private/tmp/video-resume-target-analyze-final.log`、`/private/tmp/video-resume-full-analyze-final.log`。
- 格式确认：`/private/tmp/video-resume-format-confirmed.log`。
- iOS/Android 构建：`/private/tmp/video-resume-ios-profile-build.log`、`/private/tmp/video-resume-android-debug-build.log`。
- 图标资源核对：`/private/tmp/video-resume-widget-assets-final.json`。
- 设备连接与失败安装：`/private/tmp/video-resume-devices-before-install.json`、`/private/tmp/video-resume-iphone17-install.json`。
- 重连后安装/启动：`/private/tmp/video-resume-devices-reconnected.json`、`/private/tmp/video-resume-iphone17-install-reconnected.json`、`/private/tmp/video-resume-iphone17-launch.json`、`/private/tmp/video-resume-iphone17-processes.json`、`/private/tmp/video-resume-iphone17-fresh-launch.json`；App 首页截图 `/private/tmp/video-resume-iphone17-fresh-launch.png`。

OpenSpec 当前实现/自动验证/构建/交付记录共完成 12/14 项；4.3 的真机安装与启动已完成，4.3、4.4 尚余系统交互验收，不能以主机测试或启动截图代替。未执行提交、推送或归档。

## 同日跟进：缩短灵动岛收起状态

- 用户反馈后台灵动岛过长。定位到 `ios/ShortplayResumeWidget/ShortplayResumeWidget.swift` 的 `compactTrailing` 展示完整剧集/进度副标题，最多占用 120pt。
- 将其改为 12pt 播放符号，容器固定 16×20pt；左侧保留原 20pt 应用图标。普通影视与短剧共用此布局；锁屏、长按展开、点击恢复 URL 和无障碍详细描述保留。整条灵动岛的最终外形与最低宽度仍由系统决定。
- 本次仅修改该 SwiftUI 展示及本记录，没有 Dart/Android、协议、签名或权限配置变更。未新增与实现重复的布局断言测试。
- Swift 原生协议回归通过：`xcrun swiftc ios/Runner/ShortplayResumeProtocol.swift ios/ShortplayResumeWidget/ShortplayResumeAttributes.swift ios/ResumeCardTests/main.swift -o /private/tmp/resume-island-native-tests && /private/tmp/resume-island-native-tests`。
- `fvm flutter build ios --profile` 成功（Xcode 49.7 秒，103.1MB）；`codesign --verify --deep --strict build/ios/iphoneos/Runner.app` 及 `git diff --check` 通过，编译后的扩展晚于本次源码修改。
- 已覆盖安装至物理 iPhone 17，启动 `com.danbo.dbxq3` 并确认对应安装目录的进程 28291 存在；未使用模拟器、卸载或清数据。尚未实际观察用户播放后新建活动的收起/展开及点击交互，仍保留上述设备验收项。
- 证据：`/private/tmp/resume-island-compact-ios-build.log`、`/private/tmp/resume-island-compact-install.json`、`/private/tmp/resume-island-compact-launch.json`、`/private/tmp/resume-island-compact-processes.json`。
