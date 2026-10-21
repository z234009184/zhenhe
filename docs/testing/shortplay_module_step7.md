# 第 7 步：单集离线缓存

本步实现一个活动下载任务，未开始第 8 步多集/整剧选择、队列和批量管理。首页原来的旧短剧不变。

## 使用入口

- 新短剧播放页右上角「播放设置」→「离线缓存」→「缓存本集」。等待首帧准备完成后可操作，使用当前真实清晰度。
- 短剧首页顶部下载图标→「短剧缓存」。按剧分组，显示真实字节进度、大小、清晰度，支持暂停、继续/重试、取消/删除和离线播放。
- 单任务缓存由模块服务持有，退出播放页不取消；进入后台或 inactive 暂停，前台继续。重启恢复为暂停，由用户点击继续。
- 缓存页进入的播放器完全离线：使用保存的真实完整剧集目录、应用私有 MP4 文件，不请求解析、签名、弹幕或网络海报。未缓存集不可选，滑动到未缓存集会回到当前集并提示。
- 第一版不导出文件、不写相册，不增加权限。

## 文件和资源约束

文件位于 Application Support 下 `shortplay_cache_v1`；清单版本为 1，含来源元数据、真实剧集 ID、清晰度、任务状态、真实字节数及校验信息，不包含 CDN 地址或解密密钥。

原生桥串行读取原始解密库的 64 KiB 数据块；`.part` 写入后保存分块 SHA256。继续时重新解析临时参数，检查大小、文件头和全部已有分块；异常退出后尚未记录的尾块必须与真实解密流逐字节核对。完整文件检查 MP4 盒边界、ftyp/moov/mdat、大小和 SHA256 后原子改为 `.mp4`；播放前再次检查完整性。文件丢失/损坏显示「需重新缓存」。这些检查不能替代真机声画验收。

下载使用独立的 URL fragment 所有权，fragment 不传到 HTTP 服务端、不改变请求查询参数。暂停/取消等待当前 C read 返回后才能关闭网络和 C 流；不会在读取中强行销毁二进制句柄。当前库没有安全 interrupt，弱网时「暂停中」可能需要等待底层读取结束，页面返回仍有效。

删除缓存文件前先停止使用它的本地播放会话。自动临时播放缓存和用户离线文件仍分别管理。播放器诊断中的资源统计只统计播放会话，下载任务由缓存服务单独管理。

## 自动验证

已通过：全仓库测试 **800 项、1 项原有跳过**；原生 Dart 通道 **11 项**；新增缓存服务 **9 项**；离线路由和图片门禁；真实 C 并行读取/定位/取消隔离；真实 AVPlayer 本地首帧/拖拽/倍速/暂停/释放。新增测试没有真实 HTTP/私有数据，临时文件按用例清理。

目标目录 analyze 无诊断；全仓库 analyze 0 ERROR，保留原有 350 项 info/warning。iOS Debug、iOS Profile、Android Debug 构建通过。`git diff --check` 与 OpenSpec 校验通过，保护的原有工作区文件校验无意外变化。没有修改签名、Bundle ID、权限、依赖或原始原生二进制。新原生文件需要执行 `pod install` 更新已有 Pods 源码清单，锁定版本保持不变。

```text
fvm dart analyze lib/app/modules/shortplay lib/app/services/shortplay lib/app/data/shortplay third_party/danbo_shortplay_native/lib test/app/services/shortplay/shortplay_cache_service_test.dart test/app/modules/shortplay/shortplay_cache_route_test.dart test/app/modules/shortplay/shortplay_offline_images_test.dart
fvm flutter test --no-pub test/app/services/shortplay/shortplay_cache_service_test.dart
fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
fvm flutter test --no-pub --reporter compact
fvm flutter test --no-pub third_party/danbo_shortplay_native/test/native_playback_channel_test.dart third_party/danbo_shortplay_native/test/method_channel_shortplay_native_test.dart
python3 third_party/danbo_shortplay_native/test/ios/run_download_stream_test.py
python3 third_party/danbo_shortplay_native/test/ios/run_local_session_test.py
fvm flutter build ios --debug --no-pub
fvm flutter build ios --profile --no-pub
fvm flutter build apk --debug --no-pub
```

真实 C 测试在本机范围服务中同时打开同地址播放和下载流，验证关闭下载后播放可继续读取、续传定位一致、隔离标识不出现在服务器路径。测试仅在临时目录修改原始模拟器对象的 Mach-O 平台字段以供本机链接，其他对象字节逐一校验，不修改仓库二进制，不宣称 macOS 产品支持。

AVPlayer 测试使用真实本地 H264 文件，验证首帧、暂停、倍速、拖拽定位和释放，断言不调用 C/HTTP 解密入口。测试视频无音频，声音仍需 iPhone 真机验收。

一次独立代码审查发现三项问题，均已补测试复现后修复：清理期间后台把完成文件退回暂停并重下；恢复只校验头部漏过部分文件损坏；离线面板/滑动页面仍请求网络海报。无遗留审查项。

