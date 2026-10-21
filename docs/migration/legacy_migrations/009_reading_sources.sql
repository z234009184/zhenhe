-- 已获授权：仅新增阅读书源表，不修改现有业务表和权限。
BEGIN;

CREATE TABLE public.reading_sources (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  source_url text NOT NULL UNIQUE CHECK (source_url ~ '^https?://'),
  name text NOT NULL CHECK (length(btrim(name)) > 0),
  group_name text NOT NULL DEFAULT '',
  definition jsonb NOT NULL CHECK (jsonb_typeof(definition) = 'object'),
  enabled boolean NOT NULL DEFAULT false,
  sort_order integer NOT NULL DEFAULT 0,
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT reading_source_identity CHECK (
    definition ? 'bookSourceUrl' AND
    definition ->> 'bookSourceUrl' = source_url
  )
);

COMMENT ON TABLE public.reading_sources IS '后台发布的 Legado 文本书源；客户端仅登录后只读';
COMMENT ON COLUMN public.reading_sources.definition IS '原始书源 JSON，发布前必须通过客户端兼容与真实链路验证';

CREATE FUNCTION public.bump_reading_source_version()
RETURNS trigger LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  NEW.version := OLD.version + 1;
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER reading_source_version
BEFORE UPDATE ON public.reading_sources
FOR EACH ROW EXECUTE FUNCTION public.bump_reading_source_version();

ALTER TABLE public.reading_sources ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.reading_sources FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.reading_sources TO authenticated;
GRANT ALL ON public.reading_sources TO service_role;
REVOKE ALL ON FUNCTION public.bump_reading_source_version() FROM PUBLIC, anon, authenticated;

CREATE POLICY reading_sources_authenticated_read
ON public.reading_sources FOR SELECT TO authenticated
USING (enabled = true AND (SELECT auth.uid()) IS NOT NULL);

CREATE INDEX reading_sources_published_order
ON public.reading_sources (sort_order, id) WHERE enabled = true;

COMMIT;
