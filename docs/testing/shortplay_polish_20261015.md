# 短剧切集画面与图片弹幕优化（2026-10-15）

## 本轮范围

参考用户提供的 `shortplay-release.zip`，归档版本为 `6417315df9b224138c61cffeeffc1cd0caa6f4e5`。只读取源码与资源，没有运行参考项目脚本，也没有升级本项目原生二进制库。

- 暂停按钮使用已有 `assets/images/play_icon.png`，布局尺寸 72 × 72 dp，保留现有播放操作及语义。
- 切集期间保留目标集已预备好的视频纹理，覆盖旧播放器完成清理、所有者暂时为空、音频激活尚未完成等交接阶段，避免回闪整剧封面。
- 未预备好时使用干净的黑色底面；首次打开仍可显示封面。持续加载超过 200 ms 才显示加载指示，播放请求本身不增加延迟。实际缓冲与错误仍有提示。
- 加入参考项目的 53 张 WebP 表情（逐字节核对一致）。识别真实弹幕中的 `[笑哭]`、`[赞]` 等代码，文字、连续表情和原生 Unicode 可混排；未知代码原样保留，图片异常时显示备用 Unicode 表情。
- 图片只按评论实际出现的表情加载，复用 Flutter 图片缓存，退出移除监听并释放页面持有的图片和文字资源。仍保持三条弹幕轨道；暂停、倍速、拖拽继续使用既有时间轴。

没有修改旧首页短剧、原生播放状态机、播放器数量限制、用户签名配置或离线文件格式。此次不能据此宣称此前未复现的偶发暂停或 `-11800` 错误已修复。

## 变更文件

- `lib/app/modules/shortplay/views/shortplay_player_view.dart`
- `lib/app/modules/shortplay/views/shortplay_episode_pager.dart`
- `lib/app/modules/shortplay/views/shortplay_loading_indicator.dart`
- `lib/app/modules/shortplay/views/shortplay_danmaku_layer.dart`
- `lib/app/data/shortplay/shortplay_danmaku_emoji.dart`（新增）
- `assets/shortplay_danmaku_emoji/`（新增 53 张图片）及 `pubspec.yaml` 的资源目录声明
- `test/app/modules/shortplay/shortplay_prepared_preview_test.dart`
- `test/app/modules/shortplay/shortplay_danmaku_view_test.dart`
- `test/app/modules/shortplay/controllers/shortplay_dual_player_route_test.dart`（仅测试替身加入可控释放等待）
- `test/app/data/shortplay/shortplay_danmaku_emoji_test.dart`（新增）

## 验证记录

先复现预备帧交接期间出现加载指示、表情没有彩色图片，以及增大行高导致第三轨丢失的问题，再实施修复；对应回归测试已通过。

| 检查 | 结果 |
| --- | --- |
| `fvm dart format --output=none --set-exit-if-changed`，仅本轮 9 个 Dart 文件 | 通过，0 个格式变更 |
| `fvm dart analyze lib/app/data/shortplay lib/app/modules/shortplay test/app/data/shortplay test/app/modules/shortplay` | 通过，无诊断 |
| `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | 0 error，352 项非错误诊断均位于本轮短剧改动范围之外 |
| `fvm flutter test --no-pub --concurrency=2 --reporter compact` | 最终版本 879 项通过、1 项跳过 |
| `fvm flutter build ios --profile --no-pub` | 通过，`build/ios/iphoneos/Runner.app` |
| `codesign --verify --deep --strict build/ios/iphoneos/Runner.app` | 通过 |
| `fvm flutter build apk --debug --no-pub` | 通过，`build/app/outputs/flutter-apk/app-debug.apk` |
| `git diff --check` | 通过 |

Widget 回归覆盖旧播放器清理等待、媒体所有权释放等待、预备播放器激活等待、持续与短暂缓冲，以及图片实际绘制、三轨同时显示、暂停不移动、面板隐藏恢复和缺图回退。53 张表情均由测试实际解码，非仅检查文件名。

iPhone 17 重新连接后，已通过 `xcrun devicectl device install app` 覆盖安装本轮最终 Profile 包，并通过 `device process launch --terminate-existing` 确认启动 `com.danbo.dbxq3`；交互和播放体验待用户验收。Android 本轮仅构建，未进行真机验收；iPhone 11 Pro 和桌面平台本轮未测试。新短剧桌面入口仍未开放。

## iPhone 17 待人工验收

1. 暂停后检查中央图标大小，点击继续播放；横竖屏各检查一次。
2. 当前集稳定播放后上滑下一集，观察已预备的画面能否连续交接，不闪整剧封面或短促菊花；再快速连续切集，确认未预备时有正常加载、退出仍有效。
3. 找到含表情的真实弹幕，确认图片与文字混排、连续表情显示、三轨不重叠；暂停、拖拽、倍速、选集和设置面板后时间轴正常。
4. 弱网持续缓冲仍应显示加载提示；未预热完成的集数不承诺零等待。声画同步和切集首帧耗时需要真机确认，自动测试不等同于流畅度验收。

## 参考项目中值得继续评估的优化

1. **原生预读停放与中止读取。** 参考包的新 `crypto_stream.h` 提供 `sp_stream_set_active` 和 `sp_stream_abort`，现用库没有。前者使预备播放器减少预读量，后者唤醒阻塞读取后再关闭，有望减少带宽竞争与释放等待。须单独核对 iOS/Android 库兼容性、取消所有权、缓存和退出行为；本轮未更换库，也未宣称有性能收益实测。
2. **相邻集复用。** 参考实现保留上一集、当前集和下一集三个播放器；Danbo 已批准上限为两个。可以先研究在两个槽位内按滑动方向选择保留哪一集，改善回滑体验；直接照搬三个播放器会改变内存及资源预算，应另行确认设计。
3. **接管尚在准备的任务。** 目前准备未完成时 `ShortplayPreparedSlot.take` 会清理后走普通加载。可评估提升同一集在途准备任务的优先级并交接给当前播放，减少重建；必须覆盖快速连续切集、取消与超时，不以等待预热完成锁死滑动。

这些为源码对照后的后续建议，本轮尚未实施。
