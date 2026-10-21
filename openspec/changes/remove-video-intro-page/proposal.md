## Why
影视介绍页与播放详情页展示内容高度重复，用户从搜索、收藏、消息等入口进入影片时需要多一次点击才能播放。播放详情页已经承载播放器、选集、多源、收藏、下载和影视内容信息，可以直接作为影片入口。

## What Changes
- 移除 `VIDEO_INTRO` 页面、路由和绑定。
- 所有原本进入影视介绍页的入口改为直接进入 `VIDEO_DETAIL` 播放详情页。
- 保留搜索合并结果的多源参数传递，确保播放详情页仍能展示和切换多源。
- 收藏入口不再依赖介绍页刷新，改由播放详情页现有的详情刷新逻辑补全剧集。

## Impact
- Affected specs: video-navigation
- Affected code:
  - `lib/app/routes/app_pages.dart`
  - `lib/app/routes/app_routes.dart`
  - `lib/app/modules/search/controllers/search_controller.dart`
  - `lib/app/modules/favorite/controllers/favorite_controller.dart`
  - `lib/app/modules/favorite/views/favorite_view.dart`
  - `lib/app/modules/message/views/user_detail_dialog.dart`
  - `lib/app/modules/video_intro/`
  - tests around search/favorite navigation where applicable
