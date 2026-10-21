## ADDED Requirements

### Requirement: VIP 会员权益体系
系统 SHALL 提供明确的 VIP 会员权益分层，与免费用户区分。VIP 用户通过付费订阅获得以下专属功能：

#### Scenario: 免费用户访问 VIP 功能被拦截
- **WHEN** 非 VIP 用户点击音乐模式、4K 资源、VIP 工具箱等 VIP 专属功能
- **THEN** 系统 MUST 展示 VIP 开通引导页面，并提示"该功能为 VIP 专属"

#### Scenario: VIP 用户正常使用全部功能
- **WHEN** VIP 用户（vipStatus=true 且 vipExpireAt 未过期）访问任意功能
- **THEN** 系统 MUST 允许正常使用，不弹出任何 VIP 拦截

#### Scenario: VIP 到期自动降级
- **WHEN** 用户 vipExpireAt 已过期
- **THEN** 系统 MUST 将 vipStatus 视为 false，用户恢复为免费用户权限

### Requirement: VIP 对外可见性开关
系统 SHALL 使用服务端 `config.vip_public_enabled` 控制非 VIP 用户的 VIP 可见性；该开关不得改变已有 VIP 的服务端权益。

#### Scenario: VIP 对外开放
- **WHEN** `vip_public_enabled=true`
- **THEN** 非 VIP 用户 MAY 看到 VIP 推广、会员中心入口和既有 VIP 开通引导

#### Scenario: VIP 对外隐藏
- **WHEN** `vip_public_enabled=false` 且当前用户不是有效 VIP
- **THEN** 系统 MUST 隐藏 VIP 中心、推广横幅、VIP 专属功能入口、锁标、开通文案和续费文案
- **AND** `requireVip()` MUST 静默拒绝访问，不展示 Toast、弹窗或跳转

#### Scenario: 已有 VIP 不受对外隐藏影响
- **WHEN** `vip_public_enabled=false` 且当前用户是有效 VIP
- **THEN** 系统 MUST 保留会员身份、到期信息和专属功能权限
- **AND** 系统 MUST 隐藏续费、付款二维码、支付链接及其他开通操作

#### Scenario: 对外开关不可用
- **WHEN** 客户端无法在超时内读取 `vip_public_enabled`，或服务端响应缺少该字段
- **THEN** 系统 MUST 对非 VIP 按隐藏处理
- **AND** 系统 MUST NOT 改写当前 VIP 权益状态

#### Scenario: 管理员切换对外开关
- **WHEN** 已授权管理员在 VIP 管理后台更新 `vip_public_enabled`
- **THEN** 服务端 MUST 在同一事务更新配置元数据并写入独立审计记录
- **AND** 系统 MUST NOT 修改 `profiles` 中任何 VIP 字段

### Requirement: VIP 扫码支付与开通流程
系统 SHALL 提供基于收款二维码的半自动 VIP 开通流程。

#### Scenario: 用户查看 VIP 权益并选择开通
- **WHEN** 用户进入 `/vip` 页面
- **THEN** 系统 MUST 展示完整的 VIP 权益列表、价格信息（¥19/月）和「立即开通」按钮

#### Scenario: 扫码支付引导
- **WHEN** 用户点击「立即开通」
- **THEN** 系统 MUST 弹出包含微信/支付宝收款二维码的支付引导弹窗，显示金额 ¥19.00、开通时间说明（每天 10:00/16:00/22:00）、客服联系方式

#### Scenario: 管理员后台开通
- **WHEN** 管理员在 Supabase Dashboard 将用户 vipStatus 设为 true、vipExpireAt 设为当前日期+30天
- **THEN** 客户端 MUST 在下次 VIP 状态刷新时感知状态变更，并更新 VIP 权益状态

#### Scenario: 管理员后台快捷调整时长
- **WHEN** 管理员在 VIP 管理后台查询到目标用户后点击「开通 / 续费 7 天」或「开通 / 续费 3 个月」
- **THEN** 系统 MUST 以目标用户当前有效到期时间为基准追加对应 VIP 时长
- **AND** 若目标用户未开通或已过期，系统 MUST 以当前时间为基准增加对应 VIP 时长并设为 VIP
- **WHEN** 管理员点击「减少 7 天」或「减少 3 个月」
- **THEN** 系统 MUST 从目标用户当前 VIP 到期时间扣减对应时长，并在扣减后已过期时取消 VIP 权益

#### Scenario: 收款码安全保护
- **WHEN** VIP 页面展示收款二维码时
- **THEN** 系统 MUST 在二维码上方叠加当前用户 ID 的半透明水印，防止二维码被截图传播

### Requirement: VIP 音乐模式
系统 SHALL 将音乐模式切换功能限定为 VIP 用户专属。

#### Scenario: VIP 用户切换音乐模式
- **WHEN** VIP 用户在个人中心点击「音乐模式」
- **THEN** 系统 MUST 正常切换到音乐模式，播放音乐内容

#### Scenario: 免费用户尝试切换音乐模式
- **WHEN** 免费用户在个人中心点击「音乐模式」
- **THEN** 系统 MUST 跳转到 VIP 会员中心页面，不执行模式切换

