# Design

## Context

媒体书源表由漫画阶段建立。现有 `MediaPlaybackCoordinator` 只管理音乐和视频，`MusicAudioService` 独占音乐播放器状态。有声书须有自己的播放状态，不能复用音乐列表或覆写音乐 MediaItem。

## Goals / Non-Goals

**Goals:** 独立有声书源、播放进度、后台控制、离线与三类媒体互斥。

**Non-Goals:** 系统 TTS、登录或付费站点、未经跨平台验证的流格式。

## Decisions

- 音频源复用 `reading_media_sources`，类型为 `audio`；静态搜索/目录共享解析组件，正文求值得到可直接播放的 URL 列表。
- `AudiobookPlaybackService` 独占一个 `just_audio` 播放器和一个 `AudioHandler`。扩展 `MediaPlaybackCoordinator` 注册/激活/解除有声书所有者；音乐、视频、有声相互激活时先暂停当前者，再切换系统控制。桌面虽不使用移动端 handler，仍通过协调器执行互斥。
- 进度为章节 URL 与毫秒位置，保存于账号分区；章节下载只处理已验证的直接媒体文件。取消、退出和任务代际失效后不回写状态。
- 播放页面使用现有阅读语义色和独立迷你控制栏，离开阅读页面仍可后台播放；退出账号停止并释放。
- [Legado with MD3](https://github.com/HapeLee/legado-with-MD3) 的多分类书架与阅读界面可作交互参考；其公开帮助页的“听书”条目描述的是 TTS，因此独立章节音频的播放、后台控制和媒体互斥按 Danbo 既有播放器能力设计，并逐平台验证，不将 TTS 行为当作音频源规范。

## Risks / Trade-offs

- [平台媒体控制差异] → Android/iOS/macOS 设备验证，Windows/Linux CI 构建和前台播放回归。
- [第三方直链失效] → 保留进度、显示重试；离线文件优先读取。
- [媒体争用] → 协调器测试覆盖双向切换、停止及中断。

## Migration Plan

不更改现有音乐持久化。音频源先禁用，数据库读回和五平台能力验证后逐源启用；失败可停用源并保留已下载内容。
