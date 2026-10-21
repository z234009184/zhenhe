## Context
项目没有内置 ffmpeg，影视离线下载主要面对 HLS/M3U8。将切片转封装为 MP4 会引入包体积、平台构建、耗电、性能和授权风险，因此本变更继续采用“下载切片后播放”的方向，把散落切片整理成可验证、可播放、可导出的离线包。MP4 导出仅作为实验性增强能力，不作为主下载和播放链路的前置条件。

## Goals / Non-Goals
- Goals: 修复 M3U8 下载完成误判、恢复失败、路径不稳定、移动端文件不可见的问题。
- Goals: 让桌面端支持自定义下载目录，并让移动端能通过文件 App 或分享面板导出离线源文件。
- Goals: 统一离线播放路径，降低 `file://` 在 iOS/macOS/Android 上的差异风险。
- Goals: 在支持的平台上验证 ffmpeg 无损转封装离线 HLS 包为 MP4 的可行性。
- Non-Goals: 不把 HLS 强制合成为 MP4，不让 MP4 导出失败影响离线播放。
- Non-Goals: 不承诺移动端可任意写入用户文件系统目录。

## Decisions
- Decision: M3U8 离线内容使用“离线 HLS 包”保存。
- Rationale: HLS 原生就是播放列表加切片，保留结构最稳定，也便于断点续传和完整性校验。
- Decision: 任务目录使用稳定哈希，例如 `md5(taskId)`，不再使用 Dart `hashCode`。
- Rationale: `hashCode` 不适合作为持久化路径，可能跨进程或版本变化。
- Decision: 每个离线包包含 `manifest.json`。
- Rationale: 下载任务列表、完整性校验、导出、迁移都需要可验证的元数据。
- Decision: 离线播放统一优先通过本地 HTTP 服务访问 `index.m3u8`。
- Rationale: 多平台播放器对本地 M3U8 和相对切片路径支持不同，本地 HTTP 能保持 URL 语义一致。
- Decision: 移动端路径以应用文档目录为默认真实下载目录，导出到文件 App 或分享使用用户主动触发。
- Rationale: iOS/Android 的沙盒和作用域存储不适合直接暴露任意路径写入。
- Decision: MP4 导出 PoC 使用 `ffmpeg_kit_flutter_new_min` 并仅启用无损转封装命令。
- Rationale: `min` 版本体积和授权风险相对较低；`-c copy` 不重编码，速度和画质损耗都更可控。

## Experimental MP4 Export
MP4 导出命令优先使用本地离线包的 `index.m3u8`：

```text
ffmpeg -y -i <package>/index.m3u8 -c copy -bsf:a aac_adtstoasc <output>.mp4
```

约束：
- 仅在 Android、iOS、macOS 暴露实验入口。
- Windows、Linux、Web 不接入 ffmpeg Flutter 插件，继续提供离线包导出。
- 转封装失败时不删除离线包，不改变下载完成状态，只提示“当前源暂不支持导出 MP4”。
- PoC 不做 H.264/H.265/AAC/AC3 等编码转码，不引入 GPL 编码库。

## Offline Package Layout
```text
DBVideo/
  <stable-task-id>/
    manifest.json
    index.m3u8
    segments/
      000000.ts
      000001.ts
```

`manifest.json` 建议字段：`schemaVersion`、`taskId`、`movieName`、`episodeName`、`sourceName`、`originalUrl`、`resolvedUrl`、`createdAt`、`completedAt`、`segmentCount`、`totalBytes`、`status`、`segments`。

## Migration Plan
- 加载旧任务时，如果路径仍指向 `taskId.hashCode/index.m3u8`，先尝试读取旧目录。
- 对完整旧目录生成 `manifest.json`，然后可选择迁移到稳定目录。
- 对缺少 `index.m3u8`、缺少切片或 0 字节切片的旧任务，标记为失败或需重新下载。

## Risks / Trade-offs
- Risk: 旧下载路径迁移可能耗时。
- Mitigation: 首次加载只做轻量校验，实际迁移可在用户打开下载页或播放时渐进执行。
- Risk: 部分复杂 HLS 使用动态 key、fMP4、BYTERANGE。
- Mitigation: MVP 先保证普通 TS HLS；遇到复杂 HLS 时失败并提示“当前源暂不支持离线下载”，不标记完成。
- Risk: 导出整个离线包会占用临时空间。
- Mitigation: 导出前检查任务完整性，并在导出结束后清理临时文件。

## Open Questions
- 离线包导出扩展名使用 `.zip` 还是自定义 `.dbvideo`？建议先用 `.zip`，兼容性最好。
- 是否需要在设置页新增“影视下载目录”入口，还是先放在下载管理页？建议先放下载管理页，后续再移到设置页。
