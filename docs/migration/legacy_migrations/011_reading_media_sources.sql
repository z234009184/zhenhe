-- 漫画／有声源独立于旧版文字客户端读取的 reading_sources。
BEGIN;

CREATE TABLE public.reading_media_sources (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  source_type text NOT NULL CHECK (source_type IN ('comic', 'audio')),
  source_url text NOT NULL CHECK (source_url ~ '^https?://'),
  name text NOT NULL CHECK (length(btrim(name)) > 0),
  group_name text NOT NULL DEFAULT '',
  definition jsonb NOT NULL CHECK (jsonb_typeof(definition) = 'object'),
  original_definition jsonb NULL CHECK (
    original_definition IS NULL OR jsonb_typeof(original_definition) = 'object'
  ),
  enabled boolean NOT NULL DEFAULT false,
  sort_order integer NOT NULL DEFAULT 0,
  min_engine_version integer NOT NULL DEFAULT 1 CHECK (min_engine_version > 0),
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT reading_media_source_identity CHECK (
    definition ? 'bookSourceUrl' AND definition ->> 'bookSourceUrl' = source_url
  ),
  CONSTRAINT reading_media_source_unique UNIQUE (source_type, source_url)
);

COMMENT ON TABLE public.reading_media_sources IS '后台发布的漫画和有声书源；客户端仅登录后读取已启用源';
COMMENT ON COLUMN public.reading_media_sources.definition IS '客户端实际执行的已校验规则';
COMMENT ON COLUMN public.reading_media_sources.original_definition IS '经敏感字段核查后可选保留的原始定义';

CREATE TRIGGER reading_media_source_version
BEFORE UPDATE ON public.reading_media_sources
FOR EACH ROW EXECUTE FUNCTION public.bump_reading_source_version();

ALTER TABLE public.reading_media_sources ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.reading_media_sources FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.reading_media_sources TO authenticated;
GRANT ALL ON public.reading_media_sources TO service_role;

CREATE POLICY reading_media_sources_authenticated_read
ON public.reading_media_sources FOR SELECT TO authenticated
USING (enabled = true AND (SELECT auth.uid()) IS NOT NULL);

CREATE INDEX reading_media_sources_published_order
ON public.reading_media_sources (source_type, sort_order, id) WHERE enabled = true;

COMMIT;
