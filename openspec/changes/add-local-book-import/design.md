# Design

## Context

现有 `ReadingStore` 为用户 ID 哈希分区，文字排版由阅读器持有。项目已有 file_picker 11.0.3、archive 4.0.9、xml 6.6.1、html 0.15.6 和 fast_gbk。

## Goals / Non-Goals

**Goals:** 文件导入、账户隔离、TXT/EPUB 章节解析及现有文字阅读体验。

**Non-Goals:** 云端同步、DRM、固定版式、Web 或系统扫描整盘文件。

## Decisions

- 文件选择后流式复制到 `reading_v1/<user-hash>/imports/`，以 SHA-256 内容身份去重，索引使用独立 `localBooks` 键；不修改旧文字 `library` 格式。删除导入文件须显式确认，普通移出书架不删除文件。
- TXT 优先按 BOM/UTF-8 解码，失败尝试 GBK；标题规则识别章节，无匹配时生成连续正文片段。使用逻辑段落位置以承接现有分页/滚动模式。
- 参考 [Legado with MD3 的本地书籍故障说明](https://github.com/HapeLee/legado-with-MD3/blob/main/app/src/main/assets/web/help/md/appHelp.md)：目录识别失败和编码误判都要有明确恢复路径。首期提供手动选择编码与“按全文阅读”的降级入口，不能因为目录为空拒绝打开 TXT。
- EPUB 使用 ZIP 中的 container.xml→OPF manifest/spine→导航/正文读取顺序，内嵌资源只从受控归档访问；拒绝路径穿越、压缩炸弹、脚本、外部资源、加密与固定版式。正文转换为安全的段落/图片结构，明确提示无法表示的内容。
- 导入与解析在可取消后台任务执行；账号变化即失效，不把旧任务结果写入新账号。

## Risks / Trade-offs

- [编码误判] → 允许用户选择编码重新解析，原文件保留。
- [EPUB 复杂格式] → 首期限定可重排格式，明确错误而不静默丢章节。
- [大文件内存] → 流式复制、解析配额和离线临时目录清理。

## Migration Plan

仅新增存储键和目录，旧书架原样读取。失败时移除本地分类入口与新解析代码，保留已导入文件供恢复；不清除用户数据。
