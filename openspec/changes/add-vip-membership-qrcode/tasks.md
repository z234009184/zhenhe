## 1. 数据库准备

- [ ] 1.1 `profiles` 表新增 `vip_status` (boolean, default false)、`vip_expire_at` (timestamptz, nullable)、`vip_level` (integer, default 0) 字段
- [ ] 1.2 `config` 表新增 `vip_qrcode_wx`（微信收款码图片 URL）、`vip_qrcode_ali`（支付宝收款码图片 URL）、`vip_price_monthly`（月费金额，默认 "19"）配置项
- [ ] 1.3 确认 `profiles` 表支持普通查询刷新 VIP 状态，无需开启 Supabase Realtime
- [ ] 1.4 执行 CDK → VIP 迁移 SQL：所有 `cdkey IS NOT NULL AND cdkey != ''` 的用户设置 `vip_status=true, vip_expire_at=NOW()+INTERVAL '7 days', vip_level=1`
- [ ] 1.5 `resource` 表新增 `vip_only` (boolean, default false) 字段，标记 VIP 专属影视源
- [x] 1.6 新增无参数 `get_my_vip_access()` RPC，只使用 `auth.uid()` 和数据库时间返回当前用户 VIP 决策
- [x] 1.7 为 `resource` 增加兼容旧版的 RLS：普通/匿名只读普通源，有效 VIP 读取全部源
- [x] 1.8 增加 `profiles` VIP 字段保护触发器，保留普通资料 upsert、管理员 RPC 和 service-role 写入
- [x] 1.9 为 `vip_admin_logs` 增加分页索引和 `admin_list_vip_logs()` 管理员查询 RPC，支持用户、邮箱、操作类型及稳定游标筛选

## 2. 数据模型

- [ ] 2.1 `UserProfileEntity` 新增 `vipStatus` (bool)、`vipExpireAt` (DateTime?)、`vipLevel` (int) 字段，标记 `cdkey` 字段为 `@Deprecated`
- [ ] 2.2 `AppSession` 新增 `isVipUser` (RxBool) 状态变量，新增 `isVipValid()` 方法（检查 vipStatus 且未过期）
- [x] 2.3 `VideoSourceEntity` 增加 `vipOnly` JSON 映射，并为普通/会员资源缓存与权限层级提供明确标记

## 3. VIP 权益服务

- [ ] 3.1 创建 `lib/app/services/vip_service.dart`：封装 VIP 状态查询、权益判断、过期检查
- [ ] 3.2 实现 `requireVip()` 守卫方法：非 VIP 用户自动跳转 VIP 页面并提示
- [ ] 3.3 使用登录后、前台恢复、VIP 页面进入和功能鉴权前刷新机制更新 `isVipUser`
- [x] 3.4 新增 `VipAccessDecision` 和无缓存 `validateForSearch()`，3 秒超时并防止旧请求覆盖新状态

## 4. VIP 会员页面

- [ ] 4.1 创建 `lib/app/modules/vip/` 模块（binding + controller + view）
- [ ] 4.2 VIP 主页面：Hero 区（金色渐变 + 动画）、权益对比表、价格展示（¥19/月）、开通按钮
- [ ] 4.3 扫码支付弹窗（`vip_qrcode_sheet.dart`）：展示收款二维码、支付说明（金额、开通时间、客服联系方式）、用户 ID 水印、"我已支付"按钮
- [ ] 4.4 已开通状态展示：VIP 到期时间、续费入口、权益清单
- [x] 4.5 VIP 管理后台增加「开通 / 续费 7 天」「开通 / 续费 3 个月」「减少 7 天」「减少 3 个月」快捷操作，并优化操作区呈现
- [x] 4.6 VIP 管理后台增加用户历史摘要、最近 5 条预览和全局操作记录页，覆盖加载、空态、失败、刷新和分页状态

## 5. 路由与导航

- [ ] 5.1 `app_routes.dart` 新增 `VIP` 路由常量，移除 `CD_KEY` 路由常量
- [ ] 5.2 `app_pages.dart` 注册 `/vip` 路由，移除 `/cd-key` 路由注册
- [ ] 5.3 个人中心 `profile_view.dart`：「资源兑换码」菜单项改为「VIP 会员中心」，跳转 `/vip`

## 6. CD Key 模块清理

- [ ] 6.1 删除 `lib/app/modules/cd_key/` 整个目录
- [ ] 6.2 `app_session.dart`：删除 `updateProfileCdkey()`、`isCDKValid()` 方法；删除 `isCDKUser` 变量
- [ ] 6.3 `profile_controller.dart`：删除 `onJumpCdKey()` 方法，新增 `onJumpVip()` 方法

