## Context

蛋蛋不语是一个 Flutter + GetX + Supabase 的影视播放应用，尚未上架应用商店。当前仅有基于兑换码的简易权限系统，缺少标准化付费流程。由于项目未上线，无法接入 Apple IAP 或微信支付 SDK，第一版采用「扫码支付 + 人工后台开通」的半自动模式验证商业模型。

## Goals / Non-Goals

- Goals:
  - 删除 CD Key 兑换码功能，简化产品架构
  - 实现 VIP 会员页面（权益展示 + 扫码支付引导）
  - 实现隐藏 VIP 管理后台，通过受保护 RPC 调整会员状态并追溯操作记录
  - VIP 功能守卫：音乐模式、4K 源、VIP 工具箱对免费用户拦截
  - CDK 用户 7 天 VIP 过渡
  - 客户端通过刷新机制感知 VIP 状态变更
  - 搜索会员资源前由服务端确认真实 VIP 权限，客户端内存状态不作为授权依据
  - 保持当前版和上一个正式版的真实 VIP、普通搜索和资料编辑流程兼容
- Non-Goals:
  - 不做爱发电（已有独立提案 `add-membership-payment`）
  - 不做自动化支付回调（无第三方支付 SDK）
  - 不做自动续费
  - 不做多档位套餐（首版仅 ¥19/月）
  - 不做退款流程
  - 不做通用运营管理平台、支付订单后台或多角色权限系统
  - 不把第三方影视源搜索或播放代理到自有后端；已泄露的外部源 URL 不在本阶段防护范围内

## Decisions

- Decision: 第一版采用二维码收款 + Supabase 人工开通模式
  - Alternatives considered: 爱发电（已在独立提案中，但需要外部平台和 Edge Functions，复杂度远超当前阶段需求）；微信 Native 支付（需要认证服务号/商户号，前置条件不满足）
- Decision: VIP 状态只由 Supabase `profiles` 表字段决定，客户端不做本地 VIP 状态持久化
  - Alternatives considered: 使用 GetStorage 缓存 VIP 状态。该方案容易被篡改，且与服务端不同步。
- Decision: 使用刷新式 VIP 状态同步，不启用 `profiles` 常驻 Realtime 订阅
  - Alternatives considered: Supabase Realtime。常驻 WebSocket 会增加客户端和服务端连接成本，启动超时还会影响稳定性。
- Decision: 搜索和失败源重试前调用无参数 `get_my_vip_access()` RPC
  - RPC 只使用 `auth.uid()` 和数据库 `now()` 判断权限，不接收客户端用户 ID，不使用客户端 60 秒状态缓存。
- Decision: `resource` 表使用兼容旧版的 RLS 作为会员源授权边界
  - 普通用户和匿名访问只能读取 `vip_only IS NOT TRUE` 的源；有效 VIP 登录用户可以读取全部源。旧版客户端继续查询同一张表，不需要升级即可获得正确结果。
- Decision: 普通客户端不能写 VIP 字段，但继续允许现有资料 upsert
  - 使用触发器在普通用户插入时强制 VIP 默认值、更新时恢复原 VIP 字段；管理员 RPC 和 service-role 保留写权限，避免简单撤销整表 UPDATE 破坏昵称和头像编辑。
- Decision: 服务端 VIP 校验不可用时，本次搜索按普通权限继续
  - 不覆盖个人中心最近一次成功的 VIP 展示状态，不阻断普通源搜索，也不使用会员缓存。
- Decision: VIP 开通记录复用 `vip_admin_logs`，不建立第二套业务记录
  - 增加时长、扣减和取消 RPC 在更新 `profiles` 的同一事务中写日志；查询接口使用 `created_at + id` 稳定游标，并以 `target_user_id` 保持用户改邮箱后的历史连续性。
- Decision: 历史记录只表达可追溯事实
  - 没有日志时显示「暂无可追溯开通记录」，不把当前 VIP 状态推断为一次虚构的历史开通，也不自动补录直接修改 Supabase 表格产生的旧操作。
- Decision: CDK 迁移使用一次性 SQL 脚本，上线前在 Supabase 执行
  - Alternatives considered: 在 App 代码中运行时迁移。增加客户端复杂度和出错风险。
