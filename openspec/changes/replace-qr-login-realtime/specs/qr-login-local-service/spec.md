## ADDED Requirements

### Requirement: Local Service QR Login
系统 SHALL 使用二维码生成端启动的短生命周期本地服务完成扫码登录，不依赖 Supabase Realtime。

#### Scenario: Desktop starts QR login
- **WHEN** 桌面端用户切换到扫码登录
- **THEN** 系统 SHALL 启动本地 HTTP 服务
- **AND** 系统 SHALL 生成包含局域网 URL、一次性 token 和过期时间的二维码 payload
- **AND** 系统 SHALL NOT 创建 Supabase Realtime 频道

#### Scenario: Mobile authorizes QR login
- **WHEN** 手机端扫描到 Danbo 扫码登录 payload
- **AND** 当前用户账号密码仍可用于授权
- **THEN** 系统 SHALL 展示确认授权登录弹窗
- **AND** 用户确认后 SHALL 将账号邮箱和密码发送到二维码 payload 指定的本地服务

#### Scenario: Desktop receives authorization
- **WHEN** 桌面端本地服务收到授权请求
- **AND** 请求 token 匹配当前二维码且未过期
- **THEN** 系统 SHALL 使用收到的邮箱和密码执行 Supabase 密码登录
- **AND** 登录成功后 SHALL 显示成功状态并关闭本地服务

#### Scenario: Invalid authorization request
- **WHEN** 桌面端收到 token 不匹配、已过期、重复提交或字段缺失的授权请求
- **THEN** 系统 SHALL 拒绝请求
- **AND** 系统 SHALL NOT 调用 Supabase 登录
- **AND** 系统 SHALL 保持可刷新二维码的错误或等待状态

### Requirement: Local QR Login Lifecycle
系统 SHALL 在扫码登录生命周期结束时释放本地服务和一次性凭证。

#### Scenario: QR login expires
- **WHEN** 二维码倒计时结束
- **THEN** 系统 SHALL 标记二维码过期
- **AND** 系统 SHALL 关闭本地 HTTP 服务
- **AND** 当前 token SHALL 不再可用

#### Scenario: User leaves QR login
- **WHEN** 用户切回账号登录、刷新二维码或登录页销毁
- **THEN** 系统 SHALL 关闭旧本地 HTTP 服务
- **AND** 系统 SHALL 使旧 token 失效

### Requirement: Recoverable Local Network Failure
系统 SHALL 对本地服务启动失败或手机端无法连接桌面端提供可恢复反馈。

#### Scenario: Desktop cannot start service
- **WHEN** 桌面端无法绑定本地服务或无法找到可用局域网 IPv4
- **THEN** 系统 SHALL 显示服务不可用状态
- **AND** 系统 SHALL 提供刷新二维码入口

#### Scenario: Mobile cannot reach desktop
- **WHEN** 手机端授权请求超时或连接失败
- **THEN** 系统 SHALL 显示“请确认两台设备在同一网络”等中文提示
- **AND** 系统 SHALL 允许用户返回继续扫码
