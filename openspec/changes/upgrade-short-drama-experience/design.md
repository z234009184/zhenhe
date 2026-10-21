## Context

当前 `ShortDramaService` 直接读取 `short_drama_sources`，为所有启用源并发追加 `ac=detail&pg`，再把 `parse_url` 写进 `MovieDetailEntity.jxUrl`。这使推荐首屏一次携带整页剧集、配置凭证进入客户端实体与历史快照，多源结果也会混合质量。`ShortVideoController` 负责聚合分页，`ShortDramaPlayerController` 负责解析、`video_player` 生命周期、定时关闭和历史写入；`short_video_view.dart` 与 `short_drama_episode_view.dart` 又各自实现一套相似播放 UI。

已对目标第三方接口做只读验证：轻列表约 4.7 KB/20 条，整页详情约 140 KB，三个 ID 批量详情约 28 KB；CMS 支持标准 MacCMS V10 JSON 的分页、`ids`、`wd` 和 `h=24`，播放字段为需要解析的令牌，解析成功返回 JSON `code=200` 与 `url`。海报 URL 含 HTML 实体且内容为 HEIF/HEIC。

约束包括 Flutter 3.44.6、iOS 13/Android 24、多端布局、现有 `PlaybackSleepTimer`/`MediaPlaybackCoordinator`、用户观看历史兼容和工作区中的音乐功能未提交修改。

## Goals / Non-Goals

**Goals:**

- 让同一 App 版本通过 Supabase 配置切换 MacCMS V10 源和 JSON 解析接口。
- 以单一主源服务当前会话，在网络或协议失败时按优先级切换备用源。
- 将目录、详情和解析拆分，减少首屏数据与过期播放地址持久化。
- 为登录用户提供受 RLS 隔离的短剧追剧，并继续复用观看历史和续播。
- 提供推荐、剧场、追剧三种页面以及共享、主题化、响应式播放表面。

**Non-Goals:**

- 不支持非 MacCMS V10 的任意 CMS 脚本执行；新协议需要新增显式 adapter。
- 不隐藏客户端直连凭证，不引入 Edge Function、自建服务或新的 Flutter 依赖。
- 不加入点赞、评论、画中画、DLNA、离线下载或新的播放器后端。

## Decisions

### 1. 配置拆分为源与解析器

`short_drama_sources` 保存 CMS adapter、endpoint、静态 query/header、解析策略、题材别名、优先级和容灾参数；`short_drama_parsers` 保存请求方法、令牌位置、成功码路径和值、结果 URL 路径。源通过 `parser_id` 绑定解析器。相比继续把 `parse_url` 拼在源表中，拆分后一个解析器可被多个源复用，接口字段变化也无需发版。

客户端只读两表，写权限保留给 service role。由于用户明确选择客户端直连，配置 key 被视为可提取的客户端凭证；Dio 日志过滤、历史、分享和错误上下文仍必须脱敏。

### 2. 仓储统一数据协议

新增仓储状态所有者，负责配置、请求适配、标准化模型、当前源、失败计数和详情缓存。页面只使用 `ShortDramaSummary`、`ShortDramaDetail`、`ShortDramaPage`，播放器只向仓储请求当前集地址。旧 `ShortDramaService` 保留兼容 facade，避免一次性破坏现有调用和测试。

推荐流先取轻列表，再按三条一组请求详情；剧场、今日更新和搜索取完整详情。解析只在播放初始化时进行，结果不进入实体序列化。请求使用独立 `CancelToken` 与 generation，旧请求即使返回也不能覆盖新页或新集。

### 3. 主源容灾而非聚合

启用源按 `priority` 排序，首次使用最高优先级。列表、详情或解码连续失败达到配置阈值后，将该源放入会话级冷却并切换下一源；不会把多个源同时合并。解析或播放失败时先重试当前源，随后在备用源按标准化剧名精确搜索并检查剧集索引，匹配失败则显示错误而不播放相似内容。

本地只缓存最近一次成功配置和详情，不把健康状态写回 Supabase，避免匿名客户端修改公共运行状态。

### 4. 追剧使用独立表

通用 `FavoriteService` 会向普通影视源补全并固定跳转普通详情页，因此不复用。`short_drama_follows` 以 `user_id, content_key` 唯一，保存稳定源 code、CMS ID、展示快照和时间戳；RLS 只允许当前认证用户访问本人数据。游客不写本地追剧，点击时进入登录页。

`MovieDetailEntity` 增加可序列化 `shortDramaSourceCode`。新短剧不再把 parser 配置写进 `jxUrl`；旧历史没有 source code 时使用旧字段或按名称从主源恢复。现有 `Routes.SHORT_DRAMA_EPISODE` 同时接受新类型化参数和旧实体/Map。

### 5. 一个播放器表面、两种竖滑语义

`ShortDramaPlayerController` 继续唯一拥有 `VideoPlayerController`、定时关闭、历史和媒体会话。共享播放表面通过 presentation 参数区分推荐流与完整剧集：推荐流竖滑换剧，完整页竖滑换集。切换顺序保持“暂停 -> 移除监听 -> dispose -> 清引用”，并由 generation 使旧解析、初始化、完成回调失效。

手机使用全屏沉浸布局；宽度大于等于 600 时将 9:16 播放表面限制在合理宽度并展示侧栏。播放区保持黑色高对比度，剧场、追剧、弹层和状态页使用 `AppColors` 适配亮/暗模式。

## Risks / Trade-offs

- [客户端配置 key 可被提取] → 不在仓库硬编码，限制 Supabase 写权限并过滤所有短剧请求/响应日志；若未来需要秘密凭证再迁移 Edge Function。
- [第三方 CMS/解析协议或额度变化] → adapter 显式校验、主备容灾、后台启停和清晰错误状态；不把外部 SLA 当作已保证能力。
- [HEIC 在部分 Android 版本不可解码] → 规范化 `&amp;`，统一图片组件失败时显示主题渐变占位，不阻塞播放。
- [快速滑动导致原生播放器竞争] → 单播放器所有权、请求取消、generation 和对称释放；不预创建下一播放器。
- [源切换后 CMS ID 不一致] → 历史/追剧优先使用名称型 `content_key`，备用源仅接受精确名称与有效集数。
- [大改与现有音乐改动冲突] → 修改限定在短剧、历史实体和数据库迁移，不格式化或纳入音乐模块文件。

## Migration Plan

1. 新增数据库迁移：创建 parser/follow 表、RLS、触发器并为 source/watch_progress 增加兼容字段；不写入真实第三方 key。
2. 在 Supabase Dashboard 录入解析器和主源配置，同时保留旧 `base_url/need_parse/parse_url`。
3. 发布兼容新旧配置的客户端；配置缺失时使用旧表字段，Supabase 暂时失败时使用最近一次成功配置。
4. 先运行数据与 Widget 测试，再验证 Android、iOS、macOS 构建及 iOS/Android 真机播放。
5. 回滚时在 Supabase 禁用新源或恢复旧优先级；本次不删除旧列和旧历史，因此旧客户端仍可工作。

## Open Questions

无。第三方内容授权、调用额度和长期可用性由运营侧在上线前确认，不作为客户端实现假设。
