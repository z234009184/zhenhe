## Context
项目目前的 Realtime 使用分为四类：

- VIP 状态：`VipService` 启动时订阅 `profiles.stream(primaryKey: ['id'])`。
- 设备会话：`AppSession` 订阅 `user_sessions` 删除事件，用于用户手动移除设备后强制下线。
- 在线用户：`MessageController` 使用 Presence 频道 `online-users` 维护在线列表。
- 扫码登录：`AuthController` 和 `QrcodeController` 使用 Broadcast 频道传输登录信息。

前三类不是强实时场景，使用轮询/刷新可以明显减少常驻连接。扫码登录属于短时同步场景，直接改成刷新需要服务端承载临时状态，否则客户端之间没有可轮询的数据源。

## Goals
- 启动后默认不创建 Supabase Realtime 长连接。
- VIP 状态和设备会话状态在用户可感知范围内保持及时。
- 网络异常时不抛未处理异常，不影响应用启动。
- 减少 Presence 频道连接数，避免 “Too many connected users”。

## Non-Goals
- 本阶段不修改数据库 schema。
- 本阶段不重构 Supabase 初始化、认证或 Profile 数据结构。
- 本阶段不强行移除扫码登录短时 Broadcast，除非同时补服务端状态表/RPC。

## Decisions
- VIP 刷新频率：
  - 登录成功后立即刷新。
  - `refreshResources()` 中继续刷新。
  - `VipService.requireVip()` 前刷新。
  - VIP 页面进入时刷新。
  - App 从后台恢复到前台时，若距离上次刷新超过 60 秒则刷新。
  - 可选低频定时刷新间隔为 10 分钟，只在登录状态下执行。
- 设备会话检查频率：
  - 登录注册设备后立即确认一次。
  - App 前台恢复时检查。
  - 登录状态下每 5 分钟检查一次当前 `device_id` 是否仍存在。
  - 若不存在，提示并执行 `signOut()`。
- 在线用户列表：
  - 移除 Presence 频道。
  - 页面进入时查询 `profiles` 列表或当前允许展示的用户集合。
  - 点击刷新按钮时重新查询。
  - 如无明确“在线”数据源，页面文案调整为“用户列表”或仅显示当前用户，避免假装实时在线。
- 扫码登录：
  - 保留短时 Realtime Broadcast，订阅只在二维码有效期内存在。
  - 为订阅超时和错误增加 UI 状态与重试入口。
  - 第二阶段若要彻底移除 Realtime，需要新增 `qr_login_sessions` 表：
    - 桌面端创建 session 并轮询状态。
    - 扫码端写入加密/一次性登录确认。
    - 桌面端检测成功后完成登录并清理 session。

## Risks
- 设备踢下线从实时变为最多 5 分钟延迟。
- 管理员后台开通 VIP 后，用户可能需要等待前台恢复、页面刷新、鉴权触发或低频定时刷新才生效。
- 在线用户页面不再是真正 Presence 语义，需要同步调整 UI 文案。
