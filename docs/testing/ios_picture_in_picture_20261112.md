# iOS 画中画启动修复验证

日期：2026-11-12。用户反馈：iPhone / iPad 点击画中画后提示“画中画已关闭，播放器已恢复”，未正常进入画中画。

## 当前真机结论

用户确认普通播放的画面、声音、进度均正常。Dart VM 进一步确认当前 `app.playerType` 和 `_preferredPlayerType` 均为 `1`，`video_player` 的 `_lastVideoPlayerPlatform` 实际类型是 **`MdkVideoPlayerPlatform`（FVP/MDK）**。普通播放器已经成功初始化且没有错误；画中画则在独立 AVPlayer 加载同一地址时失败。标准 AVPlayer 主播放初始化也出现过相同的 `CoreMediaErrorDomain/-1002`。

完整链路为：

1. `VIDEO_DETAIL` 路由及 Binding 创建 `VideoDetailController`，由其注册 `PlayerController`、传入剧集与历史回调。
2. `playWithIndex -> playChange` 使旧初始化失效，先停止 PiP、释放旧主播放器，再选择本地下载或解析网络地址。
3. 网络地址经 `jsonParseWithUrl -> HlsPlaybackPreparer` 得到 `PreparedHlsPlayback`；主播放器使用其 `playbackUri` 和 `headers`。
4. `VideoPlayerController` 的实际实现由 `AppSession.switchPlayer` 注册。初始化失败会按用户偏好和候选顺序切换后端，并用同一 prepared/URL 重试。当前正常播放的是 FVP/MDK。
5. PiP 入口从 prepared 取相同 URL，暂停主播放器，经 `zhenhe/pip` 发送 URL、headers、进度、播放态和倍速。消息不包含当前后端、playerId 或视频帧。
6. `PictureInPictureManager` 无条件创建另一套 `AVURLAsset -> AVPlayerItem -> AVPlayer`，没有接管已成功播放的 MDK 实例，也没有继承主播放器的后端回退能力。当前在该 AVPlayer 加载阶段失败，尚未请求系统 PiP。

因此，本次确认的功能缺口是 **FVP 主播放与独立 AVPlayer PiP 之间的后端衔接**。之前的启动时序、取消和失败状态修复未覆盖这一点；相同 URL 不能保证两个后端有相同的加载能力。独立 HTTP 探针得到 HTML 的结果保留为辅助证据，不能据此认定正常播放只是缓存，更不能替代 FVP 当次请求或直接断言具体编码不兼容。

