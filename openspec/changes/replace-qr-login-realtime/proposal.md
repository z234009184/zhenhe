## Why
当前扫码登录依赖 Supabase Realtime Broadcast 在两端之间传递登录信息。该方式在桌面端连接可靠性不足，且项目正在减少 Realtime 订阅使用，因此扫码登录需要改为不依赖 Supabase Realtime 的点对点授权流程。

## What Changes
- 桌面端进入扫码登录模式时启动一个短生命周期本地 HTTP 服务，二维码携带局域网访问地址、端口、一次性 token 和过期时间。
- 手机端扫码识别本地登录授权二维码后，展示授权确认弹窗，并通过 HTTP POST 将当前账号邮箱和密码发送到桌面端。
- 桌面端校验 token、过期时间和请求体后，调用 Supabase `signInWithPassword` 完成登录，并关闭本地服务。
- 移除扫码登录流程中的所有 Supabase Realtime 频道订阅和 Broadcast 发送逻辑。
- 为局域网不可达、服务启动失败、token 过期、授权失败提供可恢复的 UI 状态和刷新入口。

## Impact
- Affected specs: `qr-login-local-service`
- Affected code:
  - `lib/app/modules/auth/controllers/auth_controller.dart`
  - `lib/app/modules/auth/views/login_page.dart`
  - `lib/app/modules/qrcode/controllers/qrcode_controller.dart`
- Related active change:
  - `refactor-realtime-to-refresh` 当前仍保留扫码登录短时 Realtime，本变更会取代该部分设计。