- Decision: VIP 对外开放与 VIP 权益有效性分离
  - `config.vip_public_enabled` 仅控制非 VIP 用户是否看到 VIP 推广、入口、专属功能与开通引导；`profiles.vip_status`、`vip_expire_at`、搜索 RPC 和资源 RLS 不读取该开关。
  - 开关查询失败时，非 VIP 按隐藏处理，已有 VIP 继续使用已确认的权益。管理员通过管理后台顶部导航栏“历史”左侧的设置二级页调用受保护 RPC 更新开关，并在独立审计表记录状态变更。

## Risks / Trade-offs

- 人工开通延迟 → 在 VIP 页面明确告知开通时间（每天 10:00/16:00/22:00），降低用户焦虑
- 收款码被恶意传播 → 添加用户 ID 半透明水印；要求支付备注填写用户 ID；管理员定期更换二维码
- 用户支付后忘记录入 → 在 Supabase 新建 `payment_orders` 表记录支付截图，方便追溯
- 到期无提醒 → Phase 2 通过 App 内通知 + 公众号模板消息提醒续费
- 旧 CDK 字段残留 → 确保所有 `isCDKUser` 引用全部迁移到 `isVipUser`，`cdkey` 字段标记废弃但不立即删除
- Supabase 临时不可用 → 当前搜索降级普通源并显示非阻断提示，保持搜索主流程可用
- 旧版兼容风险 → 先部署幂等 RPC/RLS/触发器，使用当前版和上一个正式版的 VIP/普通账号验收后再发布新客户端
- 客户端曾经获取过会员源 URL → RLS 只能阻止未授权用户继续从 Supabase 获取会员源，无法撤回已提取的第三方 URL；彻底防护需后端代理，留待独立变更
- 旧 VIP 操作可能未经过管理员 RPC → 页面明确区分当前状态与可追溯日志，不声称无日志用户从未开通过

## Migration Plan

1. 数据库迁移（上线前）：
   - `profiles` 表新增 `vip_status` (boolean)、`vip_expire_at` (timestamptz)、`vip_level` (int) 字段
   - 执行 CDK → VIP 迁移 SQL：所有 cdkey 不为空的用户设置 vipStatus=true, vipExpireAt=NOW()+7天
   - `profiles` 表保留 cdkey 字段但不再写入（标记废弃，Phase 2 删除）
   - `config` 表新增 `vip_qrcode_wx`、`vip_qrcode_ali`、`vip_price_monthly` 配置项
   - 部署无参数 `get_my_vip_access()` RPC、`resource` 兼容 RLS 和 `profiles` VIP 字段保护触发器
   - 部署 `vip_admin_logs` 索引和管理员分页查询 RPC；查询函数仅授权 `authenticated`，内部再次校验 `admin_users`
   - 在启用 RLS 前审计并保留线上已有策略；普通源对匿名和登录用户可见，有效 VIP 对全部资源可见
2. 客户端部署：
   - 新增 `vip` 模块 + 路由
   - 删除 `cd_key` 模块 + 路由
   - 全局替换 `isCDKUser` → `isVipUser`
   - 各功能点增加 VIP 校验守卫
   - 登录后、前台恢复、VIP 页面进入和功能鉴权前刷新 VIP 状态
   - 每次正式搜索及失败源重试前执行强制服务端校验；失败时降级普通源
   - VIP 管理后台查询用户时同步加载该用户历史，并提供全局最近操作记录页
3. 验证和发布：
   - 数据库先上线，使用当前版和上一个正式版分别验证 VIP、普通用户、资料编辑和管理员调整
   - 客户端验证通过后再发布；不采用强制升级
4. 回滚方案：保留 `profiles.cdkey` 字段和 VIP 列；可单独移除新增 RLS/触发器/RPC，客户端继续按普通源降级，不删除用户数据

## Open Questions

- 是否需要增加季度/年度套餐？（建议 Phase 2，先验证月费模型）
- 是否需要支付截图上传功能？（建议添加 `payment_orders` 表 + 截图 URL 字段）
- 管理员每日三次开通是否足够？（运营后根据用户反馈调整频次）
