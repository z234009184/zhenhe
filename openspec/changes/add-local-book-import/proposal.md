# Proposal

## Why

阅读目前只能依赖在线书源，用户无法打开自己持有的 TXT/EPUB。需要可离线、按账号隔离且不上传云端的本地导入体验。

## What Changes

- 阅读分类增加本地书架、TXT/EPUB 导入、详情与阅读入口。
- 文件复制到当前账号私有目录，识别目录、封面、正文并复用文字阅读设置与位置恢复。
- 区分移出书架和删除导入文件，明确报告损坏、加密和不支持版式。

## Capabilities

### New Capabilities

- `local-book-reading`: 本地文件导入、解析、阅读及用户数据管理。

### Modified Capabilities

无。

## Impact

影响阅读 UI 与账号隔离存储；使用现有 file_picker、archive、xml、html、fast_gbk，不改变 Supabase 或媒体播放器。
