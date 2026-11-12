# 红果短剧播放恢复验证（2026-11-12）

## 根因与上游变更

本次读取的参考项目 HEAD 为 `250be1369d6446701698d0ba7e0fe35d7b971413`。

- [6.9 签名修复 b364419c](https://github.com/jackotom/hongguo-drama/commit/b364419c2b81da3a7e28fd637011aaff9b8acf2c)：播放请求使用真实 ArgusBean551 / Ladon，移除旧 Gorgon / Medusa / Helios 和四字节时间戳占位签名。签名绑定最终查询串、实际发送的 gzip 字节及同一时间戳。
- [7.0 恢复边界修复 3f5927d0](https://github.com/jackotom/hongguo-drama/commit/3f5927d0d605ff7742fde8cbd1bb92ffe951b080)：空响应恢复时，如重新注册被 HTTP 403 / 429 或业务码明确拒绝，立即停止，不再使用旧身份继续请求。

同一机器、同一公开分集 `7700946421087751193` 的前后对照：

| 阶段 | 观察结果 |
| --- | --- |
| 修复前 Dart 实现 | 注册成功；旧 POST 和 video_tab GET 均 HTTP 200，正文长度 0，播放解析失败 |
| 上游最新版 Node 对照 | 注册成功；video_tab GET HTTP 200，返回约 22 KB 模型；HEVC / 1080p |
| 只替换 Dart 签名后 | 旧 POST 即返回约 24 KB 模型；HEVC / 1080p，证明签名是本次故障关键 |
| 完整修复后 macOS 实播 | video_tab GET 返回模型；1080×1920 首帧、音轨、进度、拖动和倍速均通过 |

## 本次修改

- `lib/app/services/shortplay/hongguo/hongguo_playback_signature.dart`：新增独立播放签名模块，复用现有 SM3 和 AES 依赖，保留 GPL 来源说明。
- `lib/app/services/shortplay/hongguo/hongguo_signed_media.dart`：接入 551 签名；优先 GET video_tab；仅空包允许一次旧 POST；恢复间隔一秒且可取消；带签名的请求不跟随重定向。
- `lib/app/services/shortplay/hongguo/hongguo_playback_device.dart`：保留注册拒绝的错误类型，冷却期内也保留其终止语义。
- `test/app/services/shortplay/hongguo_playback_signature_test.dart`、`hongguo_playback_signature_golden.dart`：独立密文向量、uint32 截断、正文/查询/时间绑定测试。
- 同目录 `hongguo_api_test.dart`、`hongguo_recovery_test.dart`、`hongguo_signed_media_test.dart`、`hongguo_video_tab_golden.dart`：同步传输夹具，覆盖拒绝、冷却、重定向、恢复次数、节流和取消。

调用链核对：`ShortplayPlayerBinding` → `ShortplayPlayerRouteController` / `ShortplayPlaybackController` → `HongguoShortplayApi` → `HongguoSignedMedia` → 匿名设备注册 / 签名请求 → 现有播放后端。未修改播放器生命周期、全局后端偏好、数据格式、账号或数据库。

## 验证

- 先运行新签名固定向量，旧实现失败（多出旧签名族且签名值不符）；同步后通过。
- 先运行 GET 优先和注册拒绝测试，旧恢复流程失败；同步后通过。
- `fvm dart format --output=none --set-exit-if-changed <本次 9 个 Dart 文件>`：通过，0 文件需要格式化。
- `fvm dart analyze lib/app/services/shortplay/hongguo test/app/services/shortplay`：`No issues found!`。
- `fvm flutter test --no-pub test/app/services/shortplay test/app/modules/local_player/local_player_home_view_test.dart`：170 项通过。
- `fvm flutter test --no-pub --reporter compact`：最终 1356 项通过，1 项跳过，无失败。
- `fvm flutter test --no-pub -d macos --dart-define=HONGGUO_PROBE_VIDEO_ID=7700946421087751193 integration_test/shortplay_desktop_probe_test.dart`：macOS Debug 构建及真实加密视频播放测试通过；进度前进、音轨存在、拖动至 10 秒和 1.5 倍速继续播放均通过。探针静音，因此不等同于人工试听。
- `fvm flutter build macos --debug --no-pub`：正常 `lib/main.dart` 入口构建通过，产物为 `build/macos/Build/Products/Debug/zhenhe.app`。现有未支持 SPM 的插件仍使用 CocoaPods 回退，本轮未更改依赖或平台工程。
- 独立只读审查：未发现阻塞问题；建议补充的恢复等待取消测试已加入并通过。
- `git diff --check`：通过。

首轮全量测试有两个失败：`hongguo_api_test.dart` 仍假定旧 POST 优先，已更新；用户原有 `local_player_home_view_test.dart` 出现 GetStorage 后台写入触发 `path_provider` MissingPluginException，未修改该文件，随后相关复跑通过。最终全量结果单独列明，不能用目标测试代替。

## 验证边界

- 本轮实播覆盖 macOS。Android / iOS / Windows / Linux 未构建或实机运行，不据 Dart 测试推断设备验收通过。
- 未将固定分集探针等同于正式页面切集、历史续播、后台或投屏验收；这些链路本次未改动。
- ByteVC2 和全局请求排队不在本次修复范围；仍只返回现有支持的 H.264 / HEVC。
- 第三方源站可随时调整协议；本次结果只证明上述样本与当时环境恢复可用，不保证所有剧集持续可用。
- 临时网络探针已删除；未将响应正文、匿名身份、私有媒体地址或内容密钥写入本记录。本次未提交代码，保留工作区原有 UI、网站等改动。
