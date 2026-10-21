-- 先执行 migrations/005_upgrade_short_drama_experience.sql。
-- 再在 Supabase SQL Editor 中复制本模板，并把占位符替换为运营方提供的值。
-- 不要把替换后的真实凭证提交到代码仓库。

INSERT INTO short_drama_parsers (
  code,
  name,
  endpoint,
  http_method,
  static_query,
  input_location,
  input_field,
  success_code_path,
  success_values,
  result_url_path,
  timeout_ms,
  is_enabled
) VALUES (
  'yynb-primary',
  'YYNB 主解析器',
  'https://json.cfysoft.cc/api/',
  'GET',
  jsonb_build_object('key', '1e42acb99d3cdc5cf8d1ece52cd1623a'),
  'query',
  'url',
  'code',
  '[200]'::jsonb,
  'url',
  15000,
  true
)
ON CONFLICT (code) DO UPDATE SET
  name = EXCLUDED.name,
  endpoint = EXCLUDED.endpoint,
  static_query = EXCLUDED.static_query,
  is_enabled = EXCLUDED.is_enabled;

INSERT INTO short_drama_sources (
  code,
  name,
  adapter,
  endpoint,
  static_query,
  parser_id,
  resolve_mode,
  page_size,
  priority,
  failure_threshold,
  cooldown_seconds,
  genre_aliases,
  is_enabled,
  base_url,
  need_parse,
  parse_url
) VALUES (
  'yynb-cms-primary',
  'YYNB 短剧主源',
  'maccms_v10_json',
  'https://json.cfysoft.cc/cj/index/cj',
  jsonb_build_object(
    'key', '1e42acb99d3cdc5cf8d1ece52cd1623a',
    'yuan', '2',
    'act', 'all'
  ),
  (SELECT id FROM short_drama_parsers WHERE code = 'yynb-primary'),
  'always',
  20,
  10,
  2,
  300,
  '[
    {"label":"都市","keywords":["都市","职场"]},
    {"label":"古风","keywords":["古装","宫廷"]},
    {"label":"逆袭","keywords":["逆袭","重生"]},
    {"label":"甜宠","keywords":["甜宠","爱情"]},
    {"label":"悬疑","keywords":["悬疑","推理"]},
    {"label":"家庭","keywords":["家庭","亲情"]},
    {"label":"年代","keywords":["年代","民国"]},
    {"label":"玄幻","keywords":["玄幻","仙侠"]}
  ]'::jsonb,
  true,
  'https://json.cfysoft.cc/cj/index/cj',
  true,
  'https://json.cfysoft.cc/api/'
)
ON CONFLICT (code) DO UPDATE SET
  name = EXCLUDED.name,
  endpoint = EXCLUDED.endpoint,
  static_query = EXCLUDED.static_query,
  parser_id = EXCLUDED.parser_id,
  resolve_mode = EXCLUDED.resolve_mode,
  priority = EXCLUDED.priority,
  genre_aliases = EXCLUDED.genre_aliases,
  is_enabled = EXCLUDED.is_enabled;

-- 备用源使用相同结构插入，设置更大的 priority（例如 20、30）。
-- 上线后可通过 is_enabled、priority、failure_threshold、cooldown_seconds 热调整。
