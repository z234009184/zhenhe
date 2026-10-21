# 验证记录（2026-09-29）

## 已验证

- `python3 -B -m unittest discover -s scripts/tests -v`：32 项通过。使用临时 Git 仓库、本地 bare remote 和构建/API 替身，覆盖日期稳定、原暂存区缓存保留、未跟踪文件拦截、通用 APK 参数、双 Mac 架构与签名/DMG 校验命令、IPA ZIP 结构、失败恢复、产物损坏、代码/工具链变化、原子推送与标签冲突、Windows 精确匹配/重跑/下载恢复、Linux 非阻断、锁和只读预演。
- `bash -n scripts/build-danbo.sh`：通过。
- Python `ast.parse`：编排模块和测试模块语法通过，无字节码文件落入仓库。
- Ruby `YAML.load_file`：Windows/Linux workflow YAML 解析通过；这是语法检查，不代表 GitHub 实际执行验证。
- `openspec validate automate-multiplatform-packaging --strict`：通过。
- `git diff --check`：通过。
- 实际 `./scripts/build-danbo.sh --dry-run`：识别日期版本、origin/master 和业务文件；因本次新增文件尚未纳入 Git，按预期返回 1 并列出阻塞路径。未更新版本、安装依赖、构建或提交推送。

## 尚未验证

本轮按批准方案未执行正式脚本：没有构建真实 APK/DMG/IPA，没有推送正式分支/标签或触发 Actions。模拟产物仅存在于测试临时目录，不作为发布产物。

首次正式验收仍需 Android 安装、两个 Mac 架构运行、Windows 远程构建与安装、iOS 用户自签名后真机安装启动。Linux 适配不是验收门槛。本机没有执行 Windows/Linux 原生构建。

原有 iOS Runner.xcscheme、Gradle/Kotlin 缓存修改未改动。正式运行会按用户已确认规则把已跟踪业务修改（包括当时仍存在的 iOS scheme 修改）纳入发布快照；缓存继续排除。

## 同日后续修复：Release 插件注册与配置误报

用户正式运行后报告 Android 注册文件引用 integration_test，以及正常生成配置变化导致后续平台中止。核对项目 Flutter 3.44.9 源码确认：`--no-pub` 会跳过按 Release 模式重新生成插件注册；Gradle Release 则会排除 dev_dependency。Flutter 同时会自动改写 local.properties 的模式/版本字段，旧的整文件摘要因此误报。

- 构建命令恢复默认插件准备流程；提交快照前增加 Android Release config-only，并保留 Apple Release 配置准备。
- 输入摘要排除 Flutter 生成的模式/版本字段和 Apple Generated.xcconfig；SDK、自定义本机属性、签名文件与源码校验保留。
- `python3 -B -m unittest discover -s scripts/tests -v`：36 项通过，包括 Android 失败后写入生成字段仍继续尝试其余本地平台。
- `fvm flutter build apk --release`：真实 Release 构建通过，约 61.7 秒，184.7 MB。APK 的 armeabi-v7a、arm64-v8a、x86_64 架构与压缩结构校验通过；aapt 确认 versionName=1.0.2、versionCode=26092901。
- 调用修复后的 `prepare_platform_configs()`：真实 Android/macOS/iOS Release config-only 全部通过，执行前后受保护输入摘要相同。自动生成的 Android 注册文件不再引用 integration_test；没有手改注册文件。
- Python AST、Shell 语法、OpenSpec 严格校验和差异检查通过。

本次只运行独立 Android 构建和配置准备，没有运行正式发布入口，没有提交、标签或推送。没有执行 Mac/iOS 完整构建、Windows/Linux Actions 或真机安装；首次全流程验收仍待完成。既有 AGP 升级预警和 Apple 插件 SPM 回退提示保留，不在此次修复中升级依赖。

## 同日后续修复：iOS 工程覆盖 Flutter 构建号

用户后续正式运行的 Android 和两个 Mac 产物成功，iOS 校验失败。核对发现 Generated.xcconfig 已为 1.0.2+26092901，但 Runner 的 Debug/Profile/Release 都写死 FLUTTER_BUILD_NUMBER=26082001，实际构建 .app 仍是旧构建号。

- 移除 Runner 三种配置的 FLUTTER_BUILD_NAME/NUMBER 覆盖，将 CURRENT_PROJECT_VERSION 和 MARKETING_VERSION 改为引用 Flutter 变量；保留 Info.plist 的既有 Flutter 变量引用。不改签名、Bundle ID、最低系统要求或测试 target 的独立版本。
- 版本不一致错误补充期望值和实际值，继续严格校验，不通过改写产物或放宽校验掩盖错误。
- `python3 -B -m unittest discover -s scripts/tests -v`：38 项通过，覆盖三种 Runner 配置继承 Flutter 版本及实际/期望版本诊断。
- `fvm flutter build ios --release --no-codesign`：真实构建成功，Xcode 构建阶段 37.9 秒，Runner.app 为 88.2 MB。读取实际 Info.plist，CFBundleShortVersionString=1.0.2、CFBundleVersion=26092901，发布脚本版本检查通过。
- 用本次真实 .app 在临时目录组装 IPA 和外层 ZIP，验证压缩结构、CRC 与 IPA 内部版本通过，验证后临时包自动清理。
- `plutil -lint ios/Runner.xcodeproj/project.pbxproj`、Python AST、Shell 语法与 `git diff --check` 通过。

未执行正式发布入口、提交或推送，未改动 pubspec 版本；其他平台本轮未重建。iOS 用户自签名后的真机安装启动仍需用户验证。原有 Gradle 缓存修改保留。
