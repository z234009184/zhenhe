# 短剧桌面端适配验证（2026-10-20）

## 实现范围

- macOS、Windows、Linux 正常导航开放短剧；Web/Fuchsia 不开放。移动端继续使用原生后端。
- 目录与搜索结果：可用宽度 720 起显示海报网格，最大内容宽度 1440；窄窗口沿用列表，复用分类、分页及滚动状态。
- 播放页：960 起显示视频与 320 宽常驻选集；窄窗口和全屏使用临时选集面板。画面等比完整显示，窗口缩放不重建播放会话。
- 支持进度、上一集/下一集、音量、静音、倍速、清晰度、弹幕及全屏。快捷键为 Space、左右 ±5 秒、上下切集、M、F、Esc；菜单/输入优先处理键盘。
- 桌面历史使用原有账户/游客分区；历史页最大宽度 1000，分享页沿用现有 640 最大宽度。
- 桌面隐藏下载，不创建原生预热或系统续播卡。单播放实例，旧请求与旧事件不能回写新会话，不修改全局播放器偏好。
- `media_kit_video` 由原有间接依赖改为同版本 `2.0.1` 的直接依赖；没有升级播放器。

## 真实播放证据

以下探针显式访问真实红果接口，使用独立临时存储，不修改真实用户记录，不保存媒体地址或内容密钥。

| 命令 | 结果与证明范围 |
| --- | --- |
| `fvm flutter test integration_test/shortplay_desktop_probe_test.dart -d macos --no-pub` | 通过。锁定依赖下真实加密视频首帧、非零画面尺寸、音轨存在、进度前进、定位到 10 秒、1.5 倍速后进度前进。覆盖过 512×910 竖屏素材。 |
| `fvm flutter test integration_test/shortplay_desktop_route_test.dart -d macos --no-pub` | 通过。使用正式后端、正式页面、真实媒体协调服务与窗口插件，验证播放、音量、倍速、下一集、单实例、保存进度、释放为零、重新创建路由并恢复剧集和断点。覆盖过 1280×720 横屏素材。 |

真实路由测试发现并修复了两处问题：

1. 桌面不再创建手机页面的动画状态，避免退出时首次访问 lazy AnimationController 导致失效 context 断言。
2. MediaKit 的 `open` 返回不代表已经能够定位。桌面恢复进度等待首帧后再执行 seek；关闭信号使等待能够中止。修复前真实续播进度为 0，修复后同一探针恢复到已保存位置。

测试初始化还补齐了正常应用已有的媒体协调服务和 `windowManager.ensureInitialized()`。测试缺少前者会无法取得播放权，缺少后者会触发窗口插件原生断言；这两项属于探针环境，不作为产品缺陷。

音轨存在及播放状态不等于人耳确认扬声器输出。人工听音、长时间连播和所有源清晰度的设备体验仍需验收。

## 正常 macOS 应用界面检查

用户解锁后，使用本次 Debug 构建的正常入口完成以下桌面操作：

- 窄窗口目录显示列表；放大窗口后显示海报网格，桌面没有下载入口。
- 进入“乘风南下”后，宽窗口显示右侧常驻选集；缩小窗口后使用临时选集面板，视频保持完整竖屏比例。
- F 进入原生全屏并隐藏常驻面板；Space 暂停、Esc 退出全屏，缩小窗口后仍保留同一集画面与进度。
- 鼠标打开选集并选择第 2 集，面板关闭后真实视频正常出画；M 静音后控件状态更新。
- 返回目录成功，随后历史页显示第 2 集及已保存的 `0:44 / 0:54` 进度。验证结束停留在历史页，没有继续播放。

原生输入自动化期间播放器路由的辅助功能树曾滞留在目录状态，因此播放控件以实际截图核对；左右快进/快退没有获得可靠的正常应用截图证据，现有证明来自组件测试及真实后端 seek 探针。上述检查不替代全平台、全部快捷键及人工音频验收。

## 自动检查

