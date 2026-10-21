# 阅读体验升级：第一批验收

日期：2026-09-25。范围为个人页阅读入口、阅读首页和阅读器。保留原有阅读模块未提交内容；不修改数据库、登录或播放器业务。

## 已实现

- 个人页阅读卡片裁剪悬停与点击反馈，圆角不再露出方形墨水层。
- 首页采用暖灰／微暖白表面，统一三个入口按钮的高度、字号与图标，继续阅读展示封面、章节与进度。
- 分页与滚动共用章节、段落、UTF-16 偏移；旧设置默认分页。分页依据真实行布局，同页同段合并绘制；异步批次让出事件循环并在重排、销毁和账号失效时取消。
- 左右滑动、正文两侧点击、方向键／PageUp／PageDown／空格翻页；中央点击切换浮动工具栏。减少动态效果时取消翻页过渡。
- 目录按需展开，书签和排版可操作；关闭弹层恢复正文键盘焦点。上一章到末页，下一章到首页，失败保留当前正文和位置并支持重试。
- 夜间炭灰底与暖灰文字；浅色、纸张及跟随系统独立于媒体背景。iOS 26 操作复用原生按钮，其余平台固定操作层使用已有玻璃包；高对比、辅助导航、减少动态效果使用实色表面。

## 修改位置

- `lib/app/modules/profile/views/profile_view.dart`：入口卡片裁剪。
- `lib/app/modules/reading/views/reading_pages.dart`、`reading_widgets.dart`、`reading_style.dart`：首页与局部语义色／交互表面。
- `lib/app/modules/reading/views/reading_reader_view.dart`、`reading_pagination.dart`：阅读器和分页布局。
- `lib/app/modules/reading/controllers/reading_reader_controller.dart`、`lib/app/data/reading/reading_library.dart`：跨章恢复意图及兼容设置。
- `test/app/modules/reading/`：分页、设置兼容、故障、恢复与 Widget 回归。

## 自动验证

- 目标 `fvm dart analyze`：无诊断。
- 阅读相关测试 47 项通过；连同 Root、媒体协调器、玻璃导航回归共 66 项通过。
- 测试覆盖长段落、中英文与表情无重复／遗漏；取消布局；旧设置兼容；字号和宽度改变保持位置；点击、滑动、键盘与模式切换；书签；关闭弹层后键盘恢复；跨章失败与重试。
- 首页 Widget 覆盖八套主题、明暗、320／1200 宽与大字号，三个操作高度一致。
- 全仓库 analyze：341 项已有 info/warning，0 ERROR。目标文件无新增诊断。
- `openspec validate add-reading-module --strict`、目标格式检查、`git diff --check` 通过。

## 实际 macOS 证据

使用本机构建版及已有登录会话，没有使用测试账号数据替代真实链路。验证进入阅读、打开已有书籍、键盘方向键由第 1 页到第 2 页、工具栏及排版弹层、浅色和跟随系统切换。测试后恢复跟随系统配色。截图仅为当前窗口，不代表用户最终视觉认可：

- [阅读首页（深色）](../../build/reading-ui-preview/home-macos-dark.png)
- [沉浸阅读（深色）](../../build/reading-ui-preview/reader-macos-dark.png)
- [浮动操作栏](../../build/reading-ui-preview/reader-macos-controls.png)
- [沉浸阅读（浅色）](../../build/reading-ui-preview/reader-macos-light.png)

截图保存在构建产物目录，不加入源代码或测试样本。

## 未完成验收与下一批

- 等待用户对首页和阅读器的视觉反馈，再统一搜索、详情、书源和下载页面；这些页面当前保持既有实现。
- 手机触摸、真实触控板惯性、iOS 26 原生控件与 VoiceOver、移动端明暗和宽窄窗口视觉仍需设备验收。
- 未进行实际媒体播放的边听边读测试；仅有媒体状态与导航自动回归证据。
- Windows/Linux CI 未执行；不得由 macOS 构建推断通过。
- 书源返回的书名包含额外字段文本属于现有源解析质量问题，本轮未修改书源规则；后续应单独复核真实响应与规则。

## 最终构建与清理

以下命令均在本次执行并通过：

- `fvm flutter build apk --debug --no-pub`
- `fvm flutter build ios --debug --no-codesign --no-pub`
- `fvm flutter build macos --debug --no-pub`

本次构建产生的 CocoaPods 版本标记与 Xcode 工程自动重写已逐项检查并恢复到本轮开始状态，未留下无关平台工程修改。macOS 构建版已运行并完成上述交互验证；最后检查时 Mac 锁屏，未绕过锁屏继续操作。

本次交付状态：OpenSpec 5.1／5.2／5.3／5.6 完成；5.4 视觉验收和 5.5 后续页面迁移保持未完成。
