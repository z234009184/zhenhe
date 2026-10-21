# iOS 切集首帧停住的现场与修复（2026-10-15）

## 真机现场

用户保留了 iPhone 17 上“上滑下一集、显示首帧、没有播放图标，点击立刻播放”的现场。本轮没有先重启、安装或操作屏幕；通过 LLDB 附加到已安装应用，读取当前原生会话：

| 状态 | 现场值 |
| --- | --- |
| 原生会话数／待创建数 | 1／0 |
| `firstFrame` | true |
| `wantsToPlay` | true |
| `AVPlayer.rate` | 0 |
| `timeControlStatus` | paused |
| `reasonForWaitingToPlay` | nil |
| `AVPlayerItem.status` | ReadyToPlay |
| `playbackBufferEmpty` | false |
| `playbackLikelyToKeepUp` | true |
| `seeking`／`muted` | false／false |
| 当前进度 | 0 秒 |
| 可读媒体范围 | 0–173.467 秒 |
| 已选倍速 | 1.25 |

继续运行后再次检查，状态仍保持不变。随后只调用现有 `sendProgress` 一次，原生速率即恢复到 1.25，继续运行后进度确实前进，验证了现有恢复逻辑本身有效。调试器已安全分离，应用继续运行。没有记录媒体地址、密钥或账号数据。

## 已定位的缺陷

`SPPlayerSession.sendProgress` 已包含“仍想播放、非定位中、媒体就绪且当前位置可读、未到结尾”时恢复速率的检查，但入口主要依赖媒体项目 KVO 和进度通知。速率意外归零后，进度时钟可能停止，媒体项目也可能没有新的变化，导致恢复检查长期不执行。

界面还要求 `!wantsToPlay` 才显示中央播放按钮，因此“实际暂停但仍想播放”的状态既没有自动恢复，也没有播放图标。点击屏幕走的是实际 `playing` 状态判断，所以立即重新发起播放，与用户现象一致。

本次没有捕获最初使 AVPlayer 速率归零的内部事件，不能据此断言是某个特定系统中断；已确认并修复的是归零后无法自行恢复的入口缺失，以及播放按钮被意图标记隐藏的问题。

## 修改

- `third_party/danbo_shortplay_native/ios/Classes/SPNativePlayback.mm`：原生 `rate` KVO 在主队列上先执行既有状态检查，再发布实际播放状态。继续沿用主动暂停、后台、定位、可读媒体、就绪与结尾边界，没有增加重试定时器或固定等待。
- `lib/app/modules/shortplay/views/shortplay_player_view.dart`：已有首帧、实际未播放且没有加载／缓冲时显示播放按钮，不再由“想播放”的标记遮住。
- `third_party/danbo_shortplay_native/test/ios/paused_session_test.mm`：撤掉进度观察者来模拟暂停后不再有进度通知，不允许测试手工调用恢复方法；旧实现失败，修复后通过。
- `test/app/modules/shortplay/shortplay_controls_visibility_test.dart`：模拟意图为真但实际暂停，验证播放图标可见且点击能恢复；原有加载、横屏和选集逻辑继续回归。

## 验证记录

- `python3 third_party/danbo_shortplay_native/test/ios/run_paused_session_test.py`：通过。使用生产 Objective-C++ 会话和真实 AVPlayer 解码，覆盖无进度通知恢复、主动暂停不重启、倍速、自然结束与释放。
- `python3 third_party/danbo_shortplay_native/test/ios/run_local_session_test.py`：通过，覆盖本地缓存播放、定位、暂停和释放。
- `fvm flutter test --no-pub test/app/modules/shortplay/shortplay_controls_visibility_test.dart test/app/modules/shortplay/shortplay_prepared_preview_test.dart --reporter expanded`：4 项通过，包含按钮与预备首帧交接。
- `fvm dart format --output=none --set-exit-if-changed`（本轮两个 Dart 文件）：通过。
- `fvm dart analyze lib/app/modules/shortplay test/app/modules/shortplay`：通过，无诊断。
- `fvm flutter test --no-pub --concurrency=2 --reporter compact`：全仓 880 项通过、1 项跳过。
- `fvm flutter build ios --profile --no-pub` 及包签名校验：通过。
- `fvm flutter build apk --debug --no-pub`：通过。
- 独立只读代码审查：未发现确定问题；仍需真机确认连续切集和系统中断。

## iPhone 17 人工确认重点

本轮最终 Profile 包已通过 `xcrun devicectl device install app` 覆盖安装到 iPhone 17，随后 `device process launch --terminate-existing` 确认启动成功。以下播放效果待用户人工反馈，不能把安装启动记作功能验收通过。

1. 在 1、1.25、1.5、2 倍速下连续上滑、下滑，首帧后应自行播放。
2. 主动暂停后停留，打开选集／设置、拖动进度后仍遵循暂停意图；手动继续播放正常。
3. 切到后台、返回前台、横屏再返回和系统音频中断后，确认无抢播或声音残留。
4. 原生确实未播放且没有加载时，中央播放图标应可见并可操作；已预备的切集继续保持画面连续交接。

原生测试中的 macOS 刷新时钟和加密 C 边界使用测试替身，不能代替 iPhone 上真实加密媒体与系统中断的人工验收。Android 本轮仅构建；桌面平台未运行，新短剧入口仍仅移动端开放。
