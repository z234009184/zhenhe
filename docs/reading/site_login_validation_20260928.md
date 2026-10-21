# 阅读书源网页登录阶段记录（2026-09-28）

## 已接通的基础

- 执行定义显式使用 `authPolicy: none | optional | required`，并校验 HTTPS 登录地址、CookieJar、允许域名和未登录响应特征；`loginUrl` 本身不代表必须登录。
- 可见 WebView 使用设备默认 Cookie 存储，同设备的 Danbo 账号可能共用站点登录态。Cookie 仅留在本机；Dio 请求从设备存储读取并只在当前阅读会话中暂存，只向规则允许的 HTTPS 域名附加。退出或切换 Danbo 账号会取消原阅读请求并释放活动网页加载，不清空设备的站点 Cookie。
- 书源管理新增站点登录、重登和退出操作；`required` 且无会话的来源在搜索、详情或正文中提示登录，完成后重试。仅有明确配置的未登录特征时才判定会话失效。可取消的 Headless WebView 加载动态 HTML，等待规则指定的选择器后交给现有解析层。

## 起点候选和云端状态

- 原始来源：[源仓库 7036](https://www.yckceo.com/yuedu/shuyuan/content/id/7036.html)，2026-09-28 获取。原规则的搜索要求 WebView，目录包含脚本。
- 手工适配候选：`docs/reading/sources/qidian_disabled.json`。登录页改为 `https://passport.qidian.com/`，允许域名增加登录页中实际引用的起点／阅文登录主机；搜索与目录增加动态内容等待选择器。目录规则去掉了原脚本中的分卷及 VIP 标记处理，因此尚未确认目录完整性。
- `public.reading_sources` 记录 `06a50dba-f695-497a-b1e1-cc4e86d64bd2`，`source_url=https://www.qidian.com`，`authPolicy=optional`，`original_definition` 仍保留。候选执行定义先以禁用状态更新至版本 3，并从数据库读回确认与本地文件一致；随后按用户明确要求开启设备测试，**enabled=true、版本 4**，已再次从数据库读回确认。名称和分组仍标明“待验证”；没有修改 RLS 或其他书源。
- 本机对起点首页和搜索均收到 HTTP 202、209 字节的占位响应；`passport.qidian.com` 登录页可访问。没有站点账号的设备登录验证，也没有通过搜索、详情、目录、连续三章。当前启用仅供真实设备测试，**不代表阅读链路验收通过**，且所有已登录用户同步书源后都可能看到它。

## 平台阻塞与下一步

用户确认本阶段不要求隔离 WebView 站点会话，因此采用插件默认 Cookie 存储，不启用无痕模式。仍需在 Android、iOS、macOS 实机验证登录后 Cookie 读取、Headless WebView 与 Dio 的连续请求、返回关闭和站点退出；编译或 Widget 测试不能代替这些检查。

按计划在 Android、iOS、macOS 实机验证两个关键词、两本书、连续三章和登录退出／重登，再决定是否将该源视为正式可用。Windows/Linux 保持能力不可用。若测试失败，优先将这条云端记录重新设为 `enabled=false`，保留书架和缓存；如需恢复本次定义更新，可将 `loginUrl` 改回 `https://www.qidian.com/`、`authHosts` 改回 `book.qidian.com` 与 `read.qidian.com`，移除 `searchUrl` 和 `requestToc` 的 `waitSelector`。

## 工程验证

- 目标 Dart 分析：0 问题；本轮相关书源、会话与 Widget 测试合计 49 项通过，包含设备 Cookie 恢复、旧快照失效、需要登录时的搜索入口。上一轮全仓库测试 475 项通过，本轮未重跑全量。
- 全仓库分析：0 ERROR，350 条 info/warning，目标阅读文件没有诊断；OpenSpec 严格校验与 `git diff --check` 通过。
- 本轮移除未使用的安全存储依赖及其 iOS Keychain entitlement 后，Android Debug APK、iOS Debug 无签名和 macOS Debug 构建通过。iOS 无签名构建不代表真机可运行。
- Android/iOS/macOS 的网页登录、Cookie 隔离、网页加载、真实阅读链路均未进行设备验收；Windows/Linux CI 未运行。
