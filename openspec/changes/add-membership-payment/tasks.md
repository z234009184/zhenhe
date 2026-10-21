## 1. Preparation

- [ ] 1.0 获得本 OpenSpec 提案批准；批准前不得改应用代码、数据库、生产配置或调用真实爱发电接口。
- [ ] 1.1 确认爱发电创作者账号、开发者后台、Webhook 地址和赞助页地址可用。
- [ ] 1.2 配置 `AFDIAN_BASE_URL`、`AFDIAN_CREATOR_USER_ID`、`AFDIAN_API_TOKEN`、`AFDIAN_WEBHOOK_TOKEN`、`AFDIAN_CREATOR_URL`、`MEMBER_H5_BASE_URL`。
- [ ] 1.3 确认首发赞助套餐、金额、有效期、爱发电 `plan_id` 和合规商品名。
- [ ] 1.4 若面向 iOS App Store / Google Play 分发，先确认平台 IAP / 外部支付政策允许当前赞助路径。

## 2. Database

- [ ] 2.1 创建 `afdian_plans`、`sponsor_bindings`、`sponsor_orders`、`sponsor_events`、`entitlement_ledger`、`user_entitlements` 六张最小表。
- [ ] 2.2 为 `sponsor_code`、爱发电订单号、赞助事件幂等键和权益账本幂等键添加唯一约束。
- [ ] 2.3 配置 RLS，用户只能读取自己的赞助绑定、订单和权益，所有写入走服务端权限。
- [ ] 2.4 金额字段使用整数分，禁止用浮点数比较金额。

## 3. Backend Sponsorship Flow

- [ ] 3.1 实现赞助套餐查询接口。
- [ ] 3.2 实现 `POST /sponsor-intents`，由服务端生成或复用当前用户的 `sponsor_code`，返回赞助说明和爱发电赞助页地址。
- [ ] 3.3 实现爱发电 Webhook 接口，校验防伪 token、事件类型、订单状态、订单号、套餐、金额和赞助备注码。
- [ ] 3.4 实现爱发电 `query-order` 签名和主动查单，使用 `out_trade_no` 二次确认订单真实性。
- [ ] 3.5 实现赞助订单 upsert、赞助事件记录、异常状态记录和订单状态查询。
- [ ] 3.6 实现赞助成功后的权益账本写入和权益快照更新。
- [ ] 3.7 实现用户会员权益查询接口。
- [ ] 3.8 Webhook、用户主动同步和运营手动同步必须在数据库事务内锁定订单 / 绑定行处理，并使用唯一约束 / 幂等键保证同一爱发电订单只产生一次购买型权益账本效果；同一爱发电订单号不得绑定到多个本地用户。
- [ ] 3.9 日志、审计、错误上报必须脱敏爱发电 `api_token`、Webhook token、签名串和 Authorization 头。

## 4. H5 Membership Center

- [ ] 4.1 实现赞助会员首页、赞助备注码展示页、等待确认页和赞助结果页。
- [ ] 4.2 H5 只调用服务端接口获取 `sponsor_code`、赞助说明和权益状态，不接触爱发电 `api_token` 或 Webhook token。
- [ ] 4.3 用户完成赞助后通过服务端订单 / 会员状态展示结果，不直接发权益。
- [ ] 4.4 明确提示用户必须复制 Danbo 赞助备注码并填写到爱发电订单备注。

## 5. Flutter Integration

- [ ] 5.1 新增会员服务与赞助服务，读取服务端权益快照和 `sponsor_code`。
- [ ] 5.2 `AppSession` 在启动和登录后刷新会员状态。
- [ ] 5.3 Profile 页新增“赞助会员”入口，打开 H5 会员中心或爱发电赞助引导页。
- [ ] 5.4 用户从爱发电返回后刷新订单和会员状态，兼容旧 CDK 用户。
- [ ] 5.5 将关键权益判断逐步从 `isCDKUser` 迁移到统一会员服务。

## 6. Minimal Operations

- [ ] 6.1 支持按用户、赞助备注码和爱发电订单号查询赞助订单、赞助事件、会员状态。
- [ ] 6.2 支持手动 `query-order` 查单补偿。
- [ ] 6.3 支持标记忘填 / 填错备注码的异常订单并进行人工归属处理。
- [ ] 6.4 复杂退款、自动退款、OAuth2 绑定和完整运营后台推迟到后续变更。

## 7. Verification

- [ ] 7.1 测试赞助成功、未填备注、备注错误、重复 Webhook、金额不一致和 Webhook 丢失查单。
- [ ] 7.2 测试 Flutter 本地状态被篡改时仍以服务端权益为准。
- [ ] 7.3 运行相关后端测试、Flutter 测试、静态检查和构建检查。
