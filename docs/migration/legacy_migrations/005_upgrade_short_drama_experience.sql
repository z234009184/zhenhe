-- ============================================================
-- 短剧数据源、解析器与追剧升级
--
-- 使用方法：Supabase Dashboard -> SQL Editor 执行。
-- 注意：本迁移不写入真实第三方 key。请在 Dashboard 中维护
-- short_drama_parsers.static_query / short_drama_sources.static_query。
-- ============================================================

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TABLE IF NOT EXISTS short_drama_parsers (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  adapter TEXT NOT NULL DEFAULT 'json_url',
  endpoint TEXT NOT NULL,
  http_method TEXT NOT NULL DEFAULT 'GET'
    CHECK (http_method IN ('GET', 'POST')),
  static_query JSONB NOT NULL DEFAULT '{}'::jsonb,
  request_headers JSONB NOT NULL DEFAULT '{}'::jsonb,
  input_location TEXT NOT NULL DEFAULT 'query'
    CHECK (input_location IN ('query', 'body')),
  input_field TEXT NOT NULL DEFAULT 'url',
  success_code_path TEXT NOT NULL DEFAULT 'code',
  success_values JSONB NOT NULL DEFAULT '[200]'::jsonb,
  result_url_path TEXT NOT NULL DEFAULT 'url',
  timeout_ms INTEGER NOT NULL DEFAULT 15000 CHECK (timeout_ms BETWEEN 1000 AND 60000),
  is_enabled BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE short_drama_sources
  ADD COLUMN IF NOT EXISTS code TEXT,
  ADD COLUMN IF NOT EXISTS adapter TEXT DEFAULT 'maccms_v10_json',
  ADD COLUMN IF NOT EXISTS endpoint TEXT,
  ADD COLUMN IF NOT EXISTS static_query JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS request_headers JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS page_size INTEGER NOT NULL DEFAULT 20,
  ADD COLUMN IF NOT EXISTS parser_id BIGINT REFERENCES short_drama_parsers(id),
  ADD COLUMN IF NOT EXISTS resolve_mode TEXT NOT NULL DEFAULT 'ifNeeded',
  ADD COLUMN IF NOT EXISTS failure_threshold INTEGER NOT NULL DEFAULT 2,
  ADD COLUMN IF NOT EXISTS cooldown_seconds INTEGER NOT NULL DEFAULT 300,
  ADD COLUMN IF NOT EXISTS request_timeout_ms INTEGER NOT NULL DEFAULT 20000,
  ADD COLUMN IF NOT EXISTS genre_aliases JSONB NOT NULL DEFAULT '[]'::jsonb;

UPDATE short_drama_sources
SET code = COALESCE(NULLIF(code, ''), 'legacy-' || id::text),
    endpoint = COALESCE(NULLIF(endpoint, ''), base_url)
WHERE code IS NULL OR code = '' OR endpoint IS NULL OR endpoint = '';

ALTER TABLE short_drama_sources ALTER COLUMN code SET NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_short_drama_sources_code
  ON short_drama_sources(code);
CREATE INDEX IF NOT EXISTS idx_short_drama_sources_enabled_priority
  ON short_drama_sources(is_enabled, priority);

ALTER TABLE short_drama_sources DROP CONSTRAINT IF EXISTS short_drama_sources_resolve_mode_check;
ALTER TABLE short_drama_sources
  ADD CONSTRAINT short_drama_sources_resolve_mode_check
  CHECK (resolve_mode IN ('always', 'ifNeeded', 'never'));

ALTER TABLE short_drama_sources DROP CONSTRAINT IF EXISTS short_drama_sources_page_size_check;
ALTER TABLE short_drama_sources
  ADD CONSTRAINT short_drama_sources_page_size_check
  CHECK (page_size BETWEEN 1 AND 100);

DROP TRIGGER IF EXISTS trigger_short_drama_parsers_updated_at ON short_drama_parsers;
CREATE TRIGGER trigger_short_drama_parsers_updated_at
BEFORE UPDATE ON short_drama_parsers
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trigger_short_drama_sources_updated_at ON short_drama_sources;
CREATE TRIGGER trigger_short_drama_sources_updated_at
BEFORE UPDATE ON short_drama_sources
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

ALTER TABLE short_drama_parsers ENABLE ROW LEVEL SECURITY;
ALTER TABLE short_drama_sources ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "short drama parsers are publicly readable" ON short_drama_parsers;
CREATE POLICY "short drama parsers are publicly readable"
ON short_drama_parsers FOR SELECT
TO anon, authenticated
USING (is_enabled = true);

DROP POLICY IF EXISTS "short drama sources are publicly readable" ON short_drama_sources;
CREATE POLICY "short drama sources are publicly readable"
ON short_drama_sources FOR SELECT
TO anon, authenticated
USING (is_enabled = true);

REVOKE INSERT, UPDATE, DELETE ON short_drama_parsers FROM anon, authenticated;
REVOKE INSERT, UPDATE, DELETE ON short_drama_sources FROM anon, authenticated;
GRANT SELECT ON short_drama_parsers TO anon, authenticated;
GRANT SELECT ON short_drama_sources TO anon, authenticated;

CREATE TABLE IF NOT EXISTS short_drama_follows (
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  content_key TEXT NOT NULL,
  source_code TEXT NOT NULL,
  vod_id TEXT NOT NULL,
  title TEXT NOT NULL,
  poster TEXT,
  remarks TEXT,
  episode_count INTEGER NOT NULL DEFAULT 0,
  snapshot JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, content_key)
);

CREATE INDEX IF NOT EXISTS idx_short_drama_follows_user_updated
  ON short_drama_follows(user_id, updated_at DESC);

DROP TRIGGER IF EXISTS trigger_short_drama_follows_updated_at ON short_drama_follows;
CREATE TRIGGER trigger_short_drama_follows_updated_at
BEFORE UPDATE ON short_drama_follows
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

ALTER TABLE short_drama_follows ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "users manage own short drama follows" ON short_drama_follows;
CREATE POLICY "users manage own short drama follows"
ON short_drama_follows FOR ALL
TO authenticated
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON short_drama_follows TO authenticated;

-- watch_progress 可能由另一个变更创建；存在时增加稳定来源字段。
DO $$
BEGIN
  IF to_regclass('public.watch_progress') IS NOT NULL THEN
    ALTER TABLE watch_progress
      ADD COLUMN IF NOT EXISTS short_drama_source_code TEXT;
  END IF;
END;
$$;

COMMENT ON TABLE short_drama_parsers IS '客户端直连短剧解析器配置；凭证为公开客户端凭证';
COMMENT ON COLUMN short_drama_sources.base_url IS '旧客户端兼容字段，本变更不删除';
COMMENT ON COLUMN short_drama_sources.parse_url IS '旧客户端兼容字段，本变更不删除';
COMMENT ON COLUMN short_drama_sources.genre_aliases IS '题材映射数组，例如 [{"label":"都市","keywords":["都市日常"]}]';

-- 回滚：先恢复旧版客户端使用的 base_url/need_parse/parse_url，再执行：
-- DROP TABLE IF EXISTS short_drama_follows;
-- DROP TABLE IF EXISTS short_drama_parsers;
-- 新增 source/watch_progress 列刻意保留，避免回滚时丢失数据。
