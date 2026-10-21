# Proposal

## Why

现有阅读没有独立有声书内容与播放位置。新增有声书应与音乐、视频共用媒体会话协调，避免多路声音和错误的锁屏控制。

## What Changes

- 阅读分类增加有声书搜索、书架、详情、选集与播放页面。
- 复用漫画阶段建立的媒体书源表，按有声类型分发已验证源。
- 增加按章进度、后台播放、倍速、定时停止和选章下载，并处理媒体互斥。

## Capabilities

### New Capabilities

- `audiobook-reading`: 有声书源、播放、进度、离线与媒体会话行为。

### Modified Capabilities

无。

## Impact

影响阅读 UI、账号存储、下载与 MediaPlaybackCoordinator；复用 just_audio/audio_service，不加入文字转语音，不改变现有音乐/视频播放契约。
