# Spec Delta

## Purpose

让已登录 Danbo 用户在设备上使用需要站点会话的文字书源；第三方账号与 Cookie 不进入云端，请求不跨站发送 Cookie，并在不支持的平台和旧客户端上明确拒绝。

## ADDED Requirements

### Requirement: 云端规则显式声明站点登录策略
系统 SHALL 从书源执行定义读取 `authPolicy`，取值仅为 `none`、`optional`、`required`；`loginUrl` 与 CookieJar 配置不得单独推断必须登录。

#### Scenario: 可选登录书源
- **WHEN** `authPolicy` 为 `optional` 且用户尚无站点会话
- **THEN** 系统允许尝试免费内容，并提供站点登录入口

#### Scenario: 必需登录书源
- **WHEN** `authPolicy` 为 `required` 且当前用户没有该源的本地会话
- **THEN** 系统先提示打开站点登录页，不发起受保护的解析请求

### Requirement: 站点网页登录与本机会话
系统 SHALL 在客户端的受限 WebView 加载规则声明的 HTTPS 登录页，用户直接与站点交互；Cookie SHALL 只留在设备本机，并且仅发送到匹配站点域名。设备 WebView Cookie 可由同设备的 Danbo 账号复用。

#### Scenario: 登录并重试
- **WHEN** 用户完成站点登录且站点会话已保存
- **THEN** 系统关闭登录页并允许用该会话重试先前的阅读操作

#### Scenario: 账号切换
- **WHEN** Danbo 账号退出或切换
- **THEN** 系统取消旧阅读请求并释放活动 WebView；设备的站点 Cookie 保留，新账号进入该站点时可以继续使用

#### Scenario: 跨站跳转
- **WHEN** 书源请求跳转到未被规则允许的域名
- **THEN** 系统不得转发站点 Cookie 或 Supabase 身份凭据

### Requirement: 明确处理登录与网页依赖失败
系统 SHALL 只依据规则声明的未登录特征提示重新登录；限流、验证码及一般 HTTP 403 不得自动判定为登录失效。`webView: true` 请求只在已验证支持的平台执行。

#### Scenario: 未登录特征命中
- **WHEN** 响应符合当前书源明确配置的未登录特征
- **THEN** 系统提示用户重新登录并保留当前书架与缓存

#### Scenario: 不支持的平台
- **WHEN** 用户在本批未支持的平台使用 WebView 登录书源
- **THEN** 系统明确显示能力不可用，不静默返回空搜索或错误正文

### Requirement: 书源发布必须通过真实链路
系统 SHALL 先以禁用状态导入新适配源并从云端读回执行定义。经用户明确授权，可带“待验证”标识启用供设备测试；只有完成登录、搜索、详情、目录及连续章节验证，才能认定该源正式可用。

#### Scenario: 起点源设备试用
- **WHEN** 用户明确要求启用已读回校验的起点候选源进行设备测试
- **THEN** 云端记录可设为 `enabled=true`，但名称或分组明确标示“待验证”，不计为已通过验收

#### Scenario: 试用链路失败
- **WHEN** 起点源的真实链路或目标平台验证失败
- **THEN** 可停用云端记录，已缓存的书架和正文不被删除
