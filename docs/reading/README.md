# 阅读模块实施与验收记录

更新：2026-09-25。阅读入口、独立页面、Supabase loader、账号分区、续读、书签和离线下载已接入 App。书源扩展后，云端累计启用五个不同站点；各站点的验收与限制见 `source_expansion_validation.md`。

## 使用入口与代码

“我的” → “阅读”，与音乐入口相邻。普通登录账号可用，不要求 VIP；审核模式不展示，路由也有登录和审核门禁。没有游客阅读、没有改变影视／音乐模式或播放器后端。

| 位置 | 职责 |
| --- | --- |
| `lib/app/modules/profile/views/profile_view.dart` | 阅读入口 |
| `lib/app/routes/app_pages.dart`、`app_routes.dart` | 首页、搜索、详情、阅读器、书源、离线路由 |
| `lib/app/modules/reading/bindings/` | GetX 依赖及登录门禁 |
| `lib/app/modules/reading/controllers/` | 固定账号会话、搜索、详情、阅读状态 |
| `lib/app/modules/reading/views/` | 自适应页面、正文字符位置恢复 |
| `lib/app/data/reading/` | 原始书源定义、书籍、章节、书架、位置、书签、设置和下载模型 |
| `lib/app/services/reading/` | Supabase 分页、严格静态解析、可取消 isolate、独立 HTTP、分区存储 |
| `scripts/import_reading_sources.dart` | JSON → disabled CSV 与错误报告 |
| `scripts/probe_reading_source.dart` | 真实书源和临时目录离线恢复验证 |
| `scripts/validate_reading_source.dart` | 两关键词、两本书、连续三章的真实站点验证 |
| `database/migrations/009_reading_sources.sql` | 已执行的新表及权限定义 |
| `database/migrations/010_reading_source_original_definition.sql` | 已执行的可空原始定义列 |

首期书架、设置、进度、书签、下载状态只在当前设备保存。目录为 application support 下 `reading_v1/sha256(userId)`；不存在 guest 分区。同账号新旧存储实例共享写队列，退出保存原账号快照，取消任务并隔离旧结果。离开阅读模块后下载暂停；重新进入或重启后手动继续。

正文使用章节 URL、段落和 UTF-16 字符偏移保存位置；宽度、字号、行距变化后重新排版定位。宽屏提供目录侧栏，正文最大宽度 820。支持键盘 PageUp/PageDown/空格滚动、左右方向键切章、正常系统返回；操作层复用现有导航，正文为清晰底面。

## 已建立的线上后台

已通过本机 SSH 隧道的 Supabase MCP 执行 `009_reading_sources.sql`。迁移记录为 `20260925111538 / add_reading_sources`。

- `public.reading_sources`：稳定 UUID、唯一 source_url、名称、分组、原始 definition JSONB、enabled、排序、版本、更新时间。
- 更新触发器自动递增 version，维护 updated_at；启用源有发布排序索引。
- RLS 开启；authenticated 仅 SELECT enabled=true 且 auth.uid() 非空。
- anon / PUBLIC 无权限；authenticated 无 INSERT、UPDATE、DELETE。
- service_role 仅作为后台维护角色，未写入 App；既有业务表权限未修改。

已发布「久久小说网」及四个新增站点，来源和验证日期见 `source_expansion_validation.md`。新增来源先以 disabled 导入，数据库读回规则复验通过后启用；经敏感字段检查的仓库原定义保存在 `original_definition`，实际执行规则保存在 `definition`。久久旧记录的 `original_definition` 保持 NULL。

客户端每页 200 条，按 sort_order/id 升序取全量后替换快照。成功空列表会移除已下架源；只在网络／超时失败时使用缓存。认证、权限和 schema 错误直接提示，不伪装成离线成功。正文请求使用独立 Dio，不携带 Supabase 身份、不扩大 TLS 信任。

## 后台日常维护

```sh
fvm dart run scripts/import_reading_sources.dart /path/to/sources.json /path/to/reading_sources.csv
fvm dart run scripts/probe_reading_source.dart /path/to/source.json 搜索关键词
fvm dart run scripts/validate_reading_source.dart /path/to/source.json 关键词一 关键词二
```

导入支持对象或数组、原定义与适配定义成对输入，按 bookSourceUrl 去重，统一 enabled=false。原定义与执行定义都经过敏感字段检查；拒绝项写入 `.csv.report.json`，不回显敏感原值，不覆盖已有输出。退出码 0 为全通过，2 为部分拒绝／无可导入项。

