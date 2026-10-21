## Why
当前播放器弹幕解析地址在 `PlayerController` 中写死为单一接口，所有影视源都会使用同一个弹幕解析服务。不同资源源站可能需要不同的弹幕解析接口，硬编码会导致部分源无法按源配置弹幕，也不利于服务端动态调整。

## What Changes
- 在 Supabase 的影视资源表中为每个源增加可选的弹幕解析地址字段。
- 应用拉取默认源和自定义源时读取该字段，并随搜索结果、详情页、多源切换、收藏恢复一路传递到播放器。
- 播放器加载弹幕时优先使用当前影视源配置的弹幕解析地址，未配置时不请求弹幕或按兼容策略使用默认值。
- 弹幕缓存键加入解析接口维度，避免同一播放地址在不同弹幕接口下复用错误缓存。

## Impact
- Affected specs: video-playback
- Affected code:
  - `lib/app/data/video_source_entity.dart`
  - `lib/app/data/movie_detail_entity.dart`
  - `lib/app_session.dart`
  - `lib/app/modules/search/controllers/search_controller.dart`
  - `lib/app/modules/video_detail/controllers/multi_source_controller.dart`
  - `lib/app/services/favorite_service.dart`
  - `lib/app/common/video_player/player_controller.dart`
  - generated JSON helpers under `lib/generated/json/`
- Database:
  - `resource` 增加可空文本字段，建议命名 `danmaku_api_url`
  - 如自定义源也要支持，`custom_vod_resource` 同步增加 `danmaku_api_url`
