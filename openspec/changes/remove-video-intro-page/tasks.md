## 1. Navigation
- [x] 1.1 将搜索结果点击入口从 `VIDEO_INTRO` 改为 `VIDEO_DETAIL`，保留 `movie/allSources` 参数结构。
- [x] 1.2 将收藏入口从 `VIDEO_INTRO` 改为 `VIDEO_DETAIL`，不再使用 `needRefresh` 参数。
- [x] 1.3 将消息用户详情中的影片入口改为 `VIDEO_DETAIL`。
- [x] 1.4 检查历史、下载、首页继续观看等入口仍可直达播放详情页。

## 2. Route Cleanup
- [x] 2.1 从 `app_pages.dart` 移除 `VIDEO_INTRO` 的 import 和 `GetPage`。
- [x] 2.2 从 `app_routes.dart` 移除 `VIDEO_INTRO` 常量和路径。
- [x] 2.3 删除 `lib/app/modules/video_intro/` 模块文件。
- [x] 2.4 更新不准确的注释或命名，避免残留“VideoIntro”引用。

## 3. Validation
- [x] 3.1 使用 `rg` 检查 `VIDEO_INTRO`、`VideoIntro`、`video_intro` 无残留有效引用。
- [x] 3.2 运行相关 Flutter 测试。
- [x] 3.3 运行 `fvm flutter analyze`，确认没有新增编译错误。