## 7. 全局 CDK → VIP 迁移

- [ ] 7.1 `app_session.dart:getLiveM3uUrl()`：`isCDKUser` → `isVipUser`
- [ ] 7.2 `search_controller.dart`：`isCDKUser` → `isVipUser`（搜索源范围控制）
- [ ] 7.3 `setting_view.dart`：「显示敏感资源」开关条件 `isCDKUser` → `isVipUser`
- [ ] 7.4 `source_filter_view.dart`：flag>=100 源标签 "CDK用户" → "VIP专属"
- [ ] 7.5 `favorite_service.dart`：`isCDKUser` → `isVipUser`
- [ ] 7.6 `multi_source_controller.dart`：`isCDKUser` → `isVipUser`
- [ ] 7.7 `merged_movie_entity.dart`：CDK 源优先排序 → VIP 源优先排序

## 8. VIP 功能守卫

- [ ] 8.1 音乐模式：`root_controller.toggleMode()` 前增加 `requireVip()` 检查
- [ ] 8.2 工具箱：VIP 专属工具（字幕下载、格式转换、投屏助手等）标记 🔒，点击跳转 VIP 页面
- [ ] 8.3 观影分析：`analytics_view.dart` 入口增加 VIP 检查
- [x] 8.4 资源加载：`fetchDefaultResource()` 中 VIP 用户额外加载 `vip_only=true` 的资源源
- [x] 8.5 正式搜索和失败源重试前强制服务端校验；失败时仅用普通源继续且不使用会员缓存

## 9. VIP UI 样式

- [ ] 9.1 VIP 昵称渐变金色样式（ShaderMask + LinearGradient）
- [ ] 9.2 头像边框 VIP 金色渐变（替代原 CDK 金色）
- [ ] 9.3 VIP 勋章组件（`VipBadge` widget）
- [ ] 9.4 播放器 4K/蓝光画质标识（仅 VIP 显示）
- [ ] 9.5 个人中心顶部卡片：历史 `cdkey` 用户显示主题色「贡献者」标签，点击展示历史打赏与每月额外 7 天 VIP 说明

## 10. 验证

- [ ] 10.1 `flutter analyze` 无新增错误
- [ ] 10.2 测试 VIP 页面正常展示、扫码弹窗正常弹出
- [ ] 10.3 测试免费用户点击 VIP 功能被正确拦截
- [ ] 10.4 测试 Supabase 修改 vipStatus 后客户端通过刷新路径更新
- [ ] 10.5 确认 CD Key 页面和路由完全移除
- [ ] 10.6 确认所有 `isCDKUser` 引用已迁移（grep 搜索验证）
- [ ] 10.7 覆盖 VIP RPC、resource RLS、会员字段写保护的数据库验证矩阵，并验证当前版/上一个正式版兼容
- [x] 10.8 覆盖搜索强校验、超时降级、快速连续搜索、失败源重试和 `vip_only` JSON 往返测试
- [x] 10.9 覆盖 VIP 操作映射、分页摘要、按用户查询、空历史和操作成功但记录刷新失败的 Flutter 测试
- [ ] 10.10 在 Supabase 测试环境验证日志原子性、管理员权限、筛选和同时间戳分页矩阵

## 11. VIP 对外隐藏开关

- [x] 11.1 新增 `config.vip_public_enabled`、更新元数据、管理员读取/写入 RPC 与独立审计迁移，且不修改 `profiles` VIP 字段
- [x] 11.2 在 `VipService` 集中提供对外开放、推广、入口、专属功能和提示决策；未知或失败时默认隐藏非 VIP 内容
- [x] 11.3 在 VIP 管理后台顶部导航栏“历史”左侧新增设置二级页，在其中加入带二次确认的“VIP 对外开放”开关，并在失败时保留原状态
- [x] 11.4 隐藏非 VIP 的首页推广、个人中心入口、音乐模式和影视工具；防御性阻止旧入口跳转与提示
- [x] 11.5 对外隐藏时将已有 VIP 会员中心降为只读，移除价格、续费、付款二维码、支付链接和开通操作
- [x] 11.6 覆盖开关开启、隐藏、失败、管理员更新和已有 VIP 不受影响的定向测试；执行格式、分析与差异检查
- [ ] 11.7 在 Supabase 测试环境执行迁移，验证管理员权限、审计原子性，以及关闭时不修改 `profiles`、搜索 RPC 和资源 RLS
