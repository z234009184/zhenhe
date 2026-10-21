## REMOVED Requirements
### Requirement: Video Intro Page Before Playback
**Reason**: 播放详情页已经覆盖影视介绍、选集、多源、收藏、下载和播放能力，保留独立介绍页会造成重复路径和额外点击。

**Migration**: 原 `VIDEO_INTRO` 入口直接跳转到 `VIDEO_DETAIL`，并沿用现有 `MovieDetailEntity` 或 `{'movie', 'allSources'}` 参数结构。

#### Scenario: Search result opens playback detail directly
- **WHEN** 用户点击搜索结果
- **THEN** 应用 SHALL 直接打开播放详情页
- **AND** 如果搜索结果来自合并影片，播放详情页 SHALL 收到所有可用源

#### Scenario: Favorite opens playback detail directly
- **WHEN** 用户点击收藏影片
- **THEN** 应用 SHALL 直接打开播放详情页
- **AND** 播放详情页 SHALL 使用现有详情刷新逻辑补全剧集数据
