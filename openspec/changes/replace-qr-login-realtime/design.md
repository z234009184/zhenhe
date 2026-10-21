## Context
扫码登录当前通过 Supabase Realtime Broadcast 在桌面端与手机端之间通信。用户希望彻底取消订阅，让生成二维码的一端临时启动服务，扫码端直接把账号密码发给生成端完成登录。

## Goals / Non-Goals
- Goals:
  - 扫码登录不创建任何 Supabase Realtime 频道。
  - 桌面端二维码生成后立即可等待手机端授权。
  - 手机端扫码后无需打开 WebView，直接识别为 Danbo 授权登录。
  - 服务只在二维码有效期内存在，成功、失败、刷新、切回账号登录、页面销毁时释放。
- Non-Goals:
  - 不新增后端表或 RPC。
  - 不支持跨公网扫码登录；第一版仅支持同一局域网可达的设备。
  - 不改变普通邮箱密码登录流程。

## Decisions
- Decision: 使用 Dart `HttpServer` 在桌面端监听本地端口。
  - 监听地址使用 `InternetAddress.anyIPv4`，端口使用系统分配端口。
  - 二维码中使用可被同局域网手机访问的首个非 loopback IPv4 地址。
- Decision: 二维码 payload 使用 Danbo 专用 JSON，而不是普通 `http://` URL。
  - 示例字段：`type=danbo_qr_login`、`version=1`、`url`、`token`、`expiresAt`。
  - 这样手机端不会误走普通网页打开逻辑。
- Decision: 授权请求使用一次性高熵 token。
  - 桌面端只接受匹配当前二维码 token 的 POST。
  - 成功登录、过期、刷新或退出后 token 失效。
- Decision: 传输安全采用一次性会话防护。
  - 最低要求：token 随机且短时有效，服务仅接受单次登录授权。
  - 如实现成本可控，二维码可携带一次性对称密钥，手机端加密邮箱和密码后提交，减少局域网明文暴露风险。

## Risks / Trade-offs
- 局域网不可达或系统防火墙阻止入站连接会导致手机端无法授权。
  - Mitigation: 桌面端服务启动失败或无可用 IPv4 时显示错误，允许刷新二维码；手机端 POST 失败时提示“请确认两台设备在同一网络”。
- HTTP 局域网通信没有 TLS。
  - Mitigation: 使用短时一次性 token；优先实现一次性 payload 加密；授权成功后立即关闭服务。
- 多网卡环境可能选到手机不可达的 IP。
  - Mitigation: 过滤 loopback/link-local 地址，优先私有网段 IPv4；失败时允许刷新。

## Migration Plan
1. 删除 AuthController 中的 `_qrLoginChannel`、Realtime 订阅、Broadcast 回调。
2. 新增桌面端本地登录服务启动/停止逻辑。
3. 修改二维码内容为 Danbo 专用 payload。
4. 修改手机扫码授权逻辑：识别 payload，确认后 POST 到桌面端。
5. 保留原 `login_` Broadcast token 的兼容判断一小段时间或直接移除，按实现时确认。

## Open Questions
- 是否要求 Windows/macOS 都必须支持本地服务入站连接，还是第一版先覆盖 macOS 桌面端？
- 是否必须加密邮箱和密码 payload，还是接受同局域网一次性 token 的最低安全版本？
