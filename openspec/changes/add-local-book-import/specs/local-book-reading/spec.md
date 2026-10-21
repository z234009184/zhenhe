# Spec Delta

## Purpose

允许已登录用户导入自己持有的 TXT 和可重排 EPUB，在本机账号分区内离线阅读与恢复位置，不要求在线书源或上传个人文件。

## ADDED Requirements

### Requirement: 本地导入与隔离
系统 SHALL 通过文件选择导入 TXT/EPUB 到当前账号私有目录，按内容去重，不上传云端；移出书架与删除文件必须区分。

#### Scenario: 重复导入
- **WHEN** 同一账号再次导入完全相同的文件
- **THEN** 复用既有条目与阅读位置，不复制第二份文件

#### Scenario: 切换账号
- **WHEN** 用户切换登录账号
- **THEN** 新账号看不到原账号文件，原账号重新登录后可恢复

### Requirement: TXT 与 EPUB 阅读
系统 SHALL 支持 TXT 常见中文编码和无 DRM 的可重排 EPUB 2/3，提供目录、正文、排版设置和断点续读。

#### Scenario: 未识别章节
- **WHEN** TXT 未匹配章节标题
- **THEN** 仍以连续正文提供阅读

#### Scenario: 不支持的 EPUB
- **WHEN** EPUB 加密、固定版式或损坏
- **THEN** 明确提示并保留原文件，不展示空白成功页
