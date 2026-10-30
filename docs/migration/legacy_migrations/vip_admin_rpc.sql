-- =====================================================
-- 蛋蛋不语 VIP 隐藏后台 - Supabase RPC
-- 执行位置：Supabase SQL Editor
-- 安全模型：客户端只调用 RPC，RPC 内部校验 admin_users
-- =====================================================

CREATE TABLE IF NOT EXISTS admin_users (
  user_id UUID PRIMARY KEY,
  role TEXT NOT NULL DEFAULT 'owner',
  active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS vip_admin_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_user_id UUID NOT NULL,
  target_user_id UUID NOT NULL,
  target_email TEXT NOT NULL,
  action TEXT NOT NULL,
  old_expire_at TIMESTAMPTZ,
  new_expire_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE admin_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE vip_admin_logs ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION is_vip_admin()
RETURNS BOOLEAN
LANGUAGE SQL
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.admin_users
    WHERE user_id = auth.uid()
      AND active = true
  );
$$;

CREATE OR REPLACE FUNCTION admin_get_vip_user_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  RETURN QUERY
  SELECT
    u.id AS user_id,
    u.email::TEXT AS email,
    COALESCE(p.username, '')::TEXT AS username,
    COALESCE(p.vip_status, false) AS vip_status,
    p.vip_expire_at,
    COALESCE(p.vip_level, 0) AS vip_level
  FROM auth.users u
  LEFT JOIN public.profiles p ON p.id = u.id
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;
END;
$$;

CREATE OR REPLACE FUNCTION admin_extend_vip_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NOT NULL AND v_old_expire > NOW() THEN
    v_new_expire := v_old_expire + INTERVAL '1 month';
  ELSE
    v_new_expire := NOW() + INTERVAL '1 month';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = true,
    vip_expire_at = v_new_expire,
    vip_level = 1,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'extend_1_month',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

CREATE OR REPLACE FUNCTION admin_reduce_vip_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NULL THEN
    v_new_expire := NOW();
  ELSE
    v_new_expire := v_old_expire - INTERVAL '1 month';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = v_new_expire > NOW(),
    vip_expire_at = v_new_expire,
    vip_level = CASE WHEN v_new_expire > NOW() THEN 1 ELSE 0 END,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'reduce_1_month',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

-- =====================================================
-- 开通 / 续费 7 天
-- =====================================================
CREATE OR REPLACE FUNCTION admin_extend_vip_7_days_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NOT NULL AND v_old_expire > NOW() THEN
    v_new_expire := v_old_expire + INTERVAL '7 days';
  ELSE
    v_new_expire := NOW() + INTERVAL '7 days';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = true,
    vip_expire_at = v_new_expire,
    vip_level = 1,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'extend_7_days',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

-- =====================================================
-- 开通 / 续费 3 个月
-- =====================================================
CREATE OR REPLACE FUNCTION admin_extend_vip_3_months_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NOT NULL AND v_old_expire > NOW() THEN
    v_new_expire := v_old_expire + INTERVAL '3 months';
  ELSE
    v_new_expire := NOW() + INTERVAL '3 months';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = true,
    vip_expire_at = v_new_expire,
    vip_level = 1,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'extend_3_months',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

-- =====================================================
-- 开通 / 续费 6 个月
-- =====================================================
CREATE OR REPLACE FUNCTION admin_extend_vip_6_months_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NOT NULL AND v_old_expire > NOW() THEN
    v_new_expire := v_old_expire + INTERVAL '6 months';
  ELSE
    v_new_expire := NOW() + INTERVAL '6 months';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = true,
    vip_expire_at = v_new_expire,
    vip_level = 1,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'extend_6_months',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

-- =====================================================
-- 开通 / 续费 1 年
-- =====================================================
CREATE OR REPLACE FUNCTION admin_extend_vip_1_year_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NOT NULL AND v_old_expire > NOW() THEN
    v_new_expire := v_old_expire + INTERVAL '1 year';
  ELSE
    v_new_expire := NOW() + INTERVAL '1 year';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = true,
    vip_expire_at = v_new_expire,
    vip_level = 1,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'extend_1_year',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

