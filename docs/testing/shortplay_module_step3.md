# 完整短剧模块：第 3 步验收记录

日期：2026-10-14。OpenSpec：`complete-mobile-shortplay-module`。
用户已确认第 2 步“已测试，目前还可以，可以进行下一步”。本步实现和自动检查完成，iPhone 17 最新版已覆盖安装启动；用户已反馈“好的已测试，继续下一步吧”，第 3 步人工通过；第 4 步开始。

## 本步行为

- 原有中央区域竖向跟手翻集保留；左右边缘各 18%（36–100 逻辑像素）纵滑分别调节亮度／音量，水平滑动预览进度，松手才定位一次。选集面板、退出清理时禁用调节，进度条与翻页互不抢手势。
- 亮度只改应用临时亮度，不申请系统亮度权限。首次调节保存原应用覆盖／系统跟随状态；退出等写入结束后恢复。系统音量保留用户的新值，模块临时关闭的系统音量浮层设置退出恢复；不注册或移除其他播放器的音量监听。
- 平台调节串行合并最新目标，后台取消未发送的目标及手势；异步读取或定位的迟到结果不能覆盖新手势。调节／定位失败在轻量 HUD 提示，不阻塞视频。
- 底部进度条和水平手势共用同一预览状态、手势 token 与剧集身份。加载中禁用定位；暂停状态不因拖拽恢复。拖动期间自然播完后若定位到片中，恢复原播放意图，用户显式暂停／后台优先。
- 原生当前会话的真正 completed 事件触发自动下一集；重复／迟到事件、已停止、隐藏、后台或退出均有门禁。手势中先延期，返回前台再处理有效完成；手动选集更新身份后旧完成不再生效。最后一集停留，显示播放结束；竖屏点画面重播，横屏点底部重播按钮。
- 末集重播先定位 0，再核对后台、意图和 handle 后播放，定位等待中暂停或退后台不会重新出声。
- 底部全屏按钮进入横屏，再点或返回先恢复 Danbo 方向基线；打开选集时先收起面板，再退出横屏，再返回目录。方向与布局调整均不重建当前 Texture 或播放器，暂停仍保持。
- 播放中空闲 4 秒淡出控制区；竖屏点画面沿用暂停／继续并显示控件，横屏单击画面只显隐控制层，不改变播放状态；进度、选集和手势操作时保持控件可见，返回按钮始终可用。

## 归属与改动文件

- `lib/app/modules/shortplay/controllers/shortplay_playback_controller.dart`：完成资格、末集重播、播放意图版本和成功定位状态；不改原生解析／解密实现。
- `controllers/shortplay_player_route_controller.dart`：自动下一集 Worker、前后台／剧集身份门禁、等待平台恢复后退出；保存并释放全部 Worker。
- `controllers/shortplay_interaction_controller.dart`：手势、控件计时器、定位预览、串行平台写入和恢复。
- `lib/app/services/shortplay/shortplay_player_environment.dart`：复用现有 screen_brightness／volume_controller 和 SystemChrome；平台调用仅移动端，不新增依赖／权限／签名配置。
- `views/shortplay_gesture_layer.dart`、`shortplay_episode_pager.dart`、`shortplay_player_view.dart`、`shortplay_player_controls.dart`：区域手势、HUD、横屏和底部进度条整合。
- 相应 Controller、Widget、SDK MethodChannel 测试与当前 OpenSpec 任务／设计；旧短剧和首页保持独立。

## 验证证据

- `fvm dart format --output=none --set-exit-if-changed <13 个本步 Dart 文件>`：0 变化。
- `fvm dart analyze lib/app/modules/shortplay lib/app/services/shortplay test/app/modules/shortplay test/app/services/shortplay/shortplay_player_environment_test.dart`：无诊断。
- 相关回归 113 项通过；最后加入前台恢复完成资格后，对应自动连播及 8 个面板 Widget 合计 12 项通过。
- `fvm flutter test --no-pub --reporter expanded`：721 项通过、1 项既有跳过、0 失败，包含最终全部逻辑。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR，350 个既有 info／warning，本步无新增诊断。
- `fvm flutter build apk --debug --no-pub`：成功，本步 Android 未覆盖安装或人工验收。
- iPhone 17 正常 `fvm flutter run --debug --no-pub -d <iPhone17>`：现有签名构建成功（41.2 秒），安装启动阶段完成（26.9 秒）。以 Bundle ID 对应应用路径与设备进程匹配确认最新版运行（PID 6309），已有 Flutter 启动日志；不把启动记作播放／交互验收。
- Widget 覆盖窄屏、横向、大字体与长剧集面板，以及水平定位保留暂停、亮度调节不翻集、横屏返回不重建、进度条拖动中自然播完不跳集／定位后恢复。
- SDK 通道测试验证恢复原亮度覆盖或系统跟随、方向和音量浮层，保留新音量、不写系统亮度；桌面不调用这些移动插件。
- 可复现红灯后修复：重播迟到定位在后台播放、旧 seek 清空新预览、底部进度条被自动下一集打断、停止后排队自动下一集复活、回前台未处理有效完成。独立审查复核无剩余重要代码问题。
- `git diff --check`、OpenSpec 严格验证通过。70 个受保护文件哈希无变化，保留原用户工作区、旧短剧、依赖／平台配置、VS Code 配置和既有 Gradle 修改。