### Requirement: VIP 影视工具箱完整版
系统 SHALL 为 VIP 用户提供完整版影视工具箱，免费用户仅可使用基础工具。

#### Scenario: 免费用户查看工具箱
- **WHEN** 免费用户进入影视工具箱
- **THEN** 系统 MUST 展示所有工具但 VIP 专属工具标记 🔒 锁图标，点击跳转 VIP 页面

#### Scenario: VIP 用户使用完整工具箱
- **WHEN** VIP 用户进入影视工具箱
- **THEN** 系统 MUST 展示全部工具且无 🔒 标记，所有工具可直接使用

### Requirement: VIP 专属影视源
系统 SHALL 为 VIP 用户提供 4K/蓝光高品质专属影视源。

#### Scenario: 免费用户搜索影视
- **WHEN** 免费用户搜索或浏览影视内容
- **THEN** 系统 MUST 仅返回 flag 0-100 的普通影视源，不包含 vipOnly 标记的源

#### Scenario: VIP 用户搜索影视
- **WHEN** VIP 用户搜索或浏览影视内容
- **THEN** 系统 MUST 返回所有源，包含 vipOnly=true 的 4K/蓝光专属源，并优先排序 VIP 源

#### Scenario: 播放器画质标识
- **WHEN** VIP 用户播放 VIP 专属源的视频
- **THEN** 系统 MUST 在播放器内显示「4K」或「蓝光」画质标识

### Requirement: VIP 专属 UI 样式
系统 SHALL 为 VIP 用户提供区别于免费用户的视觉标识。

#### Scenario: VIP 昵称颜色
- **WHEN** 渲染 VIP 用户昵称时
- **THEN** 系统 MUST 使用金色渐变样式（#FFD700 → #FFA500 → #FFD700）渲染昵称文字

#### Scenario: VIP 头像边框
- **WHEN** 渲染 VIP 用户头像时
- **THEN** 系统 MUST 显示金色渐变边框和 VIP 勋章标识，区别于免费用户

#### Scenario: VIP 勋章显示
- **WHEN** VIP 用户在个人中心或评论区域展示时
- **THEN** 系统 MUST 显示 VIP 勋章组件，勋章包含渐变动画效果

#### Scenario: 历史兑换码贡献者标识
- **WHEN** 用户资料存在历史 `cdkey` 兑换码记录时
- **THEN** 个人中心顶部卡片 MUST 在昵称右侧显示主题色「贡献者」标签；若同时是 VIP，则标签 MUST 显示在 VIP 标识右侧
- **AND** 用户点击「贡献者」标签时，系统 MUST 提示该用户曾经打赏过此 App，每个月会额外多获取 7 天 VIP 时长，一共获取一年的时间，并说明打赏功能已关闭且仅限历史打赏兑换码用户

### Requirement: VIP 资源实时更新
系统 SHALL 为 VIP 用户提供更快的影视资源更新频率。

#### Scenario: 免费用户资源刷新
- **WHEN** 免费用户触发资源刷新
- **THEN** 系统 MUST 使用 24 小时缓存间隔

#### Scenario: VIP 用户资源刷新
- **WHEN** VIP 用户触发资源刷新
- **THEN** 系统 SHOULD 使用 10 分钟缓存间隔，确保获取最新影视资源

### Requirement: VIP 观影分析
系统 SHALL 为 VIP 用户提供观影数据统计分析功能。

#### Scenario: VIP 用户访问观影分析
- **WHEN** VIP 用户进入观影分析页面
- **THEN** 系统 MUST 展示观影时长、观影数量、偏好类型统计和周/月度观影报告

#### Scenario: 免费用户访问观影分析
- **WHEN** 免费用户尝试进入观影分析页面
- **THEN** 系统 MUST 跳转到 VIP 会员中心页面

### Requirement: VIP TV 版支持
系统 SHALL 为 VIP 用户提供蛋蛋不语 TV 版的下载与使用支持。

#### Scenario: VIP 用户下载 TV 版
- **WHEN** VIP 用户在会员中心点击「TV 版下载」
- **THEN** 系统 MUST 从 Supabase config 表获取 TV 版下载链接并提供安装教程

#### Scenario: 免费用户查看 TV 版入口
- **WHEN** 免费用户在会员中心查看 TV 版入口
- **THEN** 系统 MUST 显示 TV 版功能为 VIP 专属，点击跳转开通页面

### Requirement: VIP 状态刷新同步
系统 SHALL 通过刷新机制同步 VIP 状态，不依赖 Supabase Realtime 常驻订阅。

#### Scenario: 管理员后台开通后客户端刷新更新
- **WHEN** 管理员在 Supabase 修改用户 vipStatus 为 true
- **THEN** 客户端 MUST 在登录后、前台恢复、VIP 页面进入或功能鉴权前刷新 isVipUser 状态

#### Scenario: VIP 过期后客户端刷新降级
- **WHEN** 用户 vipExpireAt 到达过期时间
- **THEN** 客户端 MUST 在下次状态检查时将 isVipUser 设为 false

