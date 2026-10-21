## Context

Danbo 是 Flutter + GetX 客户端，并使用 Supabase 作为账号与数据基础。当前权益主要依赖旧 CDK 状态，例如 `profiles.cdkey` 与 `app.isCDKUser`，缺少真实赞助订单、爱发电 Webhook 校验、主动查单、权益账本和服务端会员快照。

用户当前没有可落地的 ZPAY、微信 Native 或支付宝签约路径；微信 Native 还受开放平台过审移动应用 / 认证公众号等前置条件限制。因此本变更目标是先跑通“爱发电赞助会员”的最小商业闭环。

## Goals / Non-Goals

- Goals:
  - 服务端成为赞助订单和权益的唯一可信源。
  - 支持 Danbo `sponsor_code` 生成、展示、绑定和过期重置，用于爱发电订单备注映射用户。
  - 支持爱发电 Webhook 校验、防伪 token 校验、订单状态 / 套餐 / 金额 / 备注校验、`query-order` 二次确认和幂等发权益。
  - 支持 H5 / Flutter 引导用户打开爱发电赞助页并填写赞助备注码。
  - 支持旧 CDK 用户兼容迁移到统一会员权益判断。
- Non-Goals:
  - 不做 ZPAY。
  - 不做微信 Native。
  - 不做支付宝。
  - 不做自动续费。
  - 不做爱发电 OAuth2 绑定。
  - 不做复杂退款自动化和复杂后台。
  - 不在 Flutter 或 H5 前端保存爱发电 `api_token`、Webhook token 或生成服务端签名。
  - 不把会员权益描述为付费观看影视、解锁片源或售卖版权内容。
  - 不绕过 iOS App Store、Google Play 或其他分发渠道对数字服务支付方式的政策要求。

## Decisions

- Decision: 第一版只采用爱发电赞助会员。
  - Alternatives considered: ZPAY 服务商支付无法签约；微信 Native 缺少移动应用 / 认证公众号等前置条件；支付宝不在当前可用范围；自动续费和多渠道会扩大首版复杂度。
- Decision: 用户绑定采用 Danbo 生成的 `sponsor_code`，用户手动填入爱发电订单备注。
  - Alternatives considered: 依赖爱发电赞助 URL 自定义参数或 OAuth2。前者未被稳定承诺，后者会显著扩大首版复杂度。
- Decision: 权益发放只由服务端 Webhook 校验并经 `query-order` 二次确认后驱动。
  - Alternatives considered: 使用前端跳转结果或用户截图发权益。该方案容易被伪造或误判，不能作为可信依据。
- Decision: 使用赞助绑定表、赞助订单表、赞助事件表、权益账本和权益快照分层记录。
  - Alternatives considered: 只在 `profiles` 上写一个 `vip` 字段。该方案无法处理重复 Webhook、查单补偿和后续审计。
- Decision: 第一版默认一个后端运行时、一个或少量固定爱发电套餐、一个赞助渠道。
  - Alternatives considered: 多支付方式、复杂退款和完整后台均推迟。

## Risks / Trade-offs

- Webhook 伪造风险 → 必须校验防伪 token，并通过 `query-order` 对订单号进行服务端二次确认。
- 用户忘填或填错备注码 → 订单进入待人工处理 / 异常状态，不自动发权益，并在 App / H5 强提示复制备注码。
- 回调丢失或延迟 → 增加用户主动同步和运营手动同步，通过 `query-order` 兜底。
- 重复 Webhook 导致重复发权益 → 使用事件唯一约束、订单状态机和权益账本幂等键。
- 并发 Webhook、用户同步和运营同步同时发生 → 在数据库事务内完成订单状态变更、赞助事件记录和权益账本写入，并用唯一约束保证同一爱发电订单只产生一次购买型权益效果。
- 客户端被篡改 → Flutter 只显示服务端返回的权益快照，不使用本地 GetStorage 作为最终依据。
- 旧 CDK 用户兼容复杂 → 第一阶段保留旧 CDK 判断，并让会员服务聚合旧 CDK 与新权益快照。
- 爱发电 `api_token` 或 Webhook token 泄漏 → 日志、审计和错误上报必须脱敏，禁止记录完整 token、签名串或服务端密钥。

## Migration Plan

1. 新增最小数据库表与 RLS，不修改旧 CDK 数据。
2. 实现 `sponsor_code` 生成 / 查询、爱发电 Webhook、`query-order` 主动查单和权益发放事务。
3. H5 / Flutter 展示赞助说明、赞助备注码和爱发电赞助入口，并轮询 / 刷新服务端会员状态。
4. Flutter Profile 增加“赞助会员”入口，App 启动 / 登录后读取服务端权益快照。
5. 将 `isCDKUser` 的直接业务判断逐步迁移到统一会员服务。

## Open Questions

- 无阻塞性开放问题。第一版范围固定为爱发电赞助会员、赞助备注码绑定、Webhook + `query-order` 最小闭环；OAuth2、自动退款和复杂后台推迟。
