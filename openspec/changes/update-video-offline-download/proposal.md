## Why
当前影视下载以 M3U8 切片落盘和本地播放为主，但完成判定、恢复下载、切片完整性、路径稳定性和移动端文件可见性存在风险。用户也希望桌面端能自定义下载路径，移动端能在文件 App 中查看或方便分享下载源文件。

## What Changes
- 将 M3U8 下载产物规范为“离线 HLS 包”：稳定任务目录、`index.m3u8`、切片目录、`manifest.json` 元数据。
- 修复下载完整性判定：只有本地清单、播放列表和全部切片有效时才标记完成。
- 统一离线播放入口：已下载视频优先通过本地 HTTP 服务播放，避免平台间 `file://` 行为差异。
- 增加下载路径管理：桌面端支持选择并持久化下载根目录；移动端使用应用文档目录下可见的 `DBVideo` 默认目录。
- 增加移动端导出能力：将单集离线包导出为压缩包或分享文件，方便用户保存到文件 App 或分享源文件。
- 增加实验性 MP4 导出 PoC：在 Android、iOS、macOS 上尝试使用 ffmpeg 对完整离线 HLS 包执行无损转封装，失败时回退到离线包导出。
- 降低 Android 存储权限要求：默认不依赖“管理所有文件”权限，优先使用应用专属目录和导出流程。

## Impact
- Affected specs: `video-offline-download`
- Affected code:
  - `lib/app/utils/downloader/download_manager.dart`
  - `lib/app/utils/downloader/m3u8_downloader.dart`
  - `lib/app/utils/downloader/mp4_downloader.dart`
  - `lib/app/common/video_player/player_controller.dart`
  - `lib/app/modules/download_page/**`
  - `pubspec.yaml`
  - 平台配置：`ios/Runner/Info.plist`，Android 存储权限配置
- Data migration:
  - 旧的 `taskId.hashCode` M3U8 目录需要迁移或兼容读取到稳定目录。
  - 旧下载任务缺少 `manifest.json` 时，需要在加载时重建或标记为需修复。
