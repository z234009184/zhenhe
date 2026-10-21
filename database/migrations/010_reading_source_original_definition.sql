-- 适配定义与安全检查后的原始定义分开存储；旧记录无需迁移。
ALTER TABLE public.reading_sources
  ADD COLUMN original_definition jsonb NULL
  CHECK (original_definition IS NULL OR jsonb_typeof(original_definition) = 'object');

COMMENT ON COLUMN public.reading_sources.definition IS
  'App 实际执行的静态规则定义；启用前须完成真实链路验证';
COMMENT ON COLUMN public.reading_sources.original_definition IS
  '经敏感字段检查的适配前书源定义；原样可用的旧记录可为空';
