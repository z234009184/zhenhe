# iOS 四个包名的继续观看卡片配置

## 之后打包只切换一个入口

编辑 `ios/AppIdentity.xcconfig` 的 `#include` 行，选定要打包的包名，例如：

```xcconfig
#include "BundleIds/com.danbo.dbxq2.xcconfig"
```

可替换为 `com.danbo.dbxq.xcconfig`、`com.danbo.dbxq1.xcconfig`、`com.danbo.dbxq2.xcconfig`、`com.danbo.dbxq3.xcconfig`。上面以 `dbxq2` 为例，实际目标以该文件选中的配置为准。

随后照常用 Flutter 或 Xcode 打包。Debug、Profile、Release 都会同步选择主应用包名、实时活动扩展包名、两端 App Group 和点击 URL Scheme，普通影视与短剧共用该配置。

不要再只修改 Xcode 的 Runner → Bundle Identifier；该字段应保留 `$(DANBO_APP_BUNDLE_IDENTIFIER)`，扩展保留 `$(DANBO_RESUME_WIDGET_BUNDLE_IDENTIFIER)`。选择入口会同时设置两者，避免主应用换包后仍带入 `dbxq3` 的扩展。

无需修改 Swift/Dart 源码、两个 entitlements 或 Info.plist，也无需更换签名团队和证书。版本号仍按原有流程修改 `pubspec.yaml`。

## 四套对应关系

| 主应用 Bundle ID | 扩展 Bundle ID | App Group | 点击 Scheme |
| --- | --- | --- | --- |
| `com.danbo.dbxq` | `com.danbo.dbxq.ShortplayResumeWidget` | `group.com.danbo.dbxq.shortplay` | `com.danbo.dbxq.shortplay` |
| `com.danbo.dbxq1` | `com.danbo.dbxq1.ShortplayResumeWidget` | `group.com.danbo.dbxq1.shortplay` | `com.danbo.dbxq1.shortplay` |
| `com.danbo.dbxq2` | `com.danbo.dbxq2.ShortplayResumeWidget` | `group.com.danbo.dbxq2.shortplay` | `com.danbo.dbxq2.shortplay` |
| `com.danbo.dbxq3` | `com.danbo.dbxq3.ShortplayResumeWidget` | `group.com.danbo.dbxq3.shortplay` | `danbo-shortplay` |

`dbxq3` 保留原点击协议，兼容已有活动；其他三套使用独立协议。多个版本同时安装时，点击各自卡片会定位到对应 App，海报目录和原生点击收件箱也各自隔离。

## Apple 账号中的一次性授权

每套主应用和扩展的 App ID 都必须启用 App Groups，并同时关联表中属于该包名的同一个 App Group。主应用与扩展必须使用同一签名团队。Xcode 自动签名需使用有权限的已登录开发者账号；分发或重签名时，两者的描述文件也必须包含对应的 App Group 权限，不能只替换主应用的包名。

这些授权在 Apple 开发者账号中按 App ID 保存，完成后以后在这四套之间切换无需重复创建。打包成品可用下面命令检查，传入实际 `.app` 路径和本次目标包名：

```bash
python3 ios/ResumeCardTests/check_build.py \
  --bundle-id com.danbo.dbxq2 \
  --app build/ios/iphoneos/Runner.app --signed
```

该检查读取实际 Info.plist、扩展、签名 entitlement 和 embedded.mobileprovision，核对包名、App Group、点击 Scheme、主/扩展版本及实时活动开关。无签名产物去掉 `--signed` 只能核对打包内容，不能证明设备授权有效。

2026-10-16 已完成上述四套 App ID / App Group 的开发签名授权与 Profile 成品检查。正式分发或交给其他服务重签名时，仍须使用包含对应 App Group 的主应用、扩展描述文件；旧的分发描述文件若没有该权限，应重新生成后再签名。详细结果见 `docs/testing/ios_bundle_variants_20261016.md`。

Apple 参考：[构建配置文件](https://developer.apple.com/documentation/xcode/adding-a-build-configuration-file-to-your-project)、[配置 App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups)、[注册 App Group](https://developer.apple.com/help/account/identifiers/register-an-app-group)。
