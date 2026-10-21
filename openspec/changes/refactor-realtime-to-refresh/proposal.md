## Why
当前客户端在启动或进入部分页面时会创建 Supabase Realtime / Presence / Broadcast 连接。启动阶段的 VIP Realtime 订阅已经出现 `RealtimeSubscribeStatus.timedOut` 未处理异常，且长期 WebSocket 连接会增加服务端连接数、客户端电量和网络资源消耗。

项目现阶段更适合采用“启动刷新 + 前台恢复刷新 + 按需手动刷新 + 低频定时刷新”的模式，把实时订阅从默认能力降级为必要时才启用的短时交互。

## What Changes
- 将 VIP 状态从 `profiles.stream()` 实时订阅改为低频刷新：登录后、资源刷新、VIP 页面进入、前台恢复、功能鉴权前刷新。
- 将设备会话踢下线从 `user_sessions` Realtime 删除监听改为低频查询当前设备会话是否存在。
- 将在线用户 Presence 列表改为刷新式列表，不再创建 `online-users` Presence 频道。
- 扫码登录 Realtime Broadcast 作为独立短时交互处理：
  - 第一阶段保留现有短时 Realtime，仅在扫码登录打开期间订阅，超时/错误要可降级并可重试。
  - 如需彻底移除 Realtime，第二阶段新增服务端状态表或 RPC 轮询协议。
- 为刷新机制增加统一节流，避免页面切换或前台恢复时重复请求。

## Impact
- Affected specs: `realtime-refresh-strategy`
- Affected code:
  - `lib/app/services/vip_service.dart`
  - `lib/app_session.dart`
  - `lib/app/modules/message/controllers/message_controller.dart`
  - `lib/app/modules/auth/controllers/auth_controller.dart`
  - `lib/app/modules/qrcode/controllers/qrcode_controller.dart`
- Conflicting active changes:
  - `add-vip-membership-qrcode` 当前设计和任务要求启用 `profiles` Realtime；实施本变更时需要同步改为刷新策略。
