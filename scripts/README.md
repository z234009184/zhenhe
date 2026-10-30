# 帧盒文音 一键多平台打包

在 Mac 上执行一个入口，生成本地安装包、提交发布快照、推送标签，并收集 GitHub Actions 的安装包：

```bash
./scripts/build-zhenhe.sh
```

可从任意目录使用脚本的绝对路径执行。入口调用同目录的 `build_zhenhe.py`，仅使用 Python 标准库。

## 使用前检查

- 安装 Python 3.9+、Git、GitHub CLI（`gh`）、Xcode、Android SDK 和项目 `.fvmrc` 固定的 Flutter；优先使用 FVM。
- 保留当前 Android 签名文件、本机配置和 Apple 依赖环境。脚本不安装工具、不修改工程签名和最低系统要求。
- GitHub CLI 已登录且有仓库写入及 Actions 读写权限；Git SSH 推送也须可用。首次需要时自行执行 `gh auth login`，不要把凭据写进脚本。
- 当前分支须配置真实上游。脚本使用当前分支的上游，例如 `master → origin/master`，不会猜测 GitHub 默认分支。
- 新增源码/脚本需先用 `git add <明确文件路径>` 纳入 Git，之后脚本会自动提交。未跟踪且未忽略的文件会阻止执行，以免本地包包含远程缺失的文件。首次采用本次改造时也需将新增的 Python 脚本、测试和 OpenSpec 文件纳入 Git。

先只读预演：

```bash
./scripts/build-zhenhe.sh --dry-run
```

预演展示日期、版本、上游、业务文件范围及步骤；不安装依赖、不修改版本、不构建、不提交/推送，不创建输出目录。有未跟踪文件或无上游等问题时返回非零。预演不代替正式运行的工具链、网络和构建检查。

## 一次执行会做什么

1. 检查环境、Git 状态、上游与 GitHub 访问；发现分叉时停止，不自动 pull、rebase 或强推。
2. 固定启动日期，更新 `pubspec.yaml`，执行 `pub get` 和 Android/Apple Release 配置准备；保留缓存，不执行 `flutter clean`。构建命令保留 Flutter 的插件注册生成流程，不使用会跳过该流程的 `--no-pub`。
3. 自动提交已跟踪业务代码、配置及版本。使用临时 Git 索引，不混入 `.gradle`、`.kotlin`、构建产物、本机配置、签名文件和日志；这些文件原有的暂存/工作区改动会保留。
4. 顺序构建通用 Android APK、Mac arm64 DMG、Mac Intel DMG、无签名 iOS IPA ZIP。独立平台失败仍尝试其他本地平台。
5. 本地必需包全部成功后，原子推送当前发布提交和唯一标签。不会推送其他标签，不创建 GitHub Release，也不上传官网。
6. 自动定位该标签和提交的 Windows Actions，等待成功并下载安装器；Linux 尽力收集。最后输出本批次清单并打开目录。

正式执行会自动提交并推送当前已跟踪业务改动，包括你尚未手动提交的修改。运行期间请勿编辑源码、切换分支或更改构建配置。若构建工具修改了业务工程文件，脚本会停止发布；检查差异后重新执行，会提交该变化并重建一致快照。

## 版本与标签

主版本沿用 `pubspec.yaml`。构建号默认 `YYMMDD01`，例如 `1.0.2+26092901`；当天已有 `26092908` 时继续用 `08`，不会降到 `01`。旧 `~/.zhenhe_build_count_*` 文件保留，但不再读取或递增。系统日期早于现有版本时停止，避免降级。

iOS 的 Debug/Profile/Release 均继承 Flutter 写入 `Generated.xcconfig` 的 `FLUTTER_BUILD_NAME` 和 `FLUTTER_BUILD_NUMBER`；Runner 工程不再单独写死版本，`Info.plist` 和 Xcode 的版本字段都使用这两个变量。产物校验失败时会显示期望版本和实际版本。

