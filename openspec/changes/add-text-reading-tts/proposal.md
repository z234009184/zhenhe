# Proposal

## Why

文字书已有系统朗读，但声音较生硬。新增在线云泽连续朗读，支持离开阅读页继续听，保留系统声音手动切换及已有独立听书进度。

## What Changes

- 默认在线 `zh-CN-YunzeNeural`，播放当前段时预合成下一段，章节末预加载下一章首段。
- 保留开始、暂停、继续、跳段、跳章、定时关闭、当前段落提示和账号隔离；后台听书不覆盖视觉进度；前台同书默认随朗读自动翻页或滚动。
- 在线语速与系统语速、声音独立保存；面板展示正文发送说明、缓冲、错误及重试，不自动降级改变声音。
- 复用现有媒体协调器、just_audio 和 flutter_tts。在线覆盖 Android、iOS、macOS、Windows、Linux；Linux 禁用系统朗读。

- 前台文字跟随真实播放进度；在线模式按片段音频时长估算字素位置，系统模式使用可用的文字进度回调。手动翻页或滚动暂停跟随，提供“回到朗读”。

## Capabilities

### New Capabilities

- `text-reading-tts`: 在线和系统语音连续朗读、独立进度、媒体互斥、跨页面控制。

### Modified Capabilities

无。

## Impact

涉及文字阅读控制层、TTS 服务和模型、专属 AudioHandler 与测试。在线接口为 VoiceCraft `/v1/audio/speech`，仅发送正文和语音参数；音频保存在账号隔离临时目录，播放后清理。本次不新增依赖，不改 Supabase、书源规则、平台权限或既有独立有声书功能。
