# iOS 四个包名续播卡片兼容：验证记录

日期：2026-10-16。用户要求 `com.danbo.dbxq`、`com.danbo.dbxq1`、`com.danbo.dbxq2` 与既有 `com.danbo.dbxq3` 使用相同的锁屏/灵动岛继续观看能力，并说明后续打包需要修改的位置。

## 完成内容

- `ios/AppIdentity.xcconfig` 为唯一选择入口，包含 `ios/BundleIds/` 中目标包名的配置；Debug、Profile、Release 和 Widget 共用该入口。
- Xcode 主应用和扩展 Bundle ID、两份 entitlements、两份 Info.plist 中的 App Group/点击 Scheme 都从同一配置展开。四套分别使用独立共享组及点击协议，保留 `dbxq3` 的 `danbo-shortplay`。
- Swift 主应用和 Widget 读取各自编译后的 Info.plist 配置；缺失或未展开时禁用入口，不静默回退为 `dbxq3`。原生 URL 接收只接受当前包名的 Scheme，并保留 token 校验、单次消费及原有冷热启动链路。
- 原有 20pt 应用图标、紧凑灵动岛、锁屏/展开内容、普通影视/短剧编排及 PiP/投屏行为未调整。
- 保留开始时已有的 Xcode 工程格式修改和 Info.plist 重排，默认选择恢复为用户原先的 `dbxq2`。没有改签名团队、版本、依赖或其他平台，没有执行正式打包脚本、clean、提交或推送。

## 修改位置

| 范围 | 文件 |
| --- | --- |
| 集中入口与四套选择 | `ios/AppIdentity.xcconfig`、`ios/BundleIds/*.xcconfig` |
| 构建接线 | `ios/Flutter/Debug.xcconfig`、`Release.xcconfig`、`ios/ShortplayResumeWidget/Widget.xcconfig`、`ios/Runner.xcodeproj/project.pbxproj` |
| 实际权限与元数据 | `ios/Runner/Runner.entitlements`、`Info.plist`、`ios/ShortplayResumeWidget/ShortplayResumeWidget.entitlements`、`Info.plist` |
| 配置读取、海报与点击 | `ios/ShortplayResumeWidget/ShortplayResumeAttributes.swift`、`ShortplayResumeWidget.swift`、`ios/Runner/ShortplayResumeProtocol.swift`、`ShortplayResumeCardBridge.swift` |
| 回归与成品检查 | `ios/ResumeCardTests/main.swift`、`check_build.py` |
| 打包说明 | `docs/ios_bundle_variants.md` |

## 验证结果

1. 修复前实际 Xcode 设置显示主应用 `dbxq2`、扩展 `dbxq3.ShortplayResumeWidget`；成品一致性检查先失败，指出缺少当前包名的 App Group 配置。
2. 原生协议回归通过，覆盖四套 URL 生成/接收、其他三个版本的 URL 拒绝、配置缺失或未展开时拒绝，以及既有副标题、旧 Activity 解码、过期/单次消费等用例：

   ```bash
   xcrun swiftc ios/Runner/ShortplayResumeProtocol.swift \
     ios/ShortplayResumeWidget/ShortplayResumeAttributes.swift \
     ios/ResumeCardTests/main.swift -o /private/tmp/danbo-multi-id-native-tests
   /private/tmp/danbo-multi-id-native-tests
   ```

3. 使用真实 `xcodebuild -showBuildSettings -json` 及 `check_build.py --settings` 验证四个包名 × Debug/Profile/Release，共 12 组全部通过。默认入口不加命令行覆盖另行核对为 `dbxq2`。
4. `fvm flutter build ios --profile --no-pub` 当前 `dbxq2` 签名构建通过（Xcode 76.0 秒，103.1MB）。随后逐包执行以下 Xcode 构建，四套均成功：

   ```bash
   xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner \
     -configuration Profile -sdk iphoneos -destination 'generic/platform=iOS' \
     -xcconfig ios/BundleIds/com.danbo.dbxq.xcconfig \
     -allowProvisioningUpdates -disableAutomaticPackageResolution -skipPackageUpdates build
   ```

   对其他三套分别使用对应 `.xcconfig`。最后构建 `dbxq2`，与仓库默认选择一致。
5. 每套构建后立即对日志确认的实际 `.app` 运行 `check_build.py --app <实际路径> --bundle-id <本次包名> --signed`，主应用、Widget、版本、共享组、点击 Scheme、签名和描述文件授权检查通过。直接 Xcode 构建产物位于 DerivedData，不把旧 Flutter 输出目录误当本次成品。
6. `dbxq` 首次命令行构建因旧描述文件缺少 App Group 及命令行账号不可用失败；通过已登录的 Xcode 原团队自动签名同步主应用和扩展后，重试成功。`dbxq1` 同样在 Xcode 原团队同步后完成签名成品检查。未索取凭据、切换团队或撤销证书。
7. `plutil -lint` 检查两份 Info.plist、两份 entitlements 和 Xcode 工程通过；`git diff --check` 通过。

## 证据

- 修复前后设置：`/private/tmp/danbo-ios-identities-before.json`、`/private/tmp/danbo-ios-identities-after.json`。
- 12 组设置：`/private/tmp/danbo-com.danbo.dbxq*-{Debug,Profile,Release}-settings.json`。
- 默认入口最终设置：`/private/tmp/danbo-ios-identities-default-final.json`。
- Flutter 构建：`/private/tmp/danbo-multi-id-dbxq2-build.log`。
- 四套最终构建：`/private/tmp/danbo-multi-id-dbxq-xcode-retry.log`、`/private/tmp/danbo-multi-id-dbxq1-xcode.log`、`/private/tmp/danbo-multi-id-dbxq3-xcode.log`、`/private/tmp/danbo-multi-id-dbxq2-xcode-final.log`。
- Xcode 验证期间依次复用同一输出目录，未生成四份正式分发 IPA。

## 验证边界

本轮未将四个包名逐一安装到手机实测锁屏、海报及点击恢复；开发签名成功不等于四套已完成真机验收，也不等于现有正式分发/重签名描述文件已更新。未使用模拟器。Android、macOS、Windows、Linux 未改动，本轮不重复构建这些平台；没有 Dart 修改，不以此前 Flutter 测试结果作为本轮新证据。
