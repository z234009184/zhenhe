# 短剧手势与首页分类优化（2026-10-15）

## 修改内容

- 移除短剧播放器左右两侧的亮度、音量手势覆盖区域，两侧上下滑动交由原有分页器切集；保留横向拖动进度、长按临时倍速和单击播放控制。
- 新增 `lib/app/common/app_category_tab_bar.dart`，从现有首页提取相同的分类字体、字重、字距、主题颜色、间距和指示条；首页与短剧目录共用这一组件。
- 短剧目录使用同一个 `TabController` 关联分类栏和 `TabBarView`。支持点击分类及列表跟随手指左右切换，各分类独立保留列表、筛选和滚动位置。
- 每个分类页的筛选、刷新、分页、重试明确携带目标分类，避免横向切换时两页同时存在导致请求归属错误。已有请求取消、迟到结果失效和去重机制继续生效。

## 本轮文件

- `lib/app/common/app_category_tab_bar.dart`（新增）
- `lib/app/modules/home/views/home_category_navigation.dart`
- `lib/app/modules/shortplay/views/shortplay_catalog_view.dart`
- `lib/app/modules/shortplay/controllers/shortplay_catalog_controller.dart`
- `lib/app/modules/shortplay/views/shortplay_gesture_layer.dart`
- `lib/app/modules/shortplay/views/shortplay_player_view.dart`
- `test/app/modules/shortplay/shortplay_catalog_view_test.dart`
- `test/app/modules/shortplay/shortplay_episode_panel_test.dart`
- `test/app/modules/shortplay/shortplay_long_press_test.dart`

## 验证

先用 Widget 测试复现两个行为：分类列表拖动后位置仍为 0、左右边缘上滑被亮度音量手势拦截而没有切集；修复后相应断言通过。

- `fvm dart format --output=none --set-exit-if-changed`（本轮 9 个 Dart 文件）：通过，0 个变更。
- `fvm dart analyze`（共享分类组件、首页分类、短剧模块及对应测试）：通过，无诊断。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 error；其余非错误诊断均位于本轮修改范围之外。
- 相关 Widget 回归：17 项通过，包含左右跟手切分类、快速点选、各页筛选和滚动位置保留、两侧上下切集、横屏、选集缩放、长按倍速，以及 320 窄屏、大字体、八套主题与明暗模式。
- `fvm flutter test --no-pub --concurrency=2 --reporter compact`：全仓 880 项通过，1 项跳过。
- `fvm flutter build ios --profile --no-pub`：通过。
- `codesign --verify --deep --strict build/ios/iphoneos/Runner.app`：通过。
- `fvm flutter build apk --debug --no-pub`：通过。
- `git diff --check`：通过。

## 真机待验收

iPhone 17 重新连接后，已使用 `xcrun devicectl device install app` 覆盖安装本轮 Profile 包，并通过 `device process launch --terminate-existing` 确认应用启动；交互效果待用户验收。Android 本轮仅构建；桌面平台未运行本轮构建，新短剧仍只在移动端开放。

1. 播放页从左侧、中间和右侧分别上下滑动，应正常切集，亮度与音量不变；再确认横向进度、长按倍速和单击操作正常。
2. 在短剧目录左右拖动列表，观察列表和分类指示条连续跟手；快速点选较远分类后内容与高亮一致。
3. 在不同分类选择男频／女频并滚动，来回切换和播放返回后保持原状态；刷新、加载更多及错误重试归属当前操作的分类。
4. 对照原首页的分类字体和选中样式，并检查明暗模式及原首页旧短剧入口。

流畅度和误触改善仍需 iPhone 17 人工确认，自动测试和构建结果不替代真机验收。
