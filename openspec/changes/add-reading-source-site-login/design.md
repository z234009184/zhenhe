# Design

## Context

`reading_source.dart` 拒绝 `loginUrl` 等字段以及 `webView` 请求选项；`reading_engine.dart` 使用隔离 Dio，但不保留第三方 Cookie。`ReadingSession` 已按 Supabase 用户绑定生命周期。`reading_sources.definition` 是 JSONB，`original_definition` 可保留安全检查后的原定义，现有旧客户端逐条拒绝不兼容源。项目已有 `flutter_inappwebview` 6.2.0-beta.3 和 Headless WebView 使用范式。

## Goals / Non-Goals

**Goals:** 云端规则驱动的网页登录、设备本地站点会话、受限网页加载、起点源禁用导入、设备试用与验收。

**Non-Goals:** 在 Danbo 中收集站点密码、破解验证码/付费章节、执行任意书源 WebView 脚本、修改现有 RLS 或媒体播放。

## Decisions

- 执行定义增加 `authPolicy`；`loginUrl` 只提供入口。`required` 无会话时阻止受保护请求，`optional` 允许匿名请求。只有配置的未登录 URL/正文特征触发重登；普通 403/202 仍归请求异常。旧客户端会拒绝非空 `loginUrl` 及 WebView 选项。
- 站点登录采用 `flutter_inappwebview` 默认 Cookie 存储；用户已接受同设备的 WebView 站点会话可能由不同 Danbo 账号复用。`ReadingSiteSessionService` 只在当前阅读会话内暂存读回的 Cookie，供 Dio 请求使用；新会话从设备 CookieJar 重新读取，不新增第二份持久副本。Danbo 退出时取消阅读请求和活动页面，不主动清空设备级 Cookie。
- 登录页与需要网页渲染的请求复用 `flutter_inappwebview`，但使用专用受限控制器，不复用影视 WebView。登录只允许 HTTPS 与显式允许域名；跳站请求不带 Cookie。网页登录完成后从默认 CookieManager 读取匹配域名 Cookie，供 HTTP 请求使用。用户主动退出站点登录时仅清理该站点 Cookie。
- `ReadingEngine` 接收按用户/书源隔离的 Cookie 提供者，并在每次请求及重定向前校验目标域名。WebView 结果只返回受限大小的 HTML，继续由现有解析 isolate 处理，不将原始页面写入日志或云端。
- 起点源的 `searchUrl` 需要 `webView: true`，目录脚本须人工等价适配；`authPolicy` 先设 `optional`。原定义经敏感字段检查后置于 `original_definition`，执行定义入库时 `enabled=false`。云端读回后，按用户明确要求将其标记为“待验证”并启用供设备测试；真实链路未通过时不认定正式可用。

## Risks / Trade-offs

- [系统 WebView Cookie 存储共享] → 在书源管理界面说明设备级站点登录状态可被同设备的其他 Danbo 账号复用；Danbo 账号切换仍取消旧请求，不将 Cookie 上传 Supabase。
- [WebView CookieManager 的 Android/iOS/macOS 实现差异] → 逐平台构建并在设备上核对登录、读取和退出；Windows/Linux 只保留构建兼容，不开放登录 UI。
- [起点站点返回限流或验证页] → 明确分类；测试失败时停用试用源，不模拟人机验证或将请求失败当登录成功。

## Migration Plan

先发客户端，再将起点源禁用导入并读回复验；按用户要求可带“待验证”标识启用供设备测试。只有目标平台真实链路完成才认定正式可用。回滚先停用云端源；用户可在书源管理中退出站点登录，不动书架、书签和正文缓存。
