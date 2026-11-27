# Design

## Context

动机与范围见 `proposal.md`。2026-11-11 已检查以下现状：

- 工作区初始状态仅 `?? website/`，已有官网不能视为本次创建；目标文件初始无已跟踪 diff。
- 调用链为 `Routes.INVITE` → `InviteBinding` → `InviteController` / `InviteView` → `CoinService` → `SupabaseCoinApi` → Supabase RPC。邀请页分享文字目前只有邀请码，邀请码状态属于 `CoinService.wallet`。
- `AuthController.register()` 已通过 `signUp(data: {'invite_code': code})` 传递邀请码；`AppSession.signUpProfile()` 为原生注册初始化展示资料，`CoinService` 在登录后刷新钱包。
- 通过本机 Supabase MCP 的只读 SQL 确认：`on_auth_user_created_invite` 正常启用；`handle_new_user_invite` 在 `auth.users` 插入时绑定邀请关系，捕获异常后继续注册；`check_invite_code` 对 anon / authenticated 可执行；`get_my_wallet` 仅 authenticated 可执行，并调用 `_ensure_profile` 补建资料，返回 `has_inviter`。
- `profiles` 与 `invite_bindings` 已启用 RLS。本次没有读取用户列表、写业务数据或修改权限。
- Auth 容器的邮箱注册开启、注册未禁用、`GOTRUE_MAILER_AUTOCONFIRM=true`；`GOTRUE_URI_ALLOW_LIST` 为空。保留现状，不为了网页关闭验证或扩大回调白名单。
- 官网为 `website/dist/` 静态站，部署到 `zhenhe-server:/www/wwwroot/zhenhewenyin.top`。现有脚本只打包指定文件，需要显式增加邀请目录。
- 以官网 Origin 对 signup、check_invite_code、get_my_wallet 的 HTTPS OPTIONS 预检均返回 200，并允许所需头部。预检不等于真实注册已验证。
- 项目 OpenSpec context 仍有历史 Danbo 名称，本设计以当前 AGENTS、代码与已核对的 zhenhe 服务器为准，不改历史 context。

## Goals / Non-Goals

**Goals:** 将注册结果、关联结果、下载指引做成可独立验证的状态；跨端共用同一身份和邀请真源；最小化部署面并可回滚。

**Non-Goals:** 不新增账号服务器、不改邀请数据模型、不做 Web 播放器、不引入下载后的自动登录或深链凭据传递；不修改活动变更 `add-capability-gate-review-surface` 的业务可见性策略。

## Decisions

### 1. 在既有官网增加静态注册页

采用 `website/dist/invite/index.html` 及同目录的 JS/CSS。复用官网暖黑 / 黄绿色风格、应用图标、官网首页下载区及隐私政策入口。邀请页为单列邮箱注册表单，邀请码自动填入并显示校验状态，异常时可修正或明确选择不使用邀请。

备选方案：独立注册服务需要多一套运行、密钥与监控；Flutter Web 与本项目 `dart:io` / 插件基础不兼容且体积更大。现有静态官网 + Supabase 公共接口已足够，采用它避免增加服务。