另补原生沙盒路径别名测试：本地文件路径与应用根目录均规范化，避免 iOS `/var` 与 `/private/var` 别名不一致误拒绝文件。旧检查失败、修正版通过。

## 修改范围

- `lib/app/services/shortplay/shortplay_cache_service.dart`：私有文件、任务清单、分块校验、恢复、前后台协调和删除前停止。
- `lib/app/modules/shortplay/bindings/shortplay_cache_binding.dart`、`controllers/shortplay_cache_controller.dart`、`views/shortplay_cache_view.dart`：最小缓存页与操作状态。
- `shortplay_player_binding.dart`、`shortplay_player_route_controller.dart`、`shortplay_validation_controller.dart`、`shortplay_playback_controller.dart`：离线目录/来源、本地播放器、媒体所有权和退出生命周期。
- `shortplay_catalog_view.dart`、`shortplay_settings_panel.dart`、`shortplay_player_view.dart`、`shortplay_episode_panel.dart`、`shortplay_episode_pager.dart`：入口、当前集缓存、缓存标记和离线门禁。
- `shortplay_models.dart`、`shortplay_playback_record.dart`、路由和 `lib/app_session.dart`：本地播放参数、缓存请求及 UI 前服务初始化。
- `third_party/danbo_shortplay_native/lib/`：下载读取与本地播放协议；iOS `SPDownloadStream`/`SPNativeDownload`、Android `NativeDownload`、两端播放桥与插件注册：串行原生流和本地媒体播放。
- `test/app/services/shortplay/shortplay_cache_service_test.dart`、`test/app/modules/shortplay/shortplay_cache_route_test.dart`、`shortplay_offline_images_test.dart`、原生 `test/ios/`：文件/生命周期/离线/原始 C/AVPlayer 回归。

延续用户批准的当前工作区，保留前六步与其他未提交修改；未新建工作树、未提交、未推进第 8 步。

## iPhone 17 人工验收

1. 联网打开一部剧，播放页设置中缓存当前集。继续播放，确认声画正常；退出到首页后进入缓存页，任务继续，字节与进度变化真实。
2. 未完成时暂停，确认停止后已下载大小保留；点击继续，确认从已有进度接续。取消一条未完成任务，确认条目消失；重新缓存可正常开始。
3. 缓存中切后台，回到前台后继续。完成后再切后台/前台，状态保持「已完成」，不会重新下载。
4. 暂停一条未完成任务后退出应用并重新打开，进入缓存页，任务和进度仍在，点击继续可以完成。本次交付 Profile 包，可直接从手机图标重开。
5. 缓存至少两集。关闭 Wi-Fi/移动数据（飞行模式），退出应用重开，从缓存入口播放；确认有画面与声音，暂停、进度拖拽、上下滑切换到已缓存集、选集均正常。未缓存集提示准确，不卡在解析中。
6. 离线播放退出后重新进入，确认播放记录可续播；联网后的普通短剧解析、弹幕、倍速和选集不受影响。
7. 删除已完成缓存，确认该集不能再离线播放；正在使用文件的会话会先停止后删除，这条时序及停止失败保留文件由自动回归验证。
8. 返回短剧首页与主 Tab，确认没有残留声音；首页原来的旧短剧仍可独立使用。

Android 本步构建与共用逻辑自动回归，不替代 Android 真机验收。iPhone 11 Pro 留待原计划整体验收；macOS/Windows/Linux 不显示新短剧入口。

## 交付状态

代码和自动验证已完成。Profile 测试版已覆盖安装并在 iPhone 17 启动，确认当前进程属于本次安装包；可直接从手机图标退出重开。第 7.1 项完成，第 7.2 项等待 iPhone 17 人工验收，未进入第 8 步。重启后的任务保留为暂停，用户点击继续；此策略避免启动即消耗网络。

## 播放设置 UI 修正（2026-10-14）

修改 `shortplay_settings_panel.dart` 与 `shortplay_player_view.dart`，调整面板外层 SafeArea，使背景覆盖底部 Home 指示区域，内容保留安全间距。选项行压低，缓存副标题移除，倍速/清晰度选择条缩为约40像素；定时仅保留不开启、15/30/60/90分钟的一行选择条，窄屏大字体可横向滚动。删除本集结束、自定义、重播本集、返回目录的面板按钮。

测试先复现竖屏面板底部未到屏幕底边，以及90分钟缺失，再修改实现。更新 `shortplay_settings_panel_test.dart`、`shortplay_settings_inline_view_test.dart`，覆盖深浅色、竖横屏、1.4倍字体、删除项、90分钟生效和缩放时同一播放器表面。`fvm flutter test --no-pub test/app/modules/shortplay test/app/services/shortplay` 174项通过；指定四个文件 format 和 analyze 无诊断，`git diff --check` 与 OpenSpec 校验通过，iOS Profile 构建57.7秒通过。本轮界面仍需用户真机复测；Android本次未做额外构建或真机验收，桌面入口保持关闭。
