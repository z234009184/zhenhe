-- 旧 short_video 模块已移除，当前 shortplay 不使用以下三张表。
-- 2026-11-13 用户明确授权删除指定表且不做备份。
-- 先更新客户端：旧短剧历史按剧名进入新版搜索；保留 watch_progress 与模型兼容字段。
-- 不使用 CASCADE：出现未审计的外部依赖时整笔事务失败。
-- 回滚仅能按 000_baseline.sql 重建旧结构；本次不备份，已删除配置数据不可恢复。
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';
DROP TABLE IF EXISTS
  public.short_drama_follows,
  public.short_drama_sources,
  public.short_drama_parsers
RESTRICT;
COMMIT;
