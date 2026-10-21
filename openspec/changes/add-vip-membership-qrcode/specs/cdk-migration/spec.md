## REMOVED Requirements

### Requirement: CD Key 兑换码功能
**Reason**: 兑换码模式无法形成标准化商业化闭环，被 VIP 会员体系替代。
**Migration**: 所有已兑换 CDK 的用户，上线前通过 SQL 脚本自动获得 7 天 VIP 体验期（vipStatus=true, vipExpireAt=NOW()+7天）。

#### Scenario: 兑换码页面移除
- **WHEN** 用户访问旧版 `/cd-key` 路由
- **THEN** 系统不再注册该路由，用户无法进入兑换码页面

#### Scenario: 兑换码验证逻辑移除
- **WHEN** 系统刷新资源或检查用户状态
- **THEN** 不再执行 cdkey 表查询和兑换码有效性验证

## MODIFIED Requirements

### Requirement: 用户权益判断机制
系统 SHALL 使用统一的 VIP 状态（vipStatus + vipExpireAt）替代旧的 CDK 状态（isCDKUser）来判断用户权益。

#### Scenario: 应用启动时加载 VIP 状态
- **WHEN** 应用启动或用户登录
- **THEN** 系统 MUST 从 Supabase profiles 表读取 vipStatus 和 vipExpireAt 字段，判断 VIP 是否有效（vipStatus=true 且 vipExpireAt > 当前时间）

#### Scenario: 影视源权限过滤
- **WHEN** 系统过滤影视播放源
- **THEN** 使用 isVipUser 替代 isCDKUser 判断是否显示 vipOnly 标记的专属源

#### Scenario: 直播源权限过滤
- **WHEN** 系统获取直播 M3U 地址
- **THEN** 使用 isVipUser 替代 isCDKUser 判断使用 live_m3u 还是 live_m3u_little

#### Scenario: 敏感资源开关显示
- **WHEN** 系统渲染设置页面
- **THEN** 使用 isVipUser 替代 isCDKUser 判断是否显示「显示敏感资源」开关

#### Scenario: 源筛选标签
- **WHEN** 系统渲染影视源筛选列表
- **THEN** flag>=100 的源标签从 "CDK用户" 改为 "VIP专属"