### Requirement: 搜索前服务端 VIP 强校验
系统 SHALL 在正式影视搜索及失败源重试前，通过无缓存服务端查询确认当前登录用户的真实 VIP 权限，不得将客户端内存中的 `isVipUser` 作为最终授权依据。

#### Scenario: 有效 VIP 发起搜索
- **WHEN** 当前登录用户在服务端满足 `vip_status=true` 且 `vip_expire_at > now()`
- **THEN** 客户端 MUST 使用包含 `vip_only=true` 的授权资源列表继续现有搜索流程

#### Scenario: 普通或过期用户伪造本地 VIP
- **WHEN** 客户端本地 `isVipUser` 被修改为 true，但服务端判定当前用户不是有效 VIP
- **THEN** 服务端 MUST 只返回普通资源
- **AND** 客户端 MUST 使用普通资源继续搜索

#### Scenario: 服务端校验超时或失败
- **WHEN** 搜索前 VIP RPC 在 3 秒内未成功返回
- **THEN** 当前搜索 MUST 降级使用普通资源
- **AND** 系统 MUST NOT 阻断搜索主流程或使用会员资源缓存
- **AND** 系统 MUST NOT 因单次失败覆盖个人中心最近一次成功的 VIP 展示状态

#### Scenario: 快速连续搜索
- **WHEN** 新搜索在旧搜索的 VIP 校验返回前开始
- **THEN** 旧校验结果 MUST NOT 启动或覆盖新搜索会话

### Requirement: 会员资源数据库授权
系统 SHALL 使用 Supabase RLS 决定 `resource` 行的可见性，并保持旧版客户端兼容。

#### Scenario: 普通或匿名客户端查询资源
- **WHEN** 匿名用户或服务端判定为非 VIP 的登录用户查询 `resource`
- **THEN** 数据库 MUST 只返回 `vip_only IS NOT TRUE` 的普通资源

#### Scenario: 旧版真实 VIP 查询资源
- **WHEN** 使用旧版客户端的有效 VIP 登录用户查询 `resource`
- **THEN** 数据库 MUST 返回普通资源和会员资源，且不要求客户端升级

### Requirement: VIP 字段写保护
系统 SHALL 阻止普通客户端修改 `profiles.vip_status`、`vip_expire_at` 和 `vip_level`，同时保留现有资料编辑和管理员调整能力。

#### Scenario: 普通用户伪造会员字段
- **WHEN** 普通登录用户通过 REST/upsert 尝试修改 VIP 字段
- **THEN** 数据库 MUST 保留原会员字段，不授予新的 VIP 权限

#### Scenario: 普通用户编辑个人资料
- **WHEN** 用户通过现有流程修改昵称、头像、简介或性别
- **THEN** 更新 MUST 正常成功，且会员字段保持不变

#### Scenario: 管理员调整 VIP
- **WHEN** 已授权管理员 RPC 或 service-role 修改会员状态
- **THEN** 数据库 MUST 允许修改并保留现有审计行为

### Requirement: VIP 管理操作记录
系统 SHALL 使用 `vip_admin_logs` 记录管理员增加时长、扣减时长和取消 VIP 的操作，并提供仅管理员可调用的分页查询接口。

#### Scenario: VIP 调整成功
- **WHEN** 管理员调整目标用户 VIP 状态成功
- **THEN** 系统 MUST 在同一数据库事务中恰好写入一条操作日志
- **AND** 日志 MUST 包含操作人、目标用户 ID、邮箱快照、操作类型、原到期时间、新到期时间和操作时间

#### Scenario: VIP 调整失败
- **WHEN** 目标用户或资料不存在，或 VIP 状态更新失败
- **THEN** 系统 MUST NOT 留下孤立操作日志

#### Scenario: 管理员查询指定用户
- **WHEN** 管理员通过邮箱查询到目标用户
- **THEN** 后台 MUST 使用目标用户 ID 加载历史记录、累计增加次数和最近一次增加时间
- **AND** 默认展示最近 5 条，并允许查看全部记录

#### Scenario: 用户没有可追溯日志
- **WHEN** 当前用户是 VIP 但 `vip_admin_logs` 中没有该用户记录
- **THEN** 后台 MUST 显示「暂无可追溯开通记录」
- **AND** 后台 MUST NOT 显示「从未开通过」或伪造历史记录

#### Scenario: 管理员查看全局记录
- **WHEN** 管理员进入 VIP 操作记录页
- **THEN** 系统 MUST 按操作时间倒序展示记录
- **AND** 支持邮箱、增加时长、扣减时长和取消 VIP 筛选
- **AND** 使用 `created_at + id` 游标分页，避免同一时间戳记录重复或遗漏

#### Scenario: 非管理员查询记录
- **WHEN** 未在 `admin_users` 中启用的登录用户调用记录查询 RPC
- **THEN** 数据库 MUST 拒绝请求

#### Scenario: 未知操作类型
- **WHEN** 客户端收到尚未识别的日志操作类型
- **THEN** 后台 MUST 显示「未知操作」并继续展示其余记录
