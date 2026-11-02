## Why

> 注：本变更中「管理员人工开通 / 加减会员时长」部分已被 `add-coin-invite-membership` 取代，会员改为金币兑换获得；`vip_level` 字段已删除。


蛋蛋不语目前仅有基于兑换码（CD Key）的简易权限系统，用户通过公众号获取兑换码后输入激活「贡献者」身份。该模式无法形成商业化收入闭环——兑换码不可控、权益不清晰、无标准化付费流程。项目尚未上架应用商店，无法接入 Apple IAP 或微信支付 SDK，需要一种轻量级的半自动化 VIP 会员方案来验证商业模型。

## What Changes

- **REMOVED** 删除资源兑换码完整功能：移除 CD Key 页面、CD Key 路由、兑换码验证逻辑、profiles 表 cdkey 字段
- **ADDED** VIP 会员体系：VIP 页面（权益展示 + 扫码支付引导）、VIP 会员服务、VIP 状态管理
- **ADDED** 扫码支付流程：展示微信/支付宝收款二维码 → 用户支付 → 管理员人工后台开通 → VIP 生效
- **ADDED** VIP 权益功能：音乐模式（VIP 专属）、4K/蓝光专属影视源、资源实时更新、TV 版下载、观影分析、VIP 专属昵称颜色、完整版工具箱
- **ADDED** VIP 服务端授权：搜索前通过无缓存 RPC 校验当前登录用户，`resource` 表使用 RLS 决定会员源可见性，避免客户端内存状态成为授权依据
- **ADDED** VIP 字段写保护：普通客户端不能修改 `profiles.vip_status`、`vip_expire_at`、`vip_level`，现有资料编辑和管理员 RPC 保持兼容
- **ADDED** VIP 操作记录：复用 `vip_admin_logs` 审计开通、续费、扣减和取消操作，支持按用户与全局分页追溯
- **ADDED** VIP 对外开放开关：管理员可在现有 VIP 管理后台隐藏非会员侧的 VIP 推广、入口、专属功能与开通引导，且不影响已有 VIP 权益或人工加时
- **MODIFIED** 全局状态：`isCDKUser` → `isVipUser`，CDK 相关判断全部迁移为 VIP 判断
- **ADDED** CDK 用户过渡：已兑换用户自动获得 7 天 VIP 体验期

## Impact

- Affected specs: `vip-membership`（新增）、`cdk-migration`（新增）、`app-routing`（修改）
- Affected code: `lib/app_session.dart`、`lib/app/data/video_source_entity.dart`、`lib/app/data/user_profile_entity.dart`、`lib/app/modules/cd_key/`（删除）、`lib/app/modules/vip/`（新增）、`lib/app/modules/vip_admin/`、`lib/app/modules/profile/views/profile_view.dart`、`lib/app/modules/root/controllers/root_controller.dart`、`lib/app/modules/tool/controllers/tool_controller.dart`、`lib/app/modules/search/controllers/search_controller.dart`、`lib/app/modules/setting/views/setting_view.dart`、`lib/app/modules/setting/views/source_filter_view.dart`、`lib/app/services/vip_service.dart`、`lib/app/services/favorite_service.dart`、`lib/app/modules/video_detail/controllers/multi_source_controller.dart`、`lib/app/routes/app_routes.dart`、`lib/app/routes/app_pages.dart`、`scripts/vip_migration.sql`、`scripts/vip_admin_rpc.sql`、Supabase `profiles`/`resource`/`vip_admin_logs` 表
- Security: 收款二维码 URL 存储在 Supabase `config` 表，管理员定期更换；VIP 页面添加用户 ID 水印防截图传播；会员资源授权由 Supabase RPC/RLS 和数据库写保护完成，客户端 `isVipUser` 仅用于展示和本地编排
- Breaking: **BREAKING** 移除 `/cd-key` 路由和 CD Key 兑换功能；**BREAKING** `UserProfileEntity` 移除 `cdkey` 字段，新增 `vipStatus`/`vipExpireAt`/`vipLevel` 字段
