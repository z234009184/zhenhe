# Proposal

## Why

现有会员体系是「用户扫码付款 → 管理员按固定档位手动加减会员时长」，没有可沉淀的账户价值，也没有拉新机制，管理员每笔都要直接改会员时长且只有 11 个写死档位。需要改为「金币（虚拟币）+ 邀请奖励 + 金币兑换会员」的闭环，并让价格、奖励比例等参数可配置，同时清理旧体系的冗余接口与字段。

## What Changes

- **ADDED** 金币钱包：每个用户有金币余额与完整流水；余额只能由服务端事务修改，客户端不可篡改。
- **ADDED** 充值套餐：后台可配置的充值套餐（价格、金币数、启用、排序）；用户扫码付款后，管理员按套餐为用户入账并生成充值记录。
- **ADDED** 管理员金币调整：管理员可加减用户金币用于补偿或纠错，必须填写备注，不能扣成负数，不计入首充。
- **ADDED** 邀请体系：每个用户自动拥有唯一邀请码；新用户只能在注册时填写邀请码并绑定邀请人；被邀请人首次充值时，按「首充金币 × 奖励比例」（向下取整、受单次上限约束）给邀请人发放金币，每个被邀请人最多触发一次。
- **ADDED** 金币兑换会员：后台可配置的会员兑换套餐（天数、所需金币）；用户用金币兑换会员，未到期时顺延、已到期时从兑换时刻起算；余额不足时整笔失败。
- **ADDED** 全局参数：邀请奖励比例与单次奖励上限可在后台配置，比例为 0 即关闭邀请奖励。
- **ADDED** 客户端：注册页选填邀请码；「我的」页金币卡片与邀请入口；金币中心（兑换会员、充值套餐与收款码、金币明细）；邀请好友页；管理后台改造为用户查询、充值入账、金币调整、流水与参数 / 套餐管理。
- **REMOVED** **BREAKING** 管理员直接加减或取消会员时长的 11 个固定档位接口、旧会员查询与操作日志接口（共 13 个函数）及 `vip_admin_logs` 表；会员只能通过金币兑换获得。
- **REMOVED** **BREAKING** `profiles.cdkey`（早已废弃）、`profiles.vip_level`、`config.vip_price_monthly`、`config.vip_pay_type` 及客户端对应模型字段与按月定价逻辑。
- 保留：会员判定（到期时间）、会员资源源的服务端授权、「VIP 对外开放」开关、收款码配置、管理员身份表。
- 取代进行中的旧变更 `add-vip-membership-qrcode` 中「管理员人工开通会员」部分：其扫码支付流程改为「付款 → 管理员入账金币 → 用户兑换会员」，VIP 字段写保护与对外开放开关保留，`vip_level` 不再存在。

不做：多级分销（只奖励直接邀请人）、金币提现 / 转赠 / 过期、自动支付回调、注册后补填或修改邀请码、会员等级体系。

## Capabilities

### New Capabilities
- `coin-wallet`: 金币余额、流水、充值套餐、管理员入账与调整，以及余额一致性与防篡改。
- `invite-referral`: 邀请码生成、注册时绑定邀请关系、首充邀请奖励与邀请记录查看。
- `vip-membership`: 会员兑换套餐、金币兑换会员与到期计算、会员状态判定与旧人工开通方式的移除。

### Modified Capabilities

（无。仓库 `openspec/specs/` 下尚无已归档规范。）

## Impact

- **Supabase（高风险）**：新增表 `invite_bindings`、`coin_packages`、`vip_plans`、`membership_settings`、`recharge_orders`、`invite_rewards`、`vip_exchanges`、`coin_ledger`；`profiles` 新增 `invite_code`、`coin_balance`；新增 SECURITY DEFINER 函数与 `auth.users` 插入触发器；RLS 与字段写保护扩展到金币；删除旧会员管理函数、`vip_admin_logs`、`profiles.cdkey` / `vip_level`、`config.vip_price_monthly` / `vip_pay_type`。新库目前仅 1 个用户，无存量会员与金币数据需迁移。
- **客户端**：`lib/app/modules/auth/`（注册邀请码）、`lib/app/modules/profile/`（金币卡片、邀请入口）、`lib/app/modules/vip/`（改为金币中心）、新增邀请好友与金币明细页、`lib/app/modules/vip_admin/`（重构）、`lib/app/services/`（新增 `CoinService`，`VipService` 协同刷新）、`lib/app/data/user_profile_entity.dart`、`app_config_entity.dart` 及其生成映射、`lib/app/routes/`。
- **不影响**：播放器、下载、本地持久化格式、依赖与平台工程。
- **平台**：纯 Dart 与 Supabase 变更，需 Android / iOS / macOS 构建与 iOS 模拟器、macOS 运行验证；Windows / Linux 依赖 GitHub workflow。