网页优先使用原生 Fetch 与 Supabase 当前 HTTP API，不引入 CDN 运行脚本。HTTP 的 signup / RPC 数据形态在实现阶段用官方 API 源码或 schema 对照，先建立请求契约测试。参考 [Supabase signUp](https://supabase.com/docs/reference/javascript/auth-signup) 的元数据与注册结果语义。仅复用项目现有 anon/publishable 客户端配置；不得注入 service-role 或管理凭据。

### 2. 链接协议保持简单且固定

统一生成 `https://zhenhewenyin.top/invite/?code=<CODE>`，官网基地址集中到 `AppConstants`，通过独立纯逻辑工具编码参数。只接受服务端生成规则对应的 6 位邀请码；URL 不承担任何登录状态。重复且冲突的 code 参数报错，不任选其一。

从当前链接读取值，不用 localStorage 记住旧邀请人。单个页面中的规范化 code 是本次请求的不可变快照，提交期间冻结表单；校验请求用 generation / AbortController 忽略旧结果。请求设置超时，取消只影响本地等待，不推断服务端已回滚。

“我的 → 分享好友”在邀请能力开启时通过 `ProfileController.onTapShare()` 跳转既有 `Routes.INVITE`，与“邀请好友”共用一条分享链路；能力关闭时保留旧的普通分享面板。客户端新增“复制邀请链接”，保留“复制邀请码”；分享文案描述“打开链接注册，自动关联邀请，再下载 App”。`InviteController` 仍从当前钱包取值，保留 `isClosed` 保护及分享位置参数；复用 `ZhButton` / 设计令牌，不引入平台外观分支。

### 3. 复用注册触发器，明确成功状态

流程：

1. 校验邮箱、密码、确认密码、邀请码；无邀请码的普通注册明确提示无邀请人。
2. 使用匿名客户端配置调用 Auth signup，将邀请码放入注册 metadata 的 `invite_code`；前端不直接写 `invite_bindings`。
3. 返回有效新用户会话后，仅用内存中的 access token 调用 `get_my_wallet`。该调用同时补齐 `profiles`，使网页注册账号拥有自己的邀请码；不复制 App 的随机昵称/头像生成逻辑。
4. 有邀请注册且 `has_inviter=true` 时显示“注册成功，邀请已关联”；普通注册只显示注册成功。前端布尔结果表示已有关联，端到端验收还须通过后端只读查询确认关联到链接对应的邀请方。
5. 资料 / 钱包核对失败时进入 `registered_pending_check`，仅允许重试核对；查到 `has_inviter=false` 则进入 `registered_unbound`，说明账号已创建但邀请关联失败，不再注册或自动补绑。
6. 无 session 时显示待验证 / 注册待确认，不把可能隐藏重复账号的 user 占位结果当作新注册成功。重复账号错误给出登录指引。请求超时进入 `registration_unknown`，不盲目重发 signup，也不把既有账号的任意邀请关系当作本次新关联。
7. 成功后的主要按钮是“去官网下载 App”，目标固定 `/#download`，并提示使用同一邮箱密码登录；已有账号入口也进入该指引。

状态机：`editing → validating → submitting → verifying_binding → complete | registered_unbound | registered_pending_check`；另有 `awaiting_email`、`registration_unknown`、可恢复的输入/网络错误。状态所有者是网页注册控制模块；UI 仅渲染与触发动作。账号创建成功后禁止返回会再次创建账号的提交态。

凭据仅在函数作用域或页面内存保存；收到注册响应后清空密码输入，核对完成时清空会话引用；页面离开取消读取请求、释放事件监听。不得对整个 Auth API 响应做日志输出，也不触发全局 signOut 影响其他设备。刷新后不恢复会话，提供 App 登录指引。

### 4. 保持旧客户端、数据与业务门禁兼容

现有 `AuthController` 注册流程、`invite-referral` 的不可补绑约束及 `CoinService` 真源不变。网页不持久化独立邀请表。已有用户无需迁移；邀请与首充奖励以已存在的表和事务为准。

客户端入口仍受 `CapabilityService` 控制，测试用已有测试覆盖或 Debug 支持的 full 预设，不修改线上能力开关。官网提供注册与下载，不新增会员充值入口或承诺注册即可获得奖励。

### 5. 分阶段发布并保留链接降级

先验证和部署网页，再交付客户端链接改动，避免先分享不存在的地址。官网发布脚本保留当前文件清单并增加 `invite/`，上传前校验产物。备份只读记录时间戳与校验和，不输出私有下载地址或凭据。

邀请路径由物理目录提供，不要求重写 nginx；HTML 加 noindex 与 referrer 限制，页面不加载第三方追踪。新增脚本版本化，防止 12 小时静态缓存导致新旧脚本混用。

## Risks / Trade-offs

- 触发器吞掉异常可能留下“注册成功但未绑定” → 保留后端契约，通过结果核对明确展示；真实验收失败阻止上线，不顺手增加补绑权限。
- 邀请码校验后邀请方删除造成竞态 → 后端结果为准，不保证客户端预校验就是最终绑定。
- 当前邮箱免验证、匿名可校验邀请码 → 沿用既有 Auth 限流与权限，不扩大查询输出；处理 429。若上线评估需要验证码或限流配置变更，单独呈现精确目标，不暗改认证设置。
- 未来启用邮箱验证会改变返回值 → 网页正确显示待验证，不宣称关联完成；完整验证回跳需另行配置，目前不更改空回调白名单。
- `get_my_wallet` 只有是否绑定的布尔值 → 不向网页暴露邀请人身份；验收在 MCP 用测试账号 ID 核对具体 inviter_id。
- 原生注册会设置随机展示资料，网页只补建基础资料 → App 应使用已有缺省显示；真实 App 登录时核对缺省头像/昵称、钱包和资料，若发现缺陷只补兼容性逻辑。
- 网页不持久化会话 → 刷新后不能继续原页面核对；已创建账号仍可在 App 登录，不提示再次注册。
- 微信等内置浏览器可能限制下载 → 始终提供普通 HTTPS 官网链接和“在浏览器打开”说明；真实手机验收单独记录。
- 本机不能证明 Windows/Linux 分享面板或手机安装正常 → 明确测试证据范围，由平台构建与真机验收补齐，不代称通过。

## Migration Plan

1. 提案批准后记录 `website/` 当前文件哈希，保留用户基线；按任务顺序实现测试、网页、客户端与发布脚本。
2. 使用专用测试账号，先核对精确邮箱标识与授权；不使用真实用户关系做测试，不做生产充值。真实注册若需新建 Auth 账号，在执行前按项目高风险规则确认精确目标。默认保留验收账号，删除另行确认。
3. 执行单元测试、Dart 分析、macOS Debug 构建与浏览器 QA；必须完成一次真实注册及关系查询。浏览器和设备证据与 mock 测试分开记录。
4. 发布前备份官网，扩展现有发布脚本部署 `invite/`；验证 HTTPS 页面、静态文件哈希、OPTIONS、直接导航、无效码、下载跳转和一次真实链路。
5. 若上线失败，恢复本次覆盖的旧文件；已分享链接用预先准备的静态降级页显示邀请码和 App 注册/登录指引，不继续提交网页注册。仅删除明确列出的本次新增文件，保留 `.well-known`、证书、其他站点及既有下载链接。
6. 数据无迁移无需回滚；不得为回滚删除账号、邀请关系或金币流水。记录发布备份位置、验证结果与尚未验收的平台。

## Open Questions

- 真实验收使用的专用账号精确标识及可用设备，在实现准备好后确定；不影响代码设计。当前未创建账号、未执行真实注册、未做 App 登录验收。
- Windows/Linux 及 iOS/Android 真机是否可用需要在验收时确认；iOS 模拟器只允许已安装的 iOS 27.0。