在 Supabase Studio 导入 CSV。已有 source_url 应更新原行 definition，保留 UUID；不要删除再插入。启用前运行 probe 验证搜索、详情、目录、正文以及临时目录恢复，随后将 enabled 设为 true。probe 不改变服务器、真实用户数据或发布状态。

下架将 enabled 设为 false。客户端下次成功同步后不再请求该源；书架、目录、书签和缓存仍保留。版本更新后在线重新取正文，网络失败仍可读取已保存的旧版本缓存。清理正文会先停止相关任务，只删除章节缓存，保留书架和阅读位置。

回滚优先停用新源、隐藏入口，保留表和用户文件。不要自动 DROP TABLE、删除用户数据或修改其他业务表的 RLS。首次建表 SQL 为事务；已经发布后不自动执行破坏性回滚。

## 支持范围与约束

静态 HTML/CSS、组合位置的 `:contains`／`:has`／`:eq`、兄弟选择器、`&&` 合并与 `||` 回退、基础 JSON 路径、text/textNodes/html/属性、正则替换、key/page 模板、UTF-8 与 GBK／GB2312 的 GET/POST、相对链接和有限分页。搜索支持逐源间隔及取消，HTTP 429 与已识别的占位页明确报错。每次解析在独立 isolate 中执行，5 秒超时或取消即终止。

目录最多 50 页、正文最多 10 页、单次响应最多 2 MiB；分页循环明确报错。不执行 JS、XPath、WebView、登录或验证码；不支持的必需规则显示诊断。ruleExplore 原始字段保留但首期无发现接口，不声称完整兼容 Legado。

已读自动缓存、预取下一章；主动下载按全书目录串行执行。重试复用已缓存章节，重启不自动大量下载。首期不包含云书架同步、漫画、听书、本地 TXT/EPUB、仿真翻页或跨源进度匹配。

## 验证证据与剩余验收

### 已验证

- MCP 查验真实 schema、RLS、grants、触发器、源 enabled=true / version=2。
- 数据库角色实测：authenticated + 测试 subject 可读 1 条；无 subject 为 0；事务中临时停用源后可读 0（随后 ROLLBACK，线上源保持启用）；anon SELECT、authenticated INSERT/UPDATE/DELETE 全部拒绝。
- App 配置指向的 REST 接口匿名调用返回 HTTP 401 / PostgreSQL 42501，证明新表已被 REST schema 识别且匿名被拒绝。
- 从真实数据库按 authenticated 角色取出的已发布源，通过 probe：搜索“西游记”10 条、详情成功、目录 101 章、选定章节正文 7006 字符；原文不写入仓库，临时目录书架／书签／位置／离线缓存恢复成功。
- 自动化涵盖分页 201 条、后页权限失败、空快照、网络降级、四源并发、搜索取消、快速切章、账号切换、解析超时、下载暂停／重试／恢复、缓存清理、八主题明暗与宽窄屏大字号、排版位置恢复。
- Root 媒体 Tab 和 Profile／导航组件相关回归通过；未修改媒体播放实现。
- Android Debug、macOS Debug、iOS Debug `--no-codesign` 本地构建通过。构建产生的无关 iOS 工程／CocoaPods 版本差异已移除。
- Android PELM00 通过 `adb install -r` 保留数据安装调试包成功；设备处于安全锁屏，未绕过锁屏或读取登录凭据。

具体最终命令与数量见 `validation.md`。

### 尚未计为通过

1. 五个不同站点的云端定义已按 `source_expansion_validation.md` 完成真实站点验证；站点可用性会变化，需要持续逐源复核，未通过的候选未发布。
2. **真实普通账号 JWT + App 端完整流程**尚待已解锁、已登录设备：入口 → 同步 → 搜索 → 详情 → 阅读 → 入架 → 重启续读 → 下载 → 断网读。SQL 角色验证和契约测试不替代这项。
3. 首页与阅读器的用户视觉验收、真机媒体播放打开／返回回归，以及 iOS/macOS 阅读运行体验尚待设备验收（macOS 自动化重启后获取窗口超时）；构建通过不等于这些行为通过。
4. Windows/Linux 在当前 Mac 没有构建环境，尚未触发对应 CI；不能计为通过。