- 28 个涉及的 Dart 文件执行 `fvm dart analyze <files>`：无诊断。
- `fvm dart format --output=none --set-exit-if-changed <files>`：28 文件、0 改动；`git diff --check` 通过。
- 最终桌面新增测试及移动原生通道测试：16 项全部通过。
- 短剧服务、页面及根导航回归：332 项通过，1 项失败。失败为改动前已复现的 `shortplay_share_view_test.dart` 中“窄屏大字体识别页可滚动且不溢出”，具体是滚动后“开始识别”按钮的 hitTestable 断言；分享页源文件与开始时快照一致。
- 全仓 `fvm flutter test --no-pub --reporter compact`：1000 项通过、1 项跳过、2 项失败。除上述分享页测试外，另一个是未涉及的 `multi_source_controller_test.dart` 中“从搜索页进入详情后会追加后续完成的播放源”。未为本任务修改这两个行为或削弱断言。
- 全仓 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR，353 项 info/warning；本次涉及文件已单独检查为无诊断。
- 新增测试覆盖：五个原生平台/Web 门禁、取消创建与迟到事件、单实例、释放失败重试、音量、全屏原始状态/外部变化/迟到写入/恢复失败、600/960/1440/1920 布局、深浅主题目录、缩放不重建、快捷键、菜单及选集遮罩屏蔽、当前集重试。
- 独立只读评审发现的两项问题已修复并复查：失败后重试当前集；进入前已全屏和系统窗口按钮改变状态时同步全屏。

## 构建与平台边界

- macOS 真实探针均完成 Debug 编译。正常 `lib/main.dart` 入口的 `fvm flutter build macos --debug --no-pub` 也已通过，产物为 `build/macos/Build/Products/Debug/danbo.app`。
- Android 的 `fvm flutter build apk --debug --no-pub` 已通过，产物为 `build/app/outputs/flutter-apk/app-debug.apk`。
- Windows/Linux：当前 Mac 无对应运行环境；现有 `build-windows.yml`、`build-linux.yml` 需要远端 Git revision，当前实现连同用户已有红果修改尚未提交/推送，因此未用旧远端 HEAD 冒充此次构建结果。两平台构建、真实解密、音频、窗口全屏均待各自 workflow/设备验证。
- iOS：本次没有运行构建或设备回归；没有安装或下载任何模拟器运行时。移动端现有组件/控制器/原生通道测试与 Android 构建不能替代 iOS 真机验收。
- 正常 macOS 应用的窗口缩放、原生全屏进入/退出、鼠标选集、返回及历史显示已实测，范围见上节；用户已安装的版本未替换。
- 没有修改签名、Bundle ID、权限、数据库或存储格式，没有执行正式发布脚本。

## 修改文件归属

本次在用户原有红果数据源及其他未提交修改之上增量实现，没有回滚、提交或推送它们。开始时状态与目标文件快照保存在 `/tmp/danbo-desktop-baseline/`，不是正式交付依赖。

- 播放后端：`lib/app/services/shortplay/shortplay_playback_backend.dart`、`shortplay_desktop_backend.dart`、`shortplay_desktop_fullscreen.dart`、`shortplay_platform_policy.dart`。
- 页面：`lib/app/modules/shortplay/views/shortplay_desktop_player_view.dart`、`shortplay_series_collection.dart`、`shortplay_player_view.dart`、`shortplay_catalog_view.dart`、`shortplay_search_view.dart`、`shortplay_history_view.dart`、`shortplay_episode_panel.dart`。
- 编排：`lib/app/modules/shortplay/controllers/shortplay_playback_controller.dart`、`shortplay_validation_controller.dart`、`shortplay_player_route_controller.dart`、`shortplay_search_controller.dart`、`shortplay_share_controller.dart`，以及 `bindings/shortplay_player_binding.dart`、`lib/app_session.dart`。
- 原生契约：`third_party/danbo_shortplay_native/lib/src/native_playback.dart`，桌面 handle 的 textureId 可空，移动创建检查保持原样。
- 依赖：`pubspec.yaml`、`pubspec.lock`。`ios/Podfile.lock` 的本地原生 Pod checksum 更新对应工作区原有 podspec 变更，不代表本次删除了签名库。
- 测试：新增 2 个 `integration_test/shortplay_desktop_*` 探针、5 个 `test/**/shortplay_desktop_*` 测试文件；调整根导航与平台策略测试中的桌面入口预期。
- 规格：`openspec/changes/add-desktop-shortplay/`。跨平台设备验收尚未完成，不归档。

## 剩余人工验收

- 补齐正常应用全部快捷键、弹层焦点、系统按钮切换全屏及进入前已全屏时的恢复体验；这些边界已有逻辑/组件测试，但未全部完成真实窗口人工验收。
- macOS 扬声器听音、弹幕视觉观感、长时间自动连播、连续快速切集、真实源清晰度切换，以及关闭后无残留声音。
- Windows/Linux 构建及同样的真实播放/全屏验收。
- 手机已有播放、滑动切集、横竖屏、后台和返回体验回归；iOS 模拟器如需使用，只能使用已安装的 iOS 27.0。
