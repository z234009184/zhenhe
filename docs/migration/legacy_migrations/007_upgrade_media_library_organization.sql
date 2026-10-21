-- 收藏资料库：稳定首次收藏时间与标准化内容类型。
ALTER TABLE favorite
  ADD COLUMN IF NOT EXISTS favorited_at TIMESTAMP WITH TIME ZONE;

ALTER TABLE favorite
  ADD COLUMN IF NOT EXISTS content_type TEXT;

UPDATE favorite
SET favorited_at = COALESCE(updated_at, NOW())
WHERE favorited_at IS NULL;

ALTER TABLE favorite
  ALTER COLUMN favorited_at SET DEFAULT NOW();

ALTER TABLE favorite
  ALTER COLUMN favorited_at SET NOT NULL;

CREATE INDEX IF NOT EXISTS idx_favorite_uuid_favorited_at
  ON favorite(uuid, favorited_at DESC);

COMMENT ON COLUMN favorite.favorited_at IS
  '首次收藏时间；后台补全播放源时不得改写';
COMMENT ON COLUMN favorite.content_type IS
  '客户端归一后的内容类型：movie/tv/variety/anime/documentary/shortDrama/other';
