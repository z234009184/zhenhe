# 朗读文字跟随验证（2026-09-28）

## 行为

- 前台打开正在朗读的同一本书时，默认随语音位置自动翻页或滚动，并自动切到正在播放的章节。
- 同页内不反复翻页；滚动模式仅在朗读位置离开安全可视范围时移动。字号或窗口改变后重新定位最新朗读位置。
- 用户手动翻页、滚动、选择目录或书签时暂停跟随，语音继续；点正文中央展开工具栏，选择“回到朗读”重新对齐。“跟随朗读”按钮也可主动暂停跟随。
- 缓冲、暂停、后台、其他书籍、账号变化、销毁后，不用旧语音位置更新页面。自动章节请求可取消，不影响手动章节请求。
- spokenPosition 是显示用进度；持久化的听书断点仍位于当前片段起点。后台播放仍不写视觉阅读进度。

## 精度

在线 API 只提供 MP3，没有逐字时间戳。在线模式使用播放器实际 position/duration 在字素边界上估算位置；标点停顿、数字、英文等可能造成偏差。系统模式使用 flutter_tts 提供的文字进度回调；缺少回调的平台至少按片段起点定位。此实现不声称逐字精准或卡拉 OK 高亮。

## 本次文件

生产代码：
- lib/app/data/reading/reading_speech.dart
- lib/app/services/reading/reading_tts_engine.dart
- lib/app/services/reading/reading_online_tts.dart
- lib/app/services/reading/reading_tts_service.dart
- lib/app/modules/reading/controllers/reading_reader_controller.dart
- lib/app/modules/reading/views/reading_reader_view.dart

测试：
- test/app/services/reading/reading_speech_test.dart
- test/app/services/reading/reading_tts_engine_test.dart
- test/app/services/reading/reading_online_tts_test.dart
- test/app/services/reading/reading_tts_service_test.dart
- test/app/modules/reading/reading_widgets_test.dart
- test/app/modules/reading/reading_tts_panel_test.dart

另同步 add-text-reading-tts 的 proposal、design、spec 和 tasks。保留面板已另行删除的提示文案，相关旧测试改为检查在线模式选中状态，未还原界面文案。

## 验证结果

- `fvm dart format --output=none --set-exit-if-changed <上述 12 个 Dart 文件>`：通过。
- `fvm dart analyze <上述 12 个 Dart 文件>`：无诊断。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：通过，0 ERROR；350 条既有 info/warning。
- `fvm flutter test --no-pub --reporter compact`：512 项通过，1 项真实网络测试按默认配置跳过。
- `fvm flutter build apk --debug --no-pub`：通过。
- `fvm flutter build ios --debug --no-codesign --no-pub`：通过。
- `fvm flutter build macos --debug --no-pub`：通过。Apple 构建串行进行。
- `openspec validate add-text-reading-tts --strict`、`git diff --check`：通过。

自动测试覆盖在线时间映射与字素边界、系统文字回调、旧片段和暂停后的回调失效、持久化断点不被估算位置覆盖、四种分页模式与滚动、重排、手动暂停跟随、回到朗读、前后台、其他书籍、页面关闭及跨章请求取消。

## 待设备验收

实际云泽听感与翻页时机、长时间跨章、锁屏返回及原生系统语音回调频率尚未真机验收。Windows/Linux 未在当前 macOS 环境构建或运行。上述自动测试和构建结果不能替代设备体验。
