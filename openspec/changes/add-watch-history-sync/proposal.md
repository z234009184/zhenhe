## Why

当前项目的播放记录仅保存在本地，用户在多设备登录同一账号后无法同步观看记录与续播进度，影响连续观影体验，也与现有账号体系能力不匹配。

## What Changes

- 新增账号级观看记录云同步能力，支持普通视频与短剧的历史记录同步
- 新增本地缓存与服务端记录的合并策略，保证离线可用和多端续播
- 调整历史记录读取、写入、删除链路，统一由新的记录仓库层负责
- 更新设置页与历史页文案，使其与“登录后可同步”的行为一致

## Impact

- Affected specs: `watch-history-sync`
- Affected code:
  - `lib/app/services/history_service.dart`
  - `lib/app/modules/video_detail/controllers/video_detail_controller.dart`
  - `lib/app/modules/short_video/controllers/short_drama_player_controller.dart`
  - `lib/app/modules/history/controllers/history_controller.dart`
  - `lib/app/modules/history/views/history_view.dart`
  - `lib/app/modules/setting/views/setting_view.dart`
  - `lib/app_session.dart`
