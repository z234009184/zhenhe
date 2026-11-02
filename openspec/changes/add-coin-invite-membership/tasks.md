# Tasks

## 1. 数据库新增（Claude 亲自完成，SQL 不委派）

- [x] 1.1 编写 `database/migrations/002_coin_invite_membership.sql`：新表、`profiles` 新列与回填、邀请码生成触发器、`auth.users` 邀请绑定触发器、`_ensure_profile` / `_apply_coin_delta` 内部函数、用户与管理函数、字段保护扩展、RLS 与授权、种子数据，以及文件末尾的回滚语句；验证：文件可在空白事务内执行无错误
- [x] 1.2 编写 `database/tests/002_coin_invite_membership_check.sql` 验收脚本（事务内执行并回滚）：两用户邀请绑定、无效码与自邀不绑定、首充按比例与上限发奖、二次充值不发奖、管理员调整不算首充、比例 0 不发奖但标记首充、兑换会员顺延与过期起算、余额不足整笔失败、普通用户调用管理函数被拒、客户端直接改余额被恢复、流水累计等于余额；验证：在服务器 `BEGIN; \i 002; \i check; ROLLBACK;` 全部断言通过
- [ ] 1.3 经用户确认后在新库正式执行 002；验证：`\d` 核对表与函数存在，以管理员与普通用户身份各调用一次只读函数，结果符合预期

## 2. 客户端数据层

- [x] 2.1 新增 `lib/app/data/coin/` 模型（钱包、充值套餐、会员套餐、流水、邀请记录、全局参数）与 `CoinService`（钱包状态唯一来源，登录态变化时刷新 / 清空，兑换后联动 `VipService`），在 `AppSession.initService()` 注册；验证：模型往返测试与 `CoinService` 单元测试（成功、余额不足、未登录、网络失败）通过

## 3. 注册填写邀请码

- [x] 3.1 注册页新增选填邀请码输入，离开输入框与提交前调用 `check_invite_code` 校验，无效时提示且可清空继续注册；有效码随 `signUp` 的 `data.invite_code` 提交；验证：组件测试覆盖有效、无效、留空三种情况及提交参数，auth 样式源码检查通过

## 4. 金币中心与兑换会员

- [x] 4.1 `vip` 模块改造为金币中心：余额与明细入口、会员权益与兑换套餐（确认、余额不足置灰并引导充值）、充值套餐与收款码（附邮箱、用户 ID、水印，提示联系管理员）；删除按月定价逻辑；验证：组件测试覆盖兑换成功、余额不足、VIP 对外开放关闭时隐藏，样式源码检查通过
- [x] 4.2 新增金币明细页与路由（分页、空状态、失败重试）；验证：组件测试覆盖分页加载与空状态
- [x] 4.3 「我的」页新增金币卡片与「邀请好友」入口，会员状态显示到期时间；验证：组件测试与现有 profile 测试通过

## 5. 邀请好友

- [x] 5.1 新增邀请好友页与路由：邀请码复制 / 分享、读取全局参数生成规则说明、邀请记录（邮箱打码、首充状态、奖励）；验证：组件测试覆盖复制、规则文案、空状态与列表

## 6. 管理后台

- [x] 6.1 重构 `vip_admin`：用户查询（余额、会员到期、邀请人、被邀请人数、充值记录）、充值入账（选套餐、备注、二次确认、显示首充与奖励结果）、金币调整（正负数量、必填备注）、流水（按用户 / 全局）；移除加减会员时长按钮与旧日志页；验证：控制器与组件测试覆盖权限失败、入账结果、调整校验
- [x] 6.2 管理设置页：充值套餐与会员套餐的增删改、启用停用、排序，邀请比例（0–100%）与上限编辑，保留 VIP 对外开放开关；验证：组件测试覆盖非法参数提示与保存成功

## 7. 删除旧体系

- [x] 7.1 客户端删除旧会员管理调用、`vip_admin_logs` 模型与页面、`UserProfileEntity.cdkey / vipLevel`、`AppConfigEntity.vipPriceMonthly / vipPayType` 及其生成映射的最小修改；验证：全仓 `grep` 无旧函数名与字段，实体往返测试通过
- [ ] 7.2 编写 `database/migrations/003_remove_legacy_vip.sql`（删除旧管理函数、`vip_admin_logs`、`profiles.cdkey / vip_level`、`config.vip_price_monthly / vip_pay_type`，更新字段保护函数），先 `pg_dump --schema-only` 备份，事务试跑后经用户确认正式执行；验证：旧函数不存在，1.2 验收脚本在新结构上仍全部通过
- [x] 7.3 在本变更中标注取代 `add-vip-membership-qrcode` 的人工开通部分，并更新 `AGENTS.md` 中会员相关描述（VIP 以金币兑换为唯一来源）；验证：文档 diff 审阅

## 8. 整体验证

- [x] 8.1 全量 `fvm flutter test --no-pub`、`fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` 0 error、`git diff --check`；Android / iOS 无签名 / macOS Debug 构建通过
- [ ] 8.2 iOS 27.0 模拟器与 macOS 走通完整链路：A 复制邀请码 → B 注册填码 → 管理员给 B 入账 → A 收到奖励 → B 兑换会员 → 会员资源可见；验证：截图与服务器端账目核对一致，用户设备验收
- [ ] 8.3 上线前在管理后台确认最终套餐价格与邀请比例（替换占位值）

## Workflow follow-up

- 用户验收通过后执行 `$openspec-archive-change add-coin-invite-membership`，并处理旧变更 `add-vip-membership-qrcode` 的归档或作废说明。
