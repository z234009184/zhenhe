# Proposal

## Why

部分 Legado 书源依赖站点 Cookie 和 WebView 加载。当前阅读引擎拒绝登录字段与 `webView` 请求选项，用户即使有站点账号也无法在 Danbo 使用这些书源。

## What Changes

- 由云端执行定义明确声明书源登录策略，客户端提供站点网页登录、重登和退出入口。
- 使用设备 WebView 的站点 Cookie 保持登录；阅读请求只向匹配站点发送 Cookie。账号切换仍取消旧阅读请求，但不清除设备 WebView 的站点登录态。
- 支持受限的 `webView: true` 网页加载；将起点源适配后以禁用状态导入并读回。按用户要求，可标记“待验证”后启用供设备测试；真实链路通过后才认定正式可用。
- 登录、验证码及付费权限由站点决定，不绕过门禁，也不在 Supabase 保存站点凭据。

## Capabilities

### New Capabilities

- `reading-source-site-login`: 云端书源驱动的站点网页登录、Cookie 回传与鉴权提示。

### Modified Capabilities

无。

## Impact

影响阅读书源模型、请求引擎、阅读会话、书源管理 UI 与 Android/iOS/macOS WebView。复用已有网页插件的设备 Cookie 存储，不新增安全存储依赖；沿用 `reading_sources` 现有 JSONB 字段与 RLS，不修改媒体播放器或现有业务表。
