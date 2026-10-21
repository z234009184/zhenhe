# 实施与验证记录

日期：2026-10-09。用户已批准按提案实施；本次没有提交、发布或归档变更。

## 已实现

- `lib/app/services/hls_ad_filter/`：完整注入规则、微秒时间映射、有界请求、单变体 master 解析与回环列表资源使用权。
- `PlayerController`：在线普通影视默认接入；同媒体复用、取消过期准备、过滤加载/定位失败回退原地址一次、重试保持原进度、PiP 共用列表与请求头、DLNA 原地址、AirPlay 重建、弹幕原时间轴。
- `VideoDetailController` 周期/退出和播放器睡眠历史统一读取原片源位置，现有历史 schema 和用户分区不变。
- PiP 日志不再打印地址/完整数据；准备错误只保留错误分类。
- 两个额外竞态已通过先失败后通过的测试修复：重建途中历史重复加广告时长；PiP 启动中连续切集重复清理。
- 不接入下载、离线、短剧、直播或导出；无依赖、权限、TLS 配置或平台工程变更。

## 样本证据

脱敏 fixture 为单变体 master 与 353 个 TS 切片的媒体列表。规则只删除 7 个广告切片，共 25.760000 秒（原片源 301.342703–327.102703 秒），346 个正片切片 URI 顺序不变，保留关闭断点。完整域名使用测试域名，不保存用户私有地址或鉴权信息。

## 自动验证

- `fvm dart format --output=none --set-exit-if-changed`：本次 11 个 Dart 文件，无格式差异。
- `fvm dart analyze` 本次文件：没有新增诊断；`VideoDetailController` 原有 6 条 deprecated API info。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR，350 条既有 warning/info。
- 新增服务/播放器测试：52 项通过。相关恢复、历史、弹幕请求和投屏回归合计 86 项通过。
- 全量 `fvm flutter test --no-pub --reporter compact`：759 项通过，1 项既有跳过，0 失败。
- 最初包含失效 shell 代理的全量运行有 4 项未修改的 `cast_media_relay_test.dart` 连接拒绝；单独复跑同样失败。仅对验证命令移除 `HTTP_PROXY`/`HTTPS_PROXY`/`ALL_PROXY` 及小写变量后全部通过，没有修改用户代理配置或测试预期。
- `git diff --check` 与 OpenSpec strict validate 通过；原有无关脏文件 SHA256 与实施前一致（本变更 OpenSpec 文件更新除外）。

相关测试命令：

```sh
fvm flutter test --no-pub test/app/services/hls_ad_filter \
  test/app/common/video_player/player_controller_ad_filter_test.dart \
  test/app/common/video_player/playback_recovery_test.dart \
  test/app/common/video_player/player_controller_recovery_test.dart \
  test/app/services/history_service_test.dart \
  test/app/common/video_player/danmaku_request_url_test.dart \
  test/app/services/casting/cast_models_test.dart \
  test/app/services/casting/cast_service_test.dart \
  test/app/services/casting/airplay_switch_coordinator_test.dart
```

## 构建与真实播放

- Android Debug APK 构建通过。此证据不代表真机播放已验收。
- macOS Debug 构建通过。插件原有 SPM 回退提示保留，没有改依赖管理。
- macOS 在真实系统 AVPlayer、FVP、MediaKit 后端各运行一次在线样本：过滤时长匹配，从广告前 1.5 秒播放到衔接点后 2 秒，native position 推进且无播放器 error，3 项通过。测试静音，不证明音画同步、结束/PiP/后台行为。
- iOS `--debug --no-codesign`：初次及复跑 SPM 远端 fetch 失败；随后去除失效代理的尝试遇到 Flutter ephemeral 包目录并发删除错误，改为串行复跑后仍为 SPM 远端 fetch 失败。没有通过关闭 SPM、清理 Pods 或改变权限绕过。
- Windows/Linux 当前 Mac 没有真实构建和播放证据。

按需原生测试为 `integration_test/hls_ad_filter_playback_test.dart`。用 `HLS_AD_FILTER_SAMPLE_URL` 显式提供经授权公网样本；未提供时跳过。不初始化账号、数据库或用户存储。运行前核对设备上的应用签名，使用独立测试设备或签名一致的构建；不能让 Flutter 自动卸载用户应用。

## Android 真机测试意外与恢复

Android 12 / PELM00 上的测试安装遭遇 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`。Flutter 自动卸载原有 `com.danbo.danbo` 后尝试重装 Debug 包；发现后立即中断 Flutter/ADB 安装，`pm path` 确认当前应用未安装。旧本地数据可能已被卸载移除，不能宣称已恢复。

已找到本机正式包 `Downloads/danbo安装包/09-29/danbo_android_09-29.apk`，版本 1.0.2、versionCode 26092901。已向用户说明失误，用户明确选择“暂不安装，我自行恢复”；不再对设备安装、卸载或清除数据。Android 真机播放未取得证据。

## 独立审查边界

按 requesting-code-review 技能进行了有限只读审查：未确认 Critical/Important 问题；检查了播放器准备复用、回退、PiP 停止屏障、引用计数及历史/PiP 服务 diff。审查者未完整覆盖过滤器分支及全部新增测试，也没有独立复跑；此记录不能称为完整审查通过。iOS `didStop` 延迟回调与新 PiP 会话交错仍需设备验证。

## 待设备确认

`tasks.md` 第 6 节保持未完成：iOS 真机广告边界、音画同步、拖动/结束、旧历史、重试、切集切源、前后台/PiP；Android 签名一致设备的真实边界播放；Windows/Linux workflow 与运行设备。取得证据后才能归档 OpenSpec。
