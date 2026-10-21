# Design

## Context

参见 proposal.md。入口位于 `lib/app/modules/profile/views/profile_view.dart` 音乐卡片之后；路由由 app_pages.dart 注册。AppSession 已监听 Supabase auth 并在退出时返回登录页，阅读模块仍须独立监听身份失效，不能只依赖页面销毁。

## Goals / Non-Goals

实现用户批准的完整首期，按来源验证、引擎、页面、离线分批验收。不修改播放器或旧用户数据，不引入 Kotlin 内核或新的原生插件。

## Decisions

- 复用 html 0.15.6 解析 DOM、Dio 5.11.0 请求、crypto 3.0.7 生成稳定目录标识、path_provider 2.1.6 获取应用目录；不直接移植 Android 阅读引擎。
- 独立 Dio 实例仅用于不受信任的第三方书源，无 App 认证拦截器、无 TLS 放宽、无响应日志。限制超时、响应大小及分页次数；每个操作拥有取消标识。
- 解析规则明确限定为静态子集。原始 JSON 完整保存，未支持字段中涉及执行的规则拒绝启用，不能把规则当代码执行。JavaScript、XPath、登录、Cookie 和 WebView 源不纳入首期。
- 本地使用版本化 JSON 元数据和独立正文文件，根目录按 user ID 的 SHA256 分区；串行原子写入，缓存与书架分离。相比全平台 SQLite，避免新增桌面插件及迁移依赖。
- 控制器固定捕获 user ID，监听 auth 变化并失效所有任务；每次异步写入前校验身份和 generation。阅读位置采用章节 URL、段落索引与段内字符偏移，排版变化后恢复同一段落。
- 搜索最多 4 个并发 worker，结果渐进展示；章节分页去重和环路检测。缓存 key 包含 source ID、版本和章节 URL；目录保留稳定 URL，不用数组下标作为身份。
- Supabase 新表 reading_sources：id UUID、source_url 唯一、name、group_name、definition JSONB、enabled 默认 false、sort_order、version、updated_at。仅 authenticated SELECT enabled=true；anon 和 authenticated 无写权限。元数据更新触发 version 和 updated_at 更新。
- 导入工具输出后台可导入 CSV，拒绝带 Cookie/Authorization 的源；不将源包凭据写入仓库。候选真实源只存脱敏元信息，测试正文使用自编短句。
- 路由入口复用现有审核门禁，不修改审核开关；所有已登录普通用户可以使用。深色正文独立于 App 配色，宽屏限制排版宽度。

## Risks / Trade-offs

- 真实站点失效或反爬 → 先以一个已验证站点贯通；另外两个站点持续补齐，不阻塞 UI；不声称未验证源已兼容。
- 源仓库 JSON 含登录凭据 → 只输出名称、支持状态和字段名，不保存凭据到项目。
- 数据库及真机验收需要外部动作 → SQL 和功能先做到可审查，权限执行和设备验收分别记录，不虚报完成。
- 首期本地存储随卸载丢失 → 明示不提供云同步；保留未来按账号迁移的 schemaVersion。

## Migration Plan

2026-09-25 通过 SSH 本地隧道和 Supabase MCP 只读确认 public.reading_sources 不存在，resource/profiles 已启用 RLS。迁移采用 009，先审查 SQL，再执行已确认范围。发布先导入 disabled 数据，真实验证通过再启用。回滚关闭入口并停用新书源，保留账号数据与新表，不自动删表。

## 已批准的链路补齐

由 Supabase loader 分页读取 enabled 源，仅网络故障回退缓存。阅读会话捕获账号、订阅 auth 并取消所有任务；解析使用可终止 isolate。下载单任务串行，进程重启恢复为暂停状态。书源更新优先新版本缓存，离线可回退旧正文；下架不再发起网络请求。

## 阅读体验升级

阅读语义色与主题强调色分离；玻璃限于交互层。阅读器使用独立 Scaffold，工具栏覆盖显示且不改变正文视口，不改变系统全屏。分页按 TextPainter 实际行度量生成，分页与滚动共享章节、段落和字符锚点；页码不持久化。异步布局按批次让出 UI，销毁或重排通过 generation 取消，旧 painter 对称释放。旧设置缺少 readingMode 默认 paged，保留其余字段。跨章失败保留原文，上一章定位末页；减少动态效果关闭切换动画。先交付首页和阅读器样板供用户验收，再扩展辅助页面；测试与设备视觉证据分开记录。