当天重试不加号。当天修复代码会产生新提交和新标签，例如 `v1.0.2-build26092901-abcdef123456`，安装包版本仍不变；已有标签不会被移动。相同提交重试复用标签。跨日执行创建新日期批次，一次运行跨过午夜仍使用启动时日期。

同版本重新分发时，客户端按版本号判断更新的机制可能不会提示更新；这是“一天一个版本”的选择，需用户自行下载安装替换后的包。

## 产物目录

所有包保存到 `~/Downloads/帧盒文音安装包/{MM-dd}/`。以 09-29 为例：

| 平台 | 文件 | 必需 |
| --- | --- | --- |
| Android 通用 APK | `zhenhe_android_09-29.apk` | 是 |
| Mac Apple Silicon | `zhenhe_mac_arm64_09-29.dmg` | 是 |
| Mac Intel | `zhenhe_mac_intel_x64_09-29.dmg` | 是 |
| iOS 自签名包 | `zhenhe_ios_09-29.ipa.zip` | 是 |
| Windows x64 安装器 | `zhenhe_windows_x64_09-29.exe` | 是 |
| Linux x64 bundle | `zhenhe_linux_x64_09-29.tar.gz` | 否 |

Android APK 包含 armeabi-v7a、arm64-v8a、x86_64，仍受项目最低 Android 版本等要求约束。Mac 保留现有临时签名机制，没有新增公证。iOS 下载 ZIP 后解压得到 IPA，需用户自行签名安装；脚本不提供可直接安装的开发者/企业签名。

`.build-state/` 保存完整日期、版本、提交、构建输入摘要、产物 SHA256、远程任务 ID/attempt 和链接。不会记录密钥内容。临时产物校验完成才替换同名正式文件；目录中旧包会明确标为“不属于本批次”，不要把它们当作此次发布结果。旧分架构 APK 不会自动删除，官网应改用新的通用 APK。

构建输入校验保留 SDK、自定义本机配置、签名文件和源码检查；Flutter 自动写入的构建模式、版本字段及 Apple `Generated.xcconfig` 属于生成输出，不会因它们的正常更新中断后续平台。

## 失败和重试

直接再次执行同一个入口即可：

- 本地部分失败：保留其他平台成功结果，不推送标签。相同代码和工具链只补建失败/损坏/缺失的平台。
- 代码或本机构建输入变化：建立新批次，不采信旧批次包。日期目录可以保留旧文件，但成功清单不会混入它们。
- 推送失败：保留提交、本地标签和产物；排除网络或上游问题后重新执行。不会回滚或强推。
- Windows 仍运行：最多等待两小时。超时保留任务记录，下次继续查询。
- 上次 Windows 失败或成功产物已过期：重跑原任务，每次执行最多请求一次；当前正在等待的任务失败时直接报告，避免无限重跑。
- Windows 下载中断：重新执行补下载，不重复创建标签或构建本地平台。
- Linux 失败、未启动、仍运行、产物过期或下载失败：仅警告，不影响整体成功，不额外等待或自动重跑 Linux。后来构建成功时再次执行可补收；可通过输出的任务链接自行处理 Linux。
- `Ctrl+C`/终止：停止当前子进程，清理临时目录并释放文件锁；已校验产物保留。下次执行恢复。

原 workflow artifact 默认保留 30 天。脚本按仓库、workflow、push 事件、tag 与提交精确关联，不下载“最近一次”其他版本的包。暂不提供选择部分平台发布的参数，以保持所有必需包同一快照。

## 验证与维护

```bash
bash -n scripts/build-zhenhe.sh
python3 -B -m unittest discover -s scripts/tests -v
openspec validate automate-multiplatform-packaging --strict
```

测试使用独立临时 Git 仓库、本地 bare remote、模拟构建/API 和临时压缩包；不会调用真实 Flutter 构建、GitHub 推送或用户签名配置。`detect-architecture.sh` 仍可用于查看系统能力。

隔离测试不证明 Release 构建或安装成功。首次正式使用还需验证两个 Mac 架构、Android、Windows，以及 iOS 用户自签名后的真机安装启动。Linux 不作为验收门槛，当前适配问题不在本脚本改造内。
