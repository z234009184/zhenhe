# 书源扩展验收记录

验证日期：2026-09-25。站点可用性会变化；下表记录本次从真实站点到数据库读回定义的结果，不代表长期保证。测试仅输出书名、作者、章节数与长度，不保存第三方正文或凭据。

| 云端启用来源 | 规则适配 | 两次搜索与两本书 | 目录与正文 | 数据库读回／离线恢复 |
| --- | --- | --- | --- | --- |
| 久久小说网 `https://www.aijjxs.com` | 沿用原定义 | 原有来源回归：“西游记”10 条 | 101 章，所选正文 7006 字 | 通过／通过 |
| 五八书阁 `http://m.5859ycdh.com` | 静态 POST、下一页 CSS、`data-src` 回退 | “西游记”100 条，“三体”100 条；《西游记中的权谋》《从三体逃到超神》，作者分别为少轻王、刘皇叔呀 | 118／597 章；各连续三章均有正文；《西游记中的权谋》一章跨多个内页 | 通过／通过 |
| 格格党 `http://www.qodown.com` | `:has` 跳过表头、目录翻页、正文内页 | “诡秘：序列战争”“诡秘之主：星之彩”各 1 条，详情作者分别为伊芙蕾妮、森火地岩 | 115／88 章；各连续三章；首章验证了“下一页”与“下一章”的边界 | 通过／通过 |
| 抖音小说 `https://www.douyinxs.com` | `:has` 与 `:contains` 组合、同名链接去重、关键词最短 10 字、搜索间隔 120 秒 | “从低魔世界归来，先做人工智能”1 条；“巫师：从骑士呼吸法开始肝经验”20 条；选中《从低魔世界归来，先做人工智能》《巫师：开局获得传承之一》，作者分别为吴杰超、沉默的流浪狗 | 701／867 章；各连续三章并读取内分页 | 通过／通过 |
| 瀚海书阁 `https://www.ingml.cc` | 从静态 `onclick` 属性提取字面量 URL、不执行脚本；作者精确选择器与目录翻页 | “三体”4 条、“诡秘”15 条；《人在三体：面壁之后我开创了收容会！》《诡秘之海》，作者分别为夜色黑凉、质检员老叔 | 225／200 章；各连续三章 | 通过／通过 |

五个站点均在 `public.reading_sources` 中为 `enabled=true`。四个新增来源均先禁用导入，数据库读回新版定义后重跑两关键词、两本书与连续三章，才启用。`original_definition` 保存通过敏感字段检查的源仓库定义；久久旧记录保持 NULL。新增来源的 `definition` 使用 `:has` 或 `||` 等新版语法，客户端仓库逐条拒绝不支持的行，保留可用源。`ReadingSupabaseLoader` 的登录态分页行为由测试验证；本次没有可用的真实登录设备会话，因此“登录 App 实际同步、真实断网操作”和旧版安装包的设备验证仍需设备验收。

五八书阁和格格党仅提供可用 HTTP 地址。项目现有 Android cleartext 与 Apple ATS 配置允许请求；第三方请求由独立 Dio 发出，不附带 Supabase 凭据。HTTP 搜索词会以明文传输，这是这两站的客观限制。

未发布候选：手机小说的共享定义含 Cookie 与登录字段，去除凭据后搜索没有返回规则所需的书籍列表；00shu、得奇、77 读书从当前网络超时；速读古搜索返回服务端运行时错误；免费小说和霹雳书屋返回浏览器挑战页；少年小说正文依赖脚本解码；有度中文正文依赖脚本字体替换；黄金屋搜索返回浏览器检查页。以上均未计入五个可用站点。

回滚优先将本批四个 `source_url` 的 `enabled` 置为 `false`，保留书架与缓存；恢复只需重新验证后启用。`010_reading_source_original_definition.sql` 仅新增可空字段，不改变既有数据或 RLS，回滚时可保留该字段而无需删表或清空用户数据。站点规则失效时逐源停用，不更新久久定义。

## 自动验证与尚未完成的设备验收

- `fvm flutter test --no-pub test/app/services/reading test/app/modules/reading`：阅读相关 60 项通过，包含 HTTP 429 与同源并发间隔回归测试。
- 目标目录 `fvm dart analyze` 无诊断；全项目 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` 退出码 0，本次目标文件无新增诊断。`openspec validate expand-reading-source-compatibility --strict` 和 `git diff --check` 通过。
- Android Debug、iOS Debug `--no-codesign`、macOS Debug 本地构建通过。Apple 构建生成的无关工程差异已恢复；没有修改现有签名或平台网络权限。
- 真实库复核：5 个启用站点、4 条含原始定义；RLS 开启，唯一策略为 authenticated 读取启用来源，客户端授权只有 authenticated SELECT。迁移记录为 `20260925111538 / add_reading_sources` 与 `20260925132707 / add_reading_source_original_definition`。
- 登录 App 的真实同步、实际断网切换、旧安装包读取新定义、Android／iOS／macOS 设备交互和 Windows／Linux CI 本次未执行，不能计为通过。静态规则测试与构建不替代这些运行验收。
