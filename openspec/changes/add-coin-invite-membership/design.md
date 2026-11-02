# Design

## Context

见 proposal.md - Why。现状（以 `database/migrations/000_baseline.sql` 与代码为准）：

- 会员状态存放在 `public.profiles.vip_status / vip_expire_at / vip_level`，`protect_profile_vip_fields_trigger`（BEFORE INSERT OR UPDATE）在非管理员写入时把这些字段改回旧值；`can_manage_vip_fields()` 决定谁能写。
- 会员判定：`get_my_vip_access()`、`is_current_user_vip()` 只看 `vip_status` 与 `vip_expire_at > now()`；`resource` 表 RLS 依赖后者决定会员源可见性。客户端 `VipService`（`lib/app/services/vip_service.dart`）缓存状态并通过 `requireVip` 引导开通。
- 管理员身份：`public.admin_users` + `is_vip_admin()`（已有 1 名 owner）。旧管理函数 `admin_extend_* / admin_reduce_* / admin_cancel_* / admin_get_vip_user_by_email / admin_list_vip_logs` 由 `lib/app/modules/vip_admin/controllers/vip_admin_controller.dart` 调用，日志写 `vip_admin_logs`。
- 收款码与开关：`config.vip_qrcode_*`、`VipService.refreshVipPublicAccess()` 读取的 VIP 对外开放开关及其管理函数。
- 资料行由客户端在注册 / 登录后 `profiles.upsert` 创建（`lib/app_session.dart`），注册时刻不一定已有资料行。
- 新库仅 1 个用户，无存量会员与金币数据。

## Goals / Non-Goals

**Goals:**
- 所有余额、首充、奖励、兑换在数据库事务内原子完成，客户端无法篡改。
- 每笔余额变动都有流水，可对账；配置变更不影响历史记录（快照）。
- 新旧切换分两步：先新增（002），验证后再删除旧物（003），任何一步都可回滚。

**Non-Goals:**
- 不做支付回调与自动到账、不做多级分销、不做金币提现 / 转赠 / 过期、不引入 Edge Functions、不改播放器与本地持久化。

## Decisions

### D1 业务逻辑放在 PostgreSQL SECURITY DEFINER 函数（而非 Edge Functions / 客户端）
与现有会员授权方式一致，事务与行锁天然可用，部署面最小。备选 Edge Functions 需新增部署与密钥管理，且事务需自行保证；客户端写表无法防篡改，否决。所有函数 `SET search_path TO 'public','auth','pg_temp'`，`REVOKE ALL ... FROM PUBLIC` 后按角色 `GRANT EXECUTE`。

### D2 数据模型（迁移 002）
- `profiles` 新增 `invite_code text UNIQUE`、`coin_balance bigint NOT NULL DEFAULT 0 CHECK (coin_balance >= 0)`。
- `invite_bindings(invitee_id uuid PK → auth.users, inviter_id uuid NOT NULL → auth.users, created_at)`，`CHECK (invitee_id <> inviter_id)`。用 `auth.users` 而不是 `profiles` 做外键，因为绑定发生时资料行可能尚未创建。
- `coin_packages(id, name, price_cents int >0, coins int >0, enabled bool, sort int, created_at, updated_at)`。
- `vip_plans(id, name, days int >0, coin_cost int >0, enabled, sort, ...)`。
- `membership_settings(id smallint PK CHECK (id = 1), invite_reward_rate numeric(5,4) CHECK 0..1, invite_reward_cap int CHECK >= 0, updated_at)`，单行。
- `recharge_orders(id, user_id, package_id, package_name, price_cents, coins, is_first bool, operator_id, note, created_at)`。
- `invite_rewards(id, inviter_id, invitee_id UNIQUE, recharge_order_id, rate, coins, created_at)`。
- `vip_exchanges(id, user_id, plan_id, plan_name, days, coin_cost, old_expire_at, new_expire_at, created_at)`。
- `coin_ledger(id, user_id, delta bigint <>0, balance_after bigint >=0, kind text CHECK IN ('recharge','invite_reward','vip_exchange','admin_adjust'), ref_id uuid, note, operator_id, created_at)`，索引 `(user_id, created_at DESC)`。
- 种子：充值套餐 10 元 / 100、30 元 / 330、68 元 / 800；会员套餐 7 天 / 50、30 天 / 150、90 天 / 400、365 天 / 1400；奖励比例 0.2、上限 500（占位值，后台可改）。

