-- ==================== 数据库迁移脚本 ====================
-- 功能: 为 favorite 表添加多源支持
-- 作者: Antigravity AI
-- 日期: 2026-01-27
-- 版本: v1.0
-- =====================================================

-- 步骤1: 备份现有数据 (重要!)
CREATE TABLE IF NOT EXISTS favorite_backup AS SELECT * FROM favorite;

-- 步骤2: 添加新字段
-- 添加豆瓣ID字段 (用于去重)
ALTER TABLE favorite ADD COLUMN IF NOT EXISTS douban_id INT;

-- 添加多源信息字段 (JSONB格式存储所有播放源)
ALTER TABLE favorite ADD COLUMN IF NOT EXISTS sources JSONB;

-- 添加用户偏好源字段
ALTER TABLE favorite ADD COLUMN IF NOT EXISTS preferred_source_name TEXT;

-- 添加更新时间字段
ALTER TABLE favorite ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();

-- 步骤3: 迁移现有数据
-- 将现有的单源数据转换为多源格式
UPDATE favorite 
SET 
  sources = jsonb_build_array(
    jsonb_build_object(
      'sourceName', "sourceName",
      'sourceUrl', "sourceUrl",
      'vodId', vod_id,
      'flag', flag,
      'jxUrl', "jxUrl",
      'vodReurl', vod_reurl
    )
  ),
  preferred_source_name = "sourceName",
  updated_at = NOW()
WHERE sources IS NULL;

-- 步骤4: 添加索引和约束
-- 创建豆瓣ID + UUID的唯一约束 (防止重复收藏)
-- 注意: 只对有豆瓣ID的记录生效
CREATE UNIQUE INDEX IF NOT EXISTS idx_favorite_user_douban 
ON favorite(uuid, douban_id) 
WHERE douban_id IS NOT NULL;

-- 创建豆瓣ID索引 (加速查询)
CREATE INDEX IF NOT EXISTS idx_favorite_douban_id 
ON favorite(douban_id) 
WHERE douban_id IS NOT NULL;

-- 创建UUID索引 (如果不存在)
CREATE INDEX IF NOT EXISTS idx_favorite_uuid 
ON favorite(uuid);

-- 创建更新时间索引
CREATE INDEX IF NOT EXISTS idx_favorite_updated_at 
ON favorite(updated_at DESC);

-- 步骤5: 添加触发器 (自动更新 updated_at)
CREATE OR REPLACE FUNCTION update_favorite_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_favorite_updated_at ON favorite;
CREATE TRIGGER trigger_favorite_updated_at
BEFORE UPDATE ON favorite
FOR EACH ROW
EXECUTE FUNCTION update_favorite_updated_at();

-- 步骤6: 添加注释
COMMENT ON COLUMN favorite.douban_id IS '豆瓣ID,用于影片去重和匹配';
COMMENT ON COLUMN favorite.sources IS '所有播放源信息,JSONB格式存储';
COMMENT ON COLUMN favorite.preferred_source_name IS '用户偏好的播放源名称';
COMMENT ON COLUMN favorite.updated_at IS '最后更新时间';

-- ==================== 验证脚本 ====================
-- 执行完上述迁移后,运行以下查询验证数据

-- 查看表结构
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_name = 'favorite'
ORDER BY ordinal_position;

-- 查看迁移后的数据样本
SELECT 
  uuid,
  vod_name,
  douban_id,
  preferred_source_name,
  jsonb_array_length(sources) as source_count,
  updated_at
FROM favorite
LIMIT 5;

-- 验证唯一约束是否生效
SELECT indexname, indexdef
FROM pg_indexes
WHERE tablename = 'favorite';

-- ==================== 回滚脚本 (如需回滚) ====================
/*
-- 警告: 执行此脚本将回滚所有更改!

-- 删除新增的索引和触发器
DROP TRIGGER IF EXISTS trigger_favorite_updated_at ON favorite;
DROP FUNCTION IF EXISTS update_favorite_updated_at();
DROP INDEX IF EXISTS idx_favorite_user_douban;
DROP INDEX IF EXISTS idx_favorite_douban_id;
DROP INDEX IF EXISTS idx_favorite_updated_at;

-- 删除新增的列
ALTER TABLE favorite DROP COLUMN IF EXISTS douban_id;
ALTER TABLE favorite DROP COLUMN IF EXISTS sources;
ALTER TABLE favorite DROP COLUMN IF EXISTS preferred_source_name;
ALTER TABLE favorite DROP COLUMN IF EXISTS updated_at;

-- 如果需要恢复数据
-- TRUNCATE TABLE favorite;
-- INSERT INTO favorite SELECT * FROM favorite_backup;
*/

-- ==================== 执行完成提示 ====================
-- 迁移完成! 请检查以下内容:
-- 1. ✅ favorite 表新增了 douban_id, sources, preferred_source_name, updated_at 字段
-- 2. ✅ 现有数据已迁移为多源格式
-- 3. ✅ 唯一约束和索引已创建
-- 4. ✅ 自动更新触发器已设置
-- 5. ✅ 备份表 favorite_backup 已创建

SELECT '✅ 数据库迁移完成!' AS status;
