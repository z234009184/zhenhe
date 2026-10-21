# Design

## Context

`ReadingSource` 当前拒绝非文字类型；`ReadingSession` 和 `ReadingStore` 按文字书段落存储。`reading_sources` 已有文字客户端读取，因此不能直接插入漫画定义。现有图片依赖包含 `extended_image`。

## Goals / Non-Goals

**Goals:** 漫画源、类型化结果、独立进度/缓存、漫画界面与旧版隔离。

**Non-Goals:** 成人/付费/登录/验证码源、完整 Legado 兼容、Supabase 托管图片。

## Decisions

- 新建 `reading_media_sources`，`source_type` 为 `comic|audio`，唯一键 `(source_type,source_url)`；字段包括 `definition`、可空 `original_definition`、`enabled`、`sort_order`、`min_engine_version`、`version`、`updated_at`。仅认证用户 SELECT 已启用行，管理写入走后台。现有文字表不迁移，旧客户端不查询新表。
- `ReadingMediaSource` 只接收经静态校验的图片规则；共享现有规则解析/请求约束，但输出必须是有效 HTTP(S) 图片 URL 列表，不把图片列表当文字正文清理。图片可带经白名单校验的 Referer/User-Agent，不含认证信息。
- 书架/进度/下载使用 `ReadingStore` 的新键和独立图片目录；现有文字 JSON 不改变。漫画页位置为话 URL、图片序号和图内比例。阅读会话持有取消 token，账号切换令旧结果失效。
- 新页面复用 `ReadingColors` 和导航组件；清晰图片底面，操作栏采用现有交互层。先纵向滚动，再实现横向分页与缩放冲突处理。
- 参考 [Legado with MD3 的漫画阅读说明](https://github.com/HapeLee/legado-with-MD3/blob/main/app/src/main/assets/web/help/md/appHelp.md)：长图默认纵向滚动，横向逐页由用户切换；图片允许双指缩放。站点图片只有一页时先区分原站缺页与解析缺页，不用改变翻页方式掩盖规则错误。

## Risks / Trade-offs

- [第三方图片源限制] → 逐源实测请求条件；不可用或未经授权的源保持禁用。
- [大量图片内存与流量] → 可见页懒加载、邻近有限预取和磁盘统计/清理。
- [旧客户端兼容] → 保留文字表，媒体源独立新表。

## Migration Plan

先建立新表和权限并验证，再导入禁用源；数据库读回与新版 App 全链路通过后逐条启用。失败时停用新增源，保留用户本地书架和缓存。
