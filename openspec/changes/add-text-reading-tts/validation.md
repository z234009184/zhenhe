# 验证记录（2026-09-26）

- 已执行 `fvm flutter pub get`、目标 Dart 分析、朗读模型／引擎／服务／媒体协调器／面板测试，均通过；OpenSpec 严格校验通过。
- Android Debug APK、iOS Debug 无签名构建、macOS Debug 构建通过。`flutter_tts` 在 iOS/macOS 通过 CocoaPods 回退构建，非 SPM 插件；没有改动项目原有 Podfile。
- 全仓库 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` 未通过：现有 `test/app/modules/reading/reading_widgets_test.dart` 中的 `ReadingStore` 测试子类未实现漫画／有声缓存接口。这一处不属于本次 TTS 增量；目标文件分析无诊断。
- 未执行 Windows CI、真实 Android/iOS/macOS 设备的语音质量、后台保持、系统中断、耳机断开和视觉验收。Linux 不在本次范围。上述项目不得视为已通过。
- iOS 语音插件取消播报时未完成原生 `speak` Future，本次引擎包装已在 `stop` 时解除上层等待，并有 MethodChannel 测试；真实设备仍需确认回调与音频会话行为。

验收建议：在设备上从文字书启动朗读，切后台、关阅读页、切音乐／视频／第三方有声书、耳机断开、退出并更换账号，检查一次只发声一个媒体、位置不串账号；再用深浅色和窄屏检查面板可滚动与按钮可触达。