本次为 Debug 真机交付。真实亮度／音量、横竖屏动画、声画、连续切集和退出恢复需要下面人工验收；没有把 Widget 的空 Texture 当作真实视频证据。iPhone 11 Pro、Android 人工验收及桌面构建未执行；桌面新入口仍关闭，Profile 性能未测。

## iPhone 17 人工测试

1. 中央上／下翻集，连续快滑、反向滑、小幅回弹正确，无旧画面／残音；保持第 2 步面板等比缩放功能正常。
2. 等一集自然播完，自动下一集；最后一集结束停留，竖屏点画面、横屏点重播按钮从头重播，不跳到别的剧。
3. 水平滑预览后松手定位，底部进度条拖动；分别在播放与暂停时测试。按住进度条直到自然播完，再拖回片中松手，仍在同一集且原播放意图正确。
4. 在最左／右边缘上下滑调整亮度／音量，HUD 数值与真实效果对应，不切集。退出后亮度恢复，系统音量仍为新值；物理音量键继续正常。
5. 点底部全屏进入横屏，开关侧面选集、拖进度、暂停／继续；返回先关面板，再恢复方向，之后返回目录，无重建黑屏／残音。横屏播放器使用全部屏幕高度，控件浮在画面底部；单击显隐控件不改变播放／暂停状态，底部按钮暂停／继续。竖版画面在横屏完整显示，横版不被底栏压缩；刘海两侧安全区正常。
6. 播放／暂停／重播定位等待中退后台、锁屏再回来，暂停意图正确，不在后台重新出声；加载／切集／横屏中立即退出，方向、亮度和导航恢复。
7. 空闲时控件淡出，横屏点视频显隐且不暂停，竖屏点击保持原暂停行为；返回按钮始终可见；明暗、主题、长剧名／大字体布局正常。

本步人工通过后才进入第 4 步搜索与本地续播。


## 横屏浮动控件优化（本步人工反馈）

- 横屏视口现在使用完整屏幕高度，不再扣除底栏。进度、选集、暂停／重播及全屏按钮浮在画面底部，采用透明到黑色渐变，文字和导航按钮避开左右安全区。视频保持原比例，竖版片源有自然左右留白，不拉伸。
- 横屏单击画面只显隐控制层、标题和标签；暂停／继续由底部按钮完成，暂停状态也可以手动隐藏控件。竖屏原点击暂停行为保持。返回始终可用；选集面板动画只缩放现有表面。
- 小屏横屏错误态暂时隐藏浮动底条和元数据，避免遮挡加载失败／退出清理失败的重试按钮。错误解除后控件恢复。
- 新增满高视口和安全区断言；点击显隐不增加原生调用、暂停意图保持；分页测试使用真实视口高度。新增 `shortplay_player_landscape_test.dart` 验证真实点击“重新播放”创建新会话，以及点击“重试返回”清空 Texture 并恢复环境。

本次增量文件：

- `lib/app/modules/shortplay/models/shortplay_player_layout.dart`
- `lib/app/modules/shortplay/controllers/shortplay_interaction_controller.dart`
- `lib/app/modules/shortplay/views/shortplay_player_controls.dart`
- `lib/app/modules/shortplay/views/shortplay_player_view.dart`
- `test/app/modules/shortplay/models/shortplay_player_layout_test.dart`
- `test/app/modules/shortplay/shortplay_episode_panel_test.dart`
- `test/app/modules/shortplay/shortplay_player_landscape_test.dart`
- 当前 OpenSpec `design.md` 与本验收记录。

最终验证（包含错误态修正）：

- 7 个 Dart 文件目标格式检查：0 变化。短剧模块及测试 `fvm dart analyze`：无诊断。
- `fvm flutter test --no-pub --reporter expanded`：723 通过、1 既有跳过、0 失败。一轮较早的并发回归中，既有多源搜索测试在固定 30 ms 等待后未得到结果；该文件单独 13 项通过，顺序回归及最终全量回归通过，未修改该业务或测试。
- `fvm flutter build apk --debug --no-pub`：成功（43.2 秒），未安装到 Android。
- iPhone 17 正常 Debug 运行：现有签名构建 31.8 秒，安装启动 26.6 秒；最终 Dart 修改热更新成功（205/5121 libraries），devicectl 确认应用前台启动。真机显示效果／声画仍由用户验收。
- 独立审查发现的浮动底条遮挡重试已红灯复现、绿灯验证并复审关闭，无新增 Texture 重建问题。
- `git diff --check`、OpenSpec 严格验证与 70 个受保护文件哈希检查通过。

请重点复测上方第 5、7 项：全屏高度、点击显隐、底部暂停与进度拖拽、侧面选集缩放、返回恢复，以及错误时重试可操作。本增量仍属于第 3 步，用户已确认人工验收通过，任务 3.2 完成。
