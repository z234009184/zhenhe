# Proposal

## Why

当前客户端分享仅提示好友手工填写邀请码，好友需要先安装 App 再注册，容易遗漏邀请关系。把分享链接、网页注册、注册时绑定邀请人和官网下载串联起来，让好友先完成账号与邀请关联，再使用同一账号登录 App。

## What Changes

- 在现有官网增加 `https://zhenhewenyin.top/invite/?code=<邀请码>` 注册页，自动读取、规范化并校验邀请码，使用邮箱与密码注册。
- 复用 Supabase 注册元数据与线上已有的邀请触发器，注册后核对后端绑定状态；区分注册成功、等待邮箱验证、关联待确认和关联失败。
- 成功页引导到 `https://zhenhewenyin.top/#download`，提示下载后使用刚注册的邮箱和密码登录，不需要再次填写邀请码。
- 客户端邀请页新增复制邀请链接，将分享内容更新为带邀请码的官网链接；保留复制邀请码、现有注册输入框、奖励规则和邀请记录。
- 使用已有官网目录与发布脚本部署，补齐新增页面的打包、备份、线上验证与回滚步骤。
- 不调整首充奖励计算、金币账目、旧用户关系、审核能力开关、认证配置或 RLS；不发布 App 安装包，不增加 Flutter Web 平台，不提供注册后补绑接口。

## Capabilities

### New Capabilities

- `web-invite-registration`：客户端邀请链接、官网注册时自动关联、可信结果反馈与安装引导。

### Modified Capabilities

无已归档主规格需要修改（`openspec list --specs` 当前为空）。本变更扩展活动变更 `add-coin-invite-membership` 中的 `invite-referral` 使用渠道，保持“仅注册时绑定、不可补绑、无效码不改变现有后端注册契约”的要求；不重复定义奖励与钱包规则。

## Impact

- 客户端：`lib/app/modules/invite/`、`lib/app/utils/app_constants.dart`、邀请链接纯逻辑与相关测试；复用 `CoinService`，沿用路由与能力门禁。
- 网页：现有未提交的 `website/` 是需保留的基线，计划新增 `dist/invite/`、注册逻辑及测试，扩展 `deploy/publish.sh`、更新 `README.md`。
- 后端：复用 `auth.signUp`、`check_invite_code`、`get_my_wallet` 与 `handle_new_user_invite`；默认没有数据库迁移、权限或 Auth 配置变更。真实 schema 与接口已只读核对。
- 部署：仅 `zhenhe-server` 的 `/www/wwwroot/zhenhewenyin.top`；使用现有 HTTPS 域名和证书，不改其他站点。
- 持久化：沿用既有账号、资料与邀请关系；网页密码和会话不写浏览器持久存储。
- 依赖与平台：Flutter 依赖、原生工程、播放器不变；网页优先原生 HTML/CSS/JS 与现有 Supabase HTTP 接口，避免新增运行服务。
- 验收范围：网页真实注册、后端关系核对、邀请方列表与被邀请方 App 登录；各客户端平台的分享面板和安装验收单独记录。

## Approval Boundary

当前仅完成提案与只读核查。依照根目录 `AGENTS.md`，提案批准后再进入实现、真实注册验收和官网部署。测试账号的精确目标、数据清理及任何意外需要的认证/权限变更必须在执行前明确，不自动扩大授权。
