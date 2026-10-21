# 媒体书源候选与验证（2026-09-26）

媒体源与文字源分表；`reading_media_sources` 只接收 `comic` / `audio`。源仓库的 RSS 规则并非章节图片或音频规则，本批不导入该表。合集仅用于发现候选，不批量发布未经核验的定义。

| 候选 | 类型 | 原定义 | 处理与结果 |
| --- | --- | --- | --- |
| 图库漫画 | 漫画 | [源仓库 7373](https://www.yckceo.com/yuedu/shuyuan/content/id/7373.html) | 去掉原定义中仅拼接 `<img>` 标签的 JS，改为静态提取 `data-original`；原定义未复制到云端。云端 UUID `972318a1-8548-4853-8da3-37df840fa82c`，已启用，记录版本 3，最低引擎版本 2。 |
| 包子漫画 | 漫画 | [源仓库 7860](https://www.yckceo.com/yuedu/shuyuan/content/id/7860.html) | 发布者提示站点防御和域名拼接，正文与目录含 JS；未导入。 |
| 天脉漫画 | 漫画 | [源仓库 7779](https://www.yckceo.com/yuedu/shuyuan/content/id/7779.html) | 搜索包含未支持的请求 JS，正文需脚本提取，发布者提示目录可能乱序或不全；未导入。 |
| 听友FM | 有声 | [源仓库 7773](https://www.yckceo.com/yuedu/shuyuan/content/id/7773.html) | 原定义明确要求 WebView 渲染音频地址；当前音频直链链路不能运行，未导入。 |
| UAA 有声 | 有声 | [源仓库 5530](https://www.yckceo.com/yuedu/shuyuan/content/id/5530.html) | 原定义携带认证令牌且需脚本生成章节请求；拒绝分发原定义，未导入。 |
| LibriVox | 有声 | [官方 API](https://librivox.org/api/info) | 公开音频 API 可按作品 ID 返回章节直链；当前标题搜索仅在完整标题样本上有结果，且 Danbo 有声页面与播放闭环未完成，暂不发布。 |

## 图库漫画规则验收

规则文件：`docs/reading/media_sources/tuku_comic.json`。先禁用导入 Supabase，按 `(source_type, source_url)` 去重；数据库读回定义后执行 `fvm dart run scripts/validate_reading_media_source.dart /tmp/danbo_tuku_readback.json 火影 海贼`。两个关键词各返回 21 条，两部作品的详情名称准确；目录分别为 810、1034 话；各取前三话得到图片数 `[96, 96, 104]` 与 `[104, 100, 100]`。首张图片 HTTP 响应为图片格式；完整图片写入独立账号临时缓存后可读，另一账号不可读。验证脚本结束时删除临时缓存。

这证明规则、请求头、目录顺序、图片提取及本地缓存的自动链路。RLS 已核验：模拟已登录角色可读取启用源，`anon` 无表读取权限，`authenticated` 无增删改权限。macOS Debug 构建通过。登录 App 的实际界面、按话批量下载、断网续读和目标设备手势仍需设备验收；不能记为已通过。回滚方式是停用该源，不删除本地书架或图片缓存。
