# Proposal

## Why

贡献者展示及其后台数据已不再需要，移除相关功能以简化个人中心和维护范围。

## What Changes

- 删除个人中心贡献者入口、标识、说明和名单页面及其专用代码。
- **BREAKING** 删除 Supabase `public.contribute` 表及全部记录；先检查依赖并准备备份和回滚方案。
- 保留历史贡献者现有 VIP 权益和 `profiles.cdkey` 历史记录，不改变其他 VIP 逻辑。

## Capabilities

### New Capabilities

- `profile-contributor-removal`: 个人中心不再提供贡献者展示，同时保留已有会员权益。

### Modified Capabilities

无已归档主规格；活动变更 `add-vip-membership-qrcode` 中的贡献者展示要求需协调，避免未来重新引入。

## Impact

涉及 profile、thanks 路由和模型、相关测试及 Supabase 迁移；不修改播放器、依赖和平台工程。旧版本客户端访问该表将失败。