本机 `fvp 0.39.0` 的公开 Dart API 和原生插件中没有找到现成 PiP 接口。其原生路径是 MDK -> Metal -> FlutterTexture，内部虽有 `CVPixelBuffer`，目前没有连接系统 PiP。若要覆盖当前 FVP 可播、AVPlayer 不能加载的片源，应评估复用 MDK 视频帧并接入 `AVSampleBufferDisplayLayer` 的系统 PiP，同时统一音频、进度、播放控制、后台、取消和销毁生命周期。Apple 提供了 [sample buffer PiP 内容源](https://developer.apple.com/documentation/avkit/avpictureinpicturecontroller/contentsource-swift.class/init%28samplebufferdisplaylayer%3Aplaybackdelegate%3A%29)；本项目尚未实现该桥接。此方向涉及核心渲染和资源生命周期，不能作为 URL 或延时小修直接混入。

本轮按用户要求完成全流程分析，未新增产品代码；真机功能仍未修复完成。

## 已完成的启动时序与恢复修复

- 原生准备失败发送 `none`，被 Flutter 当作正常退出，进入 `_restoreFlutterPlayer()` 并弹出恢复提示。现在失败只发送 `failed`；真正启动后退出才同步进度、发送 `none`。
- Dart 的 5 秒超时短于原生的 12 秒准备与 3 秒启动等待，超时后原生任务也未取消。现在原生从加载开始统一设置 15 秒期限，Dart 20 秒仅作通道兜底，返回失败前等待原生清理。
- 原生先等待媒体就绪再 seek、准备首帧，通过 KVO 观察首帧和 `isPictureInPicturePossible`。每个回调均校验当前控制器；清理取消观察者、超时和 seek，并且只完成一次启动请求。启动依据参照 [Apple 自定义播放器画中画文档](https://developer.apple.com/documentation/avkit/adopting-picture-in-picture-in-a-custom-player)。
- Flutter 在原生准备前暂停主播放器；普通失败恢复原状态，主动取消、销毁或切集后的旧结果不会恢复播放。原生准备时静音，进入 PiP 后保留原播放/暂停状态和倍速。
- 进入 PiP 时等待全屏退出和方向恢复完成，该退出流程不再停止新画中画请求。准备与停止期间阻止主播放器重新播放；取消后清空状态并允许重试，地址解析的迟到结果也须通过请求校验。
- 移除原生进度固定裁剪到 3600 秒的逻辑；仅按有效媒体时长裁剪，保留直播的不确定时长语义。

## 验证命令与结果

```sh
fvm dart format --output=none --set-exit-if-changed \
  lib/app/common/video_player/player_controller.dart \
  lib/app/services/picture_in_picture_service.dart \
  test/app/services/picture_in_picture_service_test.dart \
  test/app/common/video_player/player_controller_ad_filter_test.dart

fvm dart analyze \
  lib/app/common/video_player/player_controller.dart \
  lib/app/services/picture_in_picture_service.dart \
  test/app/services/picture_in_picture_service_test.dart \
  test/app/common/video_player/player_controller_ad_filter_test.dart

fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
fvm flutter test --no-pub --reporter compact
fvm flutter build ios --debug --no-codesign --no-pub

python3 ios/PictureInPictureTests/run.py \
  --device 459DFDEF-60B3-4DFD-8C75-58CE0C13D9C8
```

- 目标格式检查通过，目标分析无诊断。全仓库分析 0 ERROR，252 条非目标文件的现有 info/warning。
- 画中画相关定向回归 23 项通过。新增用例覆盖超过 5 秒后真实成功、超时等待清理、准备阶段主播放器暂停、失败恢复、暂停保留与重试、全屏退出等待、准备期间再次播放、主动取消后的迟到失败和迟到地址解析。
- 最终代码全量 Flutter 测试：1364 项通过、1 项跳过。其中一轮在未修改的 `test/app/modules/local_player/local_player_controller_test.dart` 出现 `GetStorage` 备份回调与 `path_provider` mock 清理之间的时序异常（`MissingPluginException`），最终完整复跑通过；未将该测试改动混入本修复。
- iOS 无签名 Debug 构建通过，未改变签名、Bundle ID、权限、依赖或发布版本。
- iOS 27.0 iPad Pro 11-inch (M5) 原生检查 12 项通过。使用真实 AVPlayer / AVPictureInPictureController 和本地合成 MP4，仅替代 Flutter 消息传输；验证实际进入/退出系统 PiP、取消、迟到回调、无效媒体失败事件、90 分钟进度、1.5 倍速、暂停进入与退出。
- 旧原生实现运行同一回归时，取消请求完成、旧回调隔离、失败事件、长片进度和倍速共 5 项失败；旧 Dart 超时及主播放器交接测试也先失败，再验证修复通过。

原生脚本需要本机 `ffmpeg`、Xcode 和项目 Flutter SDK 的 iOS simulator framework。只接受已安装的 iOS 27.0 模拟器，不下载运行时；生成临时测试应用和视频，结束后卸载测试应用，不读写正式应用数据。若模拟器不支持创建 PiP 控制器，测试会明确失败，不能算功能验收。

## 修改文件

- `ios/Runner/PictureInPictureManager.swift`：原生准备、错误状态、取消和资源释放。
- `lib/app/services/picture_in_picture_service.dart`：通道超时与原生清理。
- `lib/app/common/video_player/player_controller.dart`：播放权交接、全屏等待、取消重试和播放门禁。
- `test/app/services/picture_in_picture_service_test.dart`、`test/app/common/video_player/player_controller_ad_filter_test.dart`：Dart 回归。
- `ios/PictureInPictureTests/main.swift`、`ios/PictureInPictureTests/run.py`：隔离原生测试应用和运行脚本。
- 本文：验证结果与边界。最终 `git diff --check` 通过。

## 验证边界

本次 iPhone 模拟器不能创建 `AVPictureInPictureController`，原生成功证据来自 iPad 模拟器。随后已使用现有签名向连接的 iPhone 17（iOS 27.0）安装 Debug 构建，保留应用数据；实际片源仍然失败，不能将上述测试当作真机修复验收。

真机通过自动继续的 LLDB 记录点确认：`failStart` 的阶段为“加载媒体”，`seekStarted`、`seekCompleted`、`startRequested`、`didStartPiP` 均为 `false`。对应 `preparePlayer` 中 `AVPlayerItem.status == .failed` 分支，失败发生在 seek、首帧和系统 PiP 启动之前。底层错误为 `NSURLErrorDomain/-1002`，其 underlying error 为 `CoreMediaErrorDomain/-1002`；错误日志没有条目。Apple 将该错误定义为 [NSURLErrorUnsupportedURL](https://developer.apple.com/documentation/foundation/nsurlerrorunsupportedurl-c.enum.case)：框架无法处理该 URL，不能仅据此断定视频编码不支持。

后续通过 Dart VM 读取当前对象，确认 `vodController.dataSource` 与 `_preparedPlayback.playbackUri.toString()` 完全一致；原生 PiP 入口使用后者。地址为 HTTPS，路径以 `.m3u8` 结尾，`removedSegmentCount == 0`，没有走本地广告过滤代理。独立的真机 AVPlayerItem 使用默认请求头加载同一地址，仍返回 `status == .failed` 和 `-1002`，未证明额外 Safari User-Agent 是原因。

在真机应用进程中使用 `package:http` 对相同 Uri 发起 GET，得到 HTTP 200、`Content-Type: text/html; charset=UTF-8`、486 字节正文，包含 HTML/title/404 标记，不以 `#EXTM3U` 开头。Mac 上 Safari、Lavf、带/不带 Range 的四组请求也均得到 HTTP 200 的 HTML 页面。该证据证明重新请求时未取得 HLS 播放列表，但这些探针不能直接代替 FVP 或 AVPlayer 的实际线上请求；主播放器缓存、真实请求差异和片源有效性仍待核对，尚未完成真机修复验收。全过程未保存媒体地址、请求头、调试鉴权地址或原始响应正文。

诊断中曾因调试器暂停进程造成黑色准备窗口无法关闭；已恢复进程，并改为自动继续的记录点，用户确认黑屏已退出。该次卡住与正常运行时的媒体加载失败需要区分。后台/锁屏、不同片源和播放器后端仍待真机验收。

随后 LLDB 客户端崩溃，已改用 Flutter 标准调试流程重新构建、安装并运行（Xcode 构建 32.9 秒，安装/启动 22.6 秒），保留官方 Flutter LLDB helper。Flutter 自带 `iproxy` 需要将 `libusbmuxd`、`libplist`、`libimobiledeviceglue` 等自带动态库目录加入本次命令的 `DYLD_LIBRARY_PATH`，补齐后 VM Service 连接成功；未改项目配置。标准流程下仍观察到真实 `starting -> failed`，原问题没有被判为已解决。

Android、macOS、Windows、Linux 未进行构建或设备验收；原生修改仅位于 iOS。共享 Dart 路径已通过全量回归，不能据此宣称其他平台的原生画中画通过。