### D3 邀请码生成与资料补建
- 字母表 `ABCDEFGHJKMNPQRSTUVWXYZ23456789`（去掉 0/O/1/I/L），6 位随机，冲突重试。
- `profiles` BEFORE INSERT 触发器在 `invite_code` 为空时生成；迁移内为现有资料行回填。
- 内部函数 `_ensure_profile(uid)`：资料行不存在时以默认值插入（只含 `id`、`email`，触发器生成邀请码），供 `get_my_wallet`、`admin_recharge`、`exchange_vip` 先调用，避免「已注册但尚未写资料」时失败。

### D4 注册时绑定邀请（auth.users 触发器）
- 客户端 `auth.signUp(..., data: {'invite_code': code})` 把邀请码放入 `raw_user_meta_data`。
- `auth.users` AFTER INSERT 触发器 `handle_new_user_invite()`：读取 `invite_code`，按 `upper(trim())` 查 `profiles.invite_code` 得到邀请人，邀请人存在且不是自己时插入 `invite_bindings`；任何异常都被捕获并忽略，保证不影响注册。
- 不提供任何事后绑定 / 修改接口，满足「只能注册时填」。
- 备选「注册后客户端调用 bind RPC + 时间窗口」可被重放或绕过，否决。
- `check_invite_code(code) RETURNS boolean` 授权给 `anon` 与 `authenticated`，只返回真假。为防暴力枚举，6 位 31 进制约 8.9 亿组合，且结果不泄露身份，接受此风险。

### D5 余额变动的单一入口与锁顺序
- 内部函数 `_apply_coin_delta(uid, delta, kind, ref_id, note, operator)`：`SELECT ... FOR UPDATE` 锁定该用户资料行，校验 `coin_balance + delta >= 0`，更新余额并写流水，返回新余额。所有余额变动只走它。
- 字段保护：`protect_profile_vip_fields` 扩展为同时保护 `coin_balance` 与 `invite_code`（非特权写入时恢复旧值 / 插入时归零与交由生成）。内部函数通过事务级标记 `set_config('zhenhe.allow_wallet_write','on',true)` 放行，标记仅在当前事务有效；`can_manage_vip_fields()` 不再作为余额写入通道。
- `admin_recharge` 需同时锁被邀请人与邀请人：按 `uuid` 升序加锁，避免两个并发入账互相等待造成死锁。

### D6 首充判定与奖励
- 在锁住被邀请人资料行后，`is_first := NOT EXISTS (SELECT 1 FROM recharge_orders WHERE user_id = uid)`；因为同一用户的入账已被串行化，判定准确。
- 奖励 `floor(coins * rate)` 再与上限取最小值；结果为 0 时不写奖励流水，但仍写 `invite_rewards`（coins = 0）以标记已发放，防止后续再触发。`invite_rewards.invitee_id UNIQUE` 作为最后一道防线。
- 管理员调整写 `kind = 'admin_adjust'`，不写 `recharge_orders`，因此不影响首充。

### D7 兑换会员
- `exchange_vip(plan_id)`：锁资料行，读启用套餐，`_apply_coin_delta(-cost)`；`base := GREATEST(COALESCE(vip_expire_at, now()), now())`，`new_expire := base + days`；写 `vip_status = true`、`vip_expire_at`，写 `vip_exchanges` 与流水，返回新余额与到期时间。
- 会员判定函数不变，`resource` RLS 不变。

