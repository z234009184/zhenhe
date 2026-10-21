-- ============================================================
-- 豆瓣接口共享缓存 - 数据库迁移
-- 
-- 使用方法：在 Supabase Dashboard → SQL Editor 中粘贴执行
-- 
-- 方案说明：
-- 使用 PostgreSQL 表作为所有用户的共享缓存。
-- 客户端先查缓存 → 未命中则请求豆瓣 → 写入缓存。
-- 无需 http 扩展，纯表操作。
-- ============================================================

-- 第一步：创建缓存表
CREATE TABLE IF NOT EXISTS douban_cache (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  cache_key TEXT UNIQUE NOT NULL,
  request_path TEXT NOT NULL,
  request_params JSONB DEFAULT '{}',
  response_data JSONB NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now(),
  expires_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_douban_cache_key ON douban_cache (cache_key);
CREATE INDEX IF NOT EXISTS idx_douban_cache_expires ON douban_cache (expires_at);

-- 第二步：查询缓存函数
CREATE OR REPLACE FUNCTION douban_cache_get(
  p_path TEXT,
  p_params JSONB DEFAULT '{}'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cache_key TEXT;
  v_cached JSONB;
  v_sorted_params TEXT;
BEGIN
  -- 生成缓存 Key
  SELECT COALESCE(string_agg(key || '=' || value, '&' ORDER BY key), '')
  INTO v_sorted_params
  FROM jsonb_each_text(p_params)
  WHERE value IS NOT NULL AND value != '' AND value != 'null';

  v_cache_key := md5(p_path || '|' || v_sorted_params);

  -- 查缓存（未过期的）
  SELECT response_data INTO v_cached
  FROM douban_cache
  WHERE cache_key = v_cache_key
    AND expires_at > now();

  IF v_cached IS NOT NULL THEN
    RETURN jsonb_build_object(
      'success', true,
      'data', v_cached,
      'cached', true
    );
  END IF;

  -- 未命中
  RETURN jsonb_build_object(
    'success', false,
    'cached', false
  );
END;
$$;

-- 第三步：写入缓存函数
CREATE OR REPLACE FUNCTION douban_cache_set(
  p_path TEXT,
  p_params JSONB DEFAULT '{}',
  p_data JSONB DEFAULT '{}'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cache_key TEXT;
  v_expires TIMESTAMPTZ;
  v_sorted_params TEXT;
BEGIN
  -- 生成缓存 Key（与 get 函数保持一致）
  SELECT COALESCE(string_agg(key || '=' || value, '&' ORDER BY key), '')
  INTO v_sorted_params
  FROM jsonb_each_text(p_params)
  WHERE value IS NOT NULL AND value != '' AND value != 'null';

  v_cache_key := md5(p_path || '|' || v_sorted_params);

  -- 计算过期时间（北京时间当天 23:59:59）
  v_expires := (date_trunc('day', now() AT TIME ZONE 'Asia/Shanghai')
               + interval '1 day' - interval '1 second')
               AT TIME ZONE 'Asia/Shanghai';

  -- [新增：自动清理] 每次写入新缓存时，顺带清理掉之前已经过期的旧数据
  -- 这样就不需要 pg_cron 扩展，也能实现数据库的自我维护
  DELETE FROM douban_cache WHERE expires_at < now();

  -- UPSERT 写入缓存
  INSERT INTO douban_cache (cache_key, request_path, request_params, response_data, expires_at)
  VALUES (v_cache_key, p_path, p_params, p_data, v_expires)
  ON CONFLICT (cache_key) DO UPDATE SET
    response_data = EXCLUDED.response_data,
    expires_at = EXCLUDED.expires_at,
    created_at = now();

  RETURN jsonb_build_object('success', true);
END;
$$;

-- 第四步：权限设置
GRANT EXECUTE ON FUNCTION douban_cache_get(TEXT, JSONB) TO anon;
GRANT EXECUTE ON FUNCTION douban_cache_get(TEXT, JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION douban_cache_set(TEXT, JSONB, JSONB) TO anon;
GRANT EXECUTE ON FUNCTION douban_cache_set(TEXT, JSONB, JSONB) TO authenticated;

-- 第五步：定时清理过期缓存（可选，需要 pg_cron 扩展）
-- 如果你的 Supabase 支持 pg_cron，取消下面的注释执行
-- CREATE EXTENSION IF NOT EXISTS pg_cron;
-- SELECT cron.schedule(
--   'clean-douban-cache',
--   '5 0 * * *',
--   $$DELETE FROM douban_cache WHERE expires_at < now()$$
-- );

-- ============================================================
-- 测试：执行以下 SQL 验证函数是否正常工作
-- ============================================================

-- 测试写入缓存
-- SELECT douban_cache_set(
--   '/j/search_subjects',
--   '{"type": "tv", "tag": "热门"}'::jsonb,
--   '{"subjects": [{"title": "测试"}]}'::jsonb
-- );

-- 测试读取缓存
-- SELECT douban_cache_get(
--   '/j/search_subjects',
--   '{"type": "tv", "tag": "热门"}'::jsonb
-- );
