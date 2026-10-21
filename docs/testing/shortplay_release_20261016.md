# 短剧 Release 入口开放与重新打包

用户于2026-10-16明确要求移除Release限制，使四个iOS包名和Android正式包显示新短剧模块，保留其他行为并重新打包。

## 修改

- `lib/app/services/shortplay/shortplay_platform_policy.dart`：移除正式入口的 `!releaseMode` 条件；审核模式、`SHORTPLAY_VALIDATION=false`、Web和桌面仍不开放入口。Root与系统卡片恢复继续使用相同策略，不新增包名特判。
- `lib/app/modules/shortplay/controllers/shortplay_player_route_controller.dart`：正式播放会话按Android/iOS平台能力检查原生库，避免继承验证控制器后在Release中被禁止播放。独立 `ShortplayValidationController` 的非Release诊断限制保持原样。
- `test/app/services/shortplay/shortplay_platform_policy_test.dart`：覆盖六个平台的Release/非Release、审核、显式关闭及Web门禁。
- `openspec/changes/complete-mobile-shortplay-module/`：按本次授权更新Release规则及任务，保留原有未完成的设备验收，不将“入口出现”视为全部播放功能已验收。
- `docs/ios_bundle_variants.md`：改为以配置文件实际选择为准，避免文档中的示例包名被误读为当前选中值。

## 测试与分析

- 修改前新增Release准入用例：Android与iOS的两项Release用例按预期失败；修改后策略12项均通过。
- `fvm flutter test --no-pub` 定向运行策略、真实根导航、正式播放器、短剧续播卡片与模块闭环：**52项通过**。
- `fvm dart analyze` 本次三个Dart文件：**No issues found**。
- `fvm dart format --output=none --set-exit-if-changed` 本次三个Dart文件：**0 changed**。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：**0 ERROR**，354条info/warning，与前轮分析规范化比较无新增唯一诊断；目标文件无诊断。
- `fvm flutter test --no-pub --reporter compact`：**1019通过、1项原有跳过、1项原有失败**。失败仍为 `test/app/modules/shortplay/shortplay_share_view_test.dart` 的“窄屏大字体识别页可滚动且不溢出”，前轮已在独立HEAD副本复现，本轮未修改分享页面或降低断言。

## 构建与安装包

- 版本保持用户当前的 **1.0.2+26101601**，默认包名选择保持 **com.danbo.dbxq3**。
- `fvm flutter build ios --release`：dbxq3成功，Xcode129.0秒，91.2MB。沿用现有团队和开发签名，没有使用旧的App Store导出配置。
- 其他三个包名分别使用 `xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' -xcconfig ios/BundleIds/<包名>.xcconfig -allowProvisioningUpdates -disableAutomaticPackageResolution -skipPackageUpdates build`；逐包立即校验并打包，避免同一DerivedData目录的后续构建覆盖前一产物。
- 每个iOS成品运行 `ios/ResumeCardTests/check_build.py --app <本次真实App> --bundle-id <包名> --signed` 及 `codesign --verify --deep --strict`；核对实际主/扩展Bundle ID、App Group、Scheme、主/扩展版本、签名团队和描述文件授权。IPA采用仓库既有 `package_ipa` 函数保留权限和符号链接，再检查ZIP完整性、Payload、两份Info.plist与Dart AOT产物。
- `fvm flutter build apk --release`：成功，Gradle102.4秒，187.6MB；使用项目现有Release签名。`apksigner verify`通过，APK包含arm64-v8a、armeabi-v7a和x86_64，未开启debuggable，包名 `com.danbo.danbo`、版本号和构建号正确。
- 输出目录：`build/releases/shortplay-release-20261016-154522/`。最终五份产物、字节数及SHA256列在目录内 `manifest.json` 和 `SHA256SUMS`。
- 最终四份IPA各约35.8MiB，Android通用APK约178.9MiB；重新读取五份成品验证ZIP完整性、字节数及SHA256全部通过。`openspec validate complete-mobile-shortplay-module --strict`、`git diff --check`通过。
- iOS为Release代码模式加现有开发签名，适用于相应描述文件允许的设备；对外分发/重签名仍需同时保留主应用、实时活动扩展及其对应App Group权限，不等同于生成新的分发描述文件。

## 真机证据与边界

- dbxq3 Release已覆盖安装至物理iPhone17，未卸载或清数据。首次启动因手机锁定被拒绝；用户解锁后成功启动，截图显示“首页/电视/短剧/我的”四项。用户随后明确确认：“已确认，短剧入口可以正常看到，没问题”。
- 其他三个iOS包名完成构建、实际签名及打包检查，本轮未分别安装真机；Android本轮未做真机UI/播放验收。未使用模拟器。
- 本轮用户确认仅覆盖iPhone17的Release入口，不能补记完整播放、切集、后台、缓存、投屏或多设备矩阵为通过。Windows/Linux/macOS入口仍隐藏，本轮不构建桌面平台。
- 没有运行正式发布脚本、自动改版本、clean、升级依赖、清缓存、提交、推送或发布。Flutter自动调整的Xcode工程格式经结构化比较确认等价后恢复，保留开始时已有平台工程修改、Info.plist、版本、依赖锁及包名选择。

## 证据路径

- `/private/tmp/shortplay-release-policy-red.log`、`shortplay-release-target-tests.log`、`shortplay-release-target-analyze.log`。
- `/private/tmp/shortplay-release-all-tests.log`、`shortplay-release-full-analyze.log`；原有失败基线 `/private/tmp/shortplay-resume-head-share.log`。
- `/private/tmp/shortplay-release-ios-flutter-build.log`、`shortplay-release-dbxq-xcode.log`、`shortplay-release-dbxq1-xcode.log`、`shortplay-release-dbxq2-xcode.log`、`shortplay-release-android-build.log`。
- `/private/tmp/shortplay-release-iphone17-install.json`、`shortplay-release-iphone17-launch-unlocked.json`、`shortplay-release-iphone17-launch-final.json`、`shortplay-release-iphone17-final.png`。

回退时可恢复两个Dart生产文件的本次差异并重新构建，重新隐藏Release入口及正式播放检查；不回退其他用户平台修改，不清除历史、缓存或用户数据。