-- =====================================================
-- 减少 7 天
-- =====================================================
CREATE OR REPLACE FUNCTION admin_reduce_vip_7_days_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NULL THEN
    v_new_expire := NOW();
  ELSE
    v_new_expire := v_old_expire - INTERVAL '7 days';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = v_new_expire > NOW(),
    vip_expire_at = v_new_expire,
    vip_level = CASE WHEN v_new_expire > NOW() THEN 1 ELSE 0 END,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'reduce_7_days',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

-- =====================================================
-- 减少 3 个月
-- =====================================================
CREATE OR REPLACE FUNCTION admin_reduce_vip_3_months_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NULL THEN
    v_new_expire := NOW();
  ELSE
    v_new_expire := v_old_expire - INTERVAL '3 months';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = v_new_expire > NOW(),
    vip_expire_at = v_new_expire,
    vip_level = CASE WHEN v_new_expire > NOW() THEN 1 ELSE 0 END,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'reduce_3_months',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

-- =====================================================
-- 减少 6 个月
-- =====================================================
CREATE OR REPLACE FUNCTION admin_reduce_vip_6_months_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NULL THEN
    v_new_expire := NOW();
  ELSE
    v_new_expire := v_old_expire - INTERVAL '6 months';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = v_new_expire > NOW(),
    vip_expire_at = v_new_expire,
    vip_level = CASE WHEN v_new_expire > NOW() THEN 1 ELSE 0 END,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'reduce_6_months',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

-- =====================================================
-- 减少 1 年
-- =====================================================
CREATE OR REPLACE FUNCTION admin_reduce_vip_1_year_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
  v_new_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  IF v_old_expire IS NULL THEN
    v_new_expire := NOW();
  ELSE
    v_new_expire := v_old_expire - INTERVAL '1 year';
  END IF;

  UPDATE public.profiles
  SET
    vip_status = v_new_expire > NOW(),
    vip_expire_at = v_new_expire,
    vip_level = CASE WHEN v_new_expire > NOW() THEN 1 ELSE 0 END,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'reduce_1_year',
    v_old_expire,
    v_new_expire
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

