# 在线云泽朗读验证记录（2026-09-28）

## 实现

默认在线云泽（zh-CN-YunzeNeural），保留手动切换系统朗读。当前段播放时准备下一段，章末准备下一章首段；合成请求串行，账号隔离临时音频在播放后及停止时清理。暂停从当前片段开头恢复；在线失败保留位置，不自动换声。在线语速与旧系统声音、语速分别保存。

默认服务为 https://tts.wangwangit.com/v1/audio/speech，构建配置 READING_TTS_ENDPOINT 可替换 HTTPS 地址。在线客户端不使用全局登录、Cookie、正文日志拦截器。服务地址和声音参数均集中在 reading_online_tts.dart。

## 本次文件

生产代码：
- lib/app/services/reading/reading_online_tts.dart（新增）
- lib/app/services/reading/reading_tts_engine.dart
- lib/app/services/reading/reading_tts_service.dart
- lib/app/services/reading/reading_tts_handler.dart
- lib/app/data/reading/reading_speech.dart
- lib/app/modules/reading/views/reading_tts_panel.dart

测试：
- test/app/services/reading/reading_online_tts_test.dart（新增）
- test/app/services/reading/reading_tts_service_test.dart
- test/app/services/reading/reading_speech_test.dart
- test/app/modules/reading/reading_tts_panel_test.dart

规划：openspec/changes/add-text-reading-tts 下的 proposal.md、design.md、tasks.md、specs/text-reading-tts/spec.md。

## 验证命令与结果

- `fvm dart format --output=none --set-exit-if-changed <上述 Dart 文件>`：通过。
- `fvm dart analyze <上述 Dart 文件>`：无诊断。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：退出码 0，无 ERROR；全仓库仍有 350 条 info/warning，目标文件未出现诊断。
- `fvm flutter test --no-pub --reporter compact`：505 通过，1 跳过（真实网络测试默认关闭）。
- `fvm flutter test --no-pub --dart-define=RUN_LIVE_TTS=true test/app/services/reading/reading_online_tts_test.dart`：4 通过。新客户端真实请求两段云泽音频，macOS `/usr/bin/afinfo` 均能解析音频格式和时长；没有输出正文响应、用户数据或凭据。
- `fvm flutter test --no-pub test/app/services/reading/reading_online_tts_test.dart`：补强 429 与串行取消覆盖后 3 通过，真实网络测试跳过。
- `fvm flutter build apk --debug --no-pub`：通过。存在项目原有 AGP 版本提示，未升级依赖。
- `fvm flutter build ios --debug --no-codesign --no-pub`：通过，无签名产物。flutter_tts 等既有插件仍通过 CocoaPods 回退。
- `fvm flutter build macos --debug --no-pub`：通过。Apple 构建串行执行。
- `openspec validate add-text-reading-tts --strict`、`git diff --check`：通过。

测试覆盖参数和凭据隔离、错误音频拒绝、503/429 最多一次重试、403 不重试、取消及排队任务失效、临时文件删除、预合成不推进进度、前瞻错误不打断当前播放、跨章预合成、模式切换、旧偏好兼容、快速跳段，以及面板明暗和宽窄屏状态。

## 验收边界

- 未在真机实际试听云泽、连续播放两个章节或验证锁屏、耳机断开、系统抢占和快速切章；自动化接口与解码检查不代表上述体验完成。
- 当前为 macOS 环境，Windows/Linux 尚未构建或运行，也未触发远端 CI。Linux 仅提供在线模式。
- 公开站点和微软上游长期稳定性不受客户端控制；网络变慢时会等待合成，不承诺段间完全无停顿。
- 已保留原工作区修改，不新增依赖、不更改平台权限、签名或数据库。构建前后核对的 Apple 工程、锁文件、平台注册文件未出现新增差异。