### D8 读取接口与 RLS
- 新表全部开启 RLS：`coin_packages`、`vip_plans` 对 `authenticated` 仅 SELECT `enabled = true`，管理员全权；`membership_settings` 对 `authenticated` SELECT，管理员 UPDATE；`recharge_orders`、`invite_rewards`、`vip_exchanges`、`coin_ledger`、`invite_bindings` 不开放直接访问，只通过函数读取。
- 用户函数：`get_my_wallet()`、`list_my_coin_ledger(p_before timestamptz, p_limit int)`、`list_my_invitees(p_limit, p_offset)`（邮箱打码 `left(local,1)||'***@'||domain`）。
- 管理函数：`admin_recharge`、`admin_adjust_coins`、`admin_get_user_wallet`、`admin_list_ledger`；套餐与参数管理直接走表 RLS（管理员）。

### D9 客户端
- 新增 `lib/app/services/coin_service.dart`（GetX Service，`Get.put(permanent)` 于 `AppSession.initService()` 中 VipService 之后）：持有 `Rx<CoinWallet?>`，提供 `refresh()`、`exchangeVip(planId)`、`loadPackages()`、`loadPlans()`、`loadLedger()`、`loadInvitees()`；兑换成功后调用 `VipService` 刷新会员状态。登录态变化时清空 / 刷新。
- 新增数据模型 `lib/app/data/coin/`（钱包、套餐、会员套餐、流水、邀请记录、设置），手写 `fromJson` 并用往返测试锁定，不改 `lib/generated/json/**` 之外的生成机制；删除旧字段时最小修改对应生成文件并以测试覆盖。
- 页面：`vip` 模块改造为金币中心（路由沿用 `Routes.VIP`），新增 `coin_ledger`、`invite` 模块与路由；`vip_admin` 模块重构；注册页新增邀请码输入。全部使用 `Zh` 组件，遵守 `test/support_style_source.dart` 的样式检查。

## Risks / Trade-offs

- [auth.users 触发器异常阻断注册] → 函数体整体 `EXCEPTION WHEN others THEN RETURN NEW`，并在测试中覆盖无效码、自邀、重复插入。
- [资料行缺失导致邀请码 / 入账失败] → `_ensure_profile` 在所有入口先行补建；`list_my_invitees` 与管理查询使用 LEFT JOIN。
- [事务级放行标记被滥用] → 标记只在 SECURITY DEFINER 内部函数中设置；PostgREST 每个请求是独立事务，且只暴露 `public` schema 中显式授权的函数，客户端无法先调用 `set_config` 再写表；测试覆盖客户端直接 upsert 余额被恢复。
- [占位价格误上线] → 迁移完成后在管理后台确认套餐与比例；提案验收清单包含此项。
- [删除旧会员接口后旧版本客户端调用失败] → 自行分发且仅 1 名用户，003 与新客户端同时上线；保留回滚脚本。

## Migration Plan

1. `002_coin_invite_membership.sql`（仅新增）：在服务器以 `BEGIN; \i 002; <验收 SQL>; ROLLBACK;` 试跑，确认后正式执行；回滚为同文件末尾注释的 DROP 语句（新表、新函数、新列、新触发器）。
2. 客户端按任务逐步接入新接口，旧管理页暂时保留直至新后台可用。
3. 验证完整链路后执行 `003_remove_legacy_vip.sql`：删除旧管理函数、`vip_admin_logs`、`profiles.cdkey / vip_level`、`config.vip_price_monthly / vip_pay_type`，并更新 `protect_profile_vip_fields` 去掉 `vip_level`。执行前用 `pg_dump --schema-only` 备份结构，回滚依据为 `000_baseline.sql` 中的原定义。
4. 每次数据库变更执行前向用户确认，执行后核对真实库结果。

## Open Questions

- 充值套餐、会员套餐与奖励比例的最终数值：迁移写入占位值，上线前由用户在管理后台调整，不影响规范与任务拆分。