CREATE OR REPLACE FUNCTION admin_cancel_vip_by_email(target_email TEXT)
RETURNS TABLE (
  user_id UUID,
  email TEXT,
  username TEXT,
  vip_status BOOLEAN,
  vip_expire_at TIMESTAMPTZ,
  vip_level INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_admin UUID := auth.uid();
  v_target UUID;
  v_email TEXT;
  v_old_expire TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT u.id, u.email INTO v_target, v_email
  FROM auth.users u
  WHERE lower(u.email) = lower(trim(target_email))
  LIMIT 1;

  IF v_target IS NULL THEN
    RAISE EXCEPTION 'user not found';
  END IF;

  SELECT p.vip_expire_at INTO v_old_expire
  FROM public.profiles p
  WHERE p.id = v_target;

  UPDATE public.profiles
  SET
    vip_status = false,
    vip_expire_at = NOW(),
    vip_level = 0,
    updated_at = NOW()
  WHERE id = v_target;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'profile not found';
  END IF;

  INSERT INTO public.vip_admin_logs (
    admin_user_id,
    target_user_id,
    target_email,
    action,
    old_expire_at,
    new_expire_at
  ) VALUES (
    v_admin,
    v_target,
    v_email,
    'cancel_vip',
    v_old_expire,
    NOW()
  );

  RETURN QUERY
  SELECT * FROM public.admin_get_vip_user_by_email(v_email);
END;
$$;

-- 执行完本脚本后，把你的 auth.users.id 写入管理员表：
-- INSERT INTO public.admin_users (user_id, role)
-- VALUES ('你的-auth-user-id', 'owner')
-- ON CONFLICT (user_id) DO UPDATE SET active = true, role = 'owner';

-- =====================================================
-- VIP 操作记录分页查询
-- 返回 JSONB，确保用户没有日志时仍可返回可靠的汇总信息。
-- =====================================================

UPDATE public.vip_admin_logs
SET created_at = NOW()
WHERE created_at IS NULL;

ALTER TABLE public.vip_admin_logs
  ALTER COLUMN created_at SET NOT NULL;

CREATE INDEX IF NOT EXISTS vip_admin_logs_created_at_id_idx
  ON public.vip_admin_logs (created_at DESC, id DESC);

CREATE INDEX IF NOT EXISTS vip_admin_logs_target_user_created_at_id_idx
  ON public.vip_admin_logs (target_user_id, created_at DESC, id DESC);

CREATE INDEX IF NOT EXISTS vip_admin_logs_target_email_created_at_id_idx
  ON public.vip_admin_logs (
    lower(target_email),
    created_at DESC,
    id DESC
  );

CREATE OR REPLACE FUNCTION public.admin_list_vip_logs(
  p_target_user_id UUID DEFAULT NULL,
  p_target_email TEXT DEFAULT NULL,
  p_action_group TEXT DEFAULT 'all',
  p_cursor_created_at TIMESTAMPTZ DEFAULT NULL,
  p_cursor_id UUID DEFAULT NULL,
  p_page_size INTEGER DEFAULT 20
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_page_size INTEGER := LEAST(GREATEST(COALESCE(p_page_size, 20), 1), 50);
  v_action_group TEXT := lower(trim(COALESCE(p_action_group, 'all')));
  v_email TEXT := NULLIF(lower(trim(p_target_email)), '');
  v_items JSONB;
  v_has_more BOOLEAN;
  v_total_count BIGINT;
  v_extend_count BIGINT;
  v_last_extend_at TIMESTAMPTZ;
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  IF v_action_group NOT IN ('all', 'extend', 'reduce', 'cancel') THEN
    RAISE EXCEPTION 'invalid action group';
  END IF;

  IF (p_cursor_created_at IS NULL) <> (p_cursor_id IS NULL) THEN
    RAISE EXCEPTION 'invalid history cursor';
  END IF;

  SELECT
    COUNT(*),
    COUNT(*) FILTER (WHERE l.action LIKE 'extend\_%' ESCAPE '\'),
    MAX(l.created_at) FILTER (WHERE l.action LIKE 'extend\_%' ESCAPE '\')
  INTO v_total_count, v_extend_count, v_last_extend_at
  FROM public.vip_admin_logs l
  WHERE (p_target_user_id IS NULL OR l.target_user_id = p_target_user_id)
    AND (v_email IS NULL OR lower(l.target_email) = v_email);

  SELECT COALESCE(
    jsonb_agg(to_jsonb(rows) ORDER BY rows.created_at DESC, rows.id DESC),
    '[]'::JSONB
  )
  INTO v_items
  FROM (
    SELECT
      l.id,
      l.admin_user_id,
      l.target_user_id,
      l.target_email,
      l.action,
      l.old_expire_at,
      l.new_expire_at,
      l.created_at
    FROM public.vip_admin_logs l
    WHERE (p_target_user_id IS NULL OR l.target_user_id = p_target_user_id)
      AND (v_email IS NULL OR lower(l.target_email) = v_email)
      AND (
        v_action_group = 'all'
        OR (v_action_group = 'extend' AND l.action LIKE 'extend\_%' ESCAPE '\')
        OR (v_action_group = 'reduce' AND l.action LIKE 'reduce\_%' ESCAPE '\')
        OR (v_action_group = 'cancel' AND l.action = 'cancel_vip')
      )
      AND (
        p_cursor_created_at IS NULL
        OR (l.created_at, l.id) < (p_cursor_created_at, p_cursor_id)
      )
    ORDER BY l.created_at DESC, l.id DESC
    LIMIT v_page_size + 1
  ) rows;

  v_has_more := jsonb_array_length(v_items) > v_page_size;
  IF v_has_more THEN
    v_items := v_items - v_page_size;
  END IF;

  RETURN jsonb_build_object(
    'items', v_items,
    'has_more', v_has_more,
    'summary', jsonb_build_object(
      'total_count', v_total_count,
      'extend_count', v_extend_count,
      'last_extend_at', v_last_extend_at
    )
  );
END;
$$;

COMMENT ON FUNCTION public.admin_list_vip_logs(
  UUID,
  TEXT,
  TEXT,
  TIMESTAMPTZ,
  UUID,
  INTEGER
) IS '管理员分页查询 VIP 操作记录，支持用户、邮箱和操作类型筛选';

REVOKE ALL ON FUNCTION public.admin_list_vip_logs(
  UUID,
  TEXT,
  TEXT,
  TIMESTAMPTZ,
  UUID,
  INTEGER
) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.admin_list_vip_logs(
  UUID,
  TEXT,
  TEXT,
  TIMESTAMPTZ,
  UUID,
  INTEGER
) TO authenticated;
