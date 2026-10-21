## Why

Danbo 目前只有旧 CDK 权益路径，缺少真实赞助订单、第三方回调校验、主动查单和服务端权益发放闭环。ZPAY、微信 Native 和支付宝均不作为第一版可行路径；第一版改为爱发电赞助会员最小闭环，由服务端依据爱发电 Webhook 和 `query-order` 二次确认后发放权益。

本提案批准前不得修改应用代码、数据库结构、生产配置，也不得调用真实爱发电接口；当前阶段只允许完善文档、规格和实施计划。

## What Changes

- 新增爱发电赞助会员闭环：App / H5 获取服务端生成或复用的 Danbo `sponsor_code`，引导用户在爱发电订单备注填写该码，服务端用备注码映射 Danbo 用户。
- 新增爱发电 Webhook 处理：服务端校验防伪 token、订单类型、订单状态、套餐、金额和赞助备注后记录事件。
- 新增主动查单兜底：服务端使用爱发电 `query-order` 根据订单号二次确认订单真实性，再按同一幂等事务逻辑发权益。
- 新增最小数据模型：爱发电套餐映射、赞助绑定、赞助订单、赞助事件、权益账本、当前权益快照。
- 新增 Flutter 会员状态查询和 Profile 赞助会员入口，兼容旧 CDK 权益。
- 第一版不做 ZPAY、微信 Native、支付宝、自动续费、OAuth2 绑定、自动退款和复杂运营后台。

## Impact

- Affected specs: membership-entitlements, payment-orders, payment-callbacks, admin-operations
- Affected code: `lib/app_session.dart`, `lib/app/modules/profile/`, `lib/app/modules/cd_key/`, `lib/app/routes/`, future backend / Supabase Edge Functions, future H5 membership pages, database migrations
- Security impact: 爱发电 `api_token`、Webhook 防伪 token 和任何服务端密钥只能在服务端使用；所有 Webhook 必须校验、主动查单确认、金额 / 套餐 / 备注码匹配后才能发权益。
- Compliance impact: product names and membership copy must describe sponsorship, premium experience, or software service, and must avoid implying paid access to影视资源、片源或版权内容。
