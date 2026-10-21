## ADDED Requirements

### Requirement: VIP 会员中心路由
系统 SHALL 注册 `/vip` 路由，提供 VIP 会员中心页面访问入口。

#### Scenario: 用户访问 VIP 页面
- **WHEN** 用户通过个人中心「VIP 会员中心」或功能拦截跳转访问 `/vip`
- **THEN** 系统 MUST 显示 VIP 会员中心完整页面（权益展示 + 支付引导 + 状态展示）

#### Scenario: VIP 页面返回
- **WHEN** 用户在 VIP 页面点击返回按钮
- **THEN** 系统 MUST 返回到上一页面

#### Scenario: 对外隐藏时非 VIP 访问 VIP 页面
- **WHEN** `vip_public_enabled=false` 且非 VIP 用户通过旧路由、深链或历史页面访问 `/vip`
- **THEN** 系统 MUST 静默返回上一页面或首页
- **AND** 系统 MUST NOT 展示 VIP 页面、开通文案、Toast 或跳转提示

### Requirement: VIP 管理操作记录路由
系统 SHALL 注册 `/vip-admin/history` 隐藏路由，并复用 VIP 管理员权限校验。

#### Scenario: 管理员查看全局或指定用户记录
- **WHEN** 已授权管理员从 VIP 管理后台打开操作记录
- **THEN** 系统 MUST 展示全局最近记录，或根据传入的目标用户 ID 展示该用户全部记录

#### Scenario: 普通用户直接访问记录路由
- **WHEN** 未授权用户尝试直接访问 `/vip-admin/history`
- **THEN** 系统 MUST 拒绝访问并返回上一页面

### Requirement: VIP 管理设置路由
系统 SHALL 注册 `/vip-admin/settings` 二级设置路由，并复用 VIP 管理员权限校验。

#### Scenario: 管理员从后台进入设置
- **WHEN** 已授权管理员在 VIP 管理后台顶部导航栏点击位于“历史”左侧的设置按钮
- **THEN** 系统 MUST 打开 VIP 管理设置页
- **AND** VIP 对外开放开关 MUST 仅在该设置页展示

#### Scenario: 普通用户直接访问设置路由
- **WHEN** 未授权用户尝试直接访问 `/vip-admin/settings`
- **THEN** 系统 MUST 拒绝访问并返回上一页面

## REMOVED Requirements

### Requirement: CD Key 兑换路由
**Reason**: CD Key 功能被 VIP 会员体系替代，兑换码页面不再需要。
**Migration**: `/cd-key` 路由移除，原入口改为 `/vip`。

#### Scenario: 旧路由失效
- **WHEN** 代码中引用 `Routes.CD_KEY` 或跳转 `/cd-key`
- **THEN** 编译报错，提示路由不存在（确保静态检查捕获所有残留引用）

## MODIFIED Requirements

### Requirement: 个人中心菜单导航
系统 SHALL 在个人中心菜单中以「VIP 会员中心」替代「资源兑换码」入口。

#### Scenario: 用户点击 VIP 菜单
- **WHEN** 用户在个人中心点击「VIP 会员中心」菜单项
- **THEN** 系统 MUST 跳转到 `/vip` 路由

#### Scenario: 非审核模式下菜单展示
- **WHEN** 应用处于非审核模式（isReviewing=false）
- **THEN** 个人中心菜单 MUST 包含「VIP 会员中心」菜单项，不再包含「资源兑换码」菜单项
