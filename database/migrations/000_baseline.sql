-- 帧盒文音（zhenhe）Supabase 新库基线
--
-- 来源：旧项目库 public schema（PostgreSQL 15.8）只读 pg_dump，由 T2 生成；
-- 目标：新库 PostgreSQL 17.6。可重复执行：表/索引 IF NOT EXISTS，函数/触发器 OR REPLACE，
-- 约束与 identity 有存在性判断，策略与授权在文末统一 DROP IF EXISTS 后重建。
-- 相比旧库：丢弃 live_resource、cdkey、messages、payment_orders、vip_refund_requests，
-- 丢弃未挂载或依赖外部密钥的函数（handle_new_user、delete_old_profile、delete_old_avatar、
-- delete_avatar、delete_storage_object），profiles 不再有 password 列，RLS 与授权收紧。
-- 盘点与决策见 docs/migration/t1_old_db_inventory.md。

BEGIN;

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

-- COMMENT: SCHEMA public
COMMENT ON SCHEMA public IS 'standard public schema';

-- FUNCTION: admin_cancel_vip_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_cancel_vip_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_extend_vip_1_year_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_extend_vip_1_year_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_extend_vip_3_months_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_extend_vip_3_months_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_extend_vip_6_months_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_extend_vip_6_months_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_extend_vip_7_days_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_extend_vip_7_days_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_extend_vip_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_extend_vip_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_get_vip_public_control()
CREATE OR REPLACE FUNCTION public.admin_get_vip_public_control() RETURNS TABLE(vip_public_enabled boolean, vip_public_updated_at timestamp with time zone, vip_public_updated_by uuid)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  RETURN QUERY
  SELECT
    c.vip_public_enabled,
    c.vip_public_updated_at,
    c.vip_public_updated_by
  FROM public.config c
  ORDER BY c.id
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'config row not found';
  END IF;
END;
$$;

-- FUNCTION: admin_get_vip_user_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_get_vip_user_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_list_vip_logs(uuid, text, text, timestamp with time zone, uuid, integer)
CREATE OR REPLACE FUNCTION public.admin_list_vip_logs(p_target_user_id uuid DEFAULT NULL::uuid, p_target_email text DEFAULT NULL::text, p_action_group text DEFAULT 'all'::text, p_cursor_created_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_cursor_id uuid DEFAULT NULL::uuid, p_page_size integer DEFAULT 20) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- COMMENT: FUNCTION admin_list_vip_logs(p_target_user_id uuid, p_target_email text, p_action_group text, p_cursor_created_at timestamp with time zone, p_cursor_id uuid, p_page_size integer)
COMMENT ON FUNCTION public.admin_list_vip_logs(p_target_user_id uuid, p_target_email text, p_action_group text, p_cursor_created_at timestamp with time zone, p_cursor_id uuid, p_page_size integer) IS '管理员分页查询 VIP 操作记录，支持用户、邮箱和操作类型筛选';

-- FUNCTION: admin_reduce_vip_1_year_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_reduce_vip_1_year_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_reduce_vip_3_months_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_reduce_vip_3_months_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_reduce_vip_6_months_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_reduce_vip_6_months_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_reduce_vip_7_days_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_reduce_vip_7_days_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_reduce_vip_by_email(text)
CREATE OR REPLACE FUNCTION public.admin_reduce_vip_by_email(target_email text) RETURNS TABLE(user_id uuid, email text, username text, vip_status boolean, vip_expire_at timestamp with time zone, vip_level integer)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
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

-- FUNCTION: admin_set_vip_public_control(boolean)
CREATE OR REPLACE FUNCTION public.admin_set_vip_public_control(p_enabled boolean) RETURNS TABLE(vip_public_enabled boolean, vip_public_updated_at timestamp with time zone, vip_public_updated_by uuid)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_admin_user_id UUID := auth.uid();
  v_config_id BIGINT;
  v_previous_enabled BOOLEAN;
  v_updated_at TIMESTAMPTZ := NOW();
BEGIN
  IF NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission denied';
  END IF;

  SELECT c.id, c.vip_public_enabled
  INTO v_config_id, v_previous_enabled
  FROM public.config c
  ORDER BY c.id
  LIMIT 1
  FOR UPDATE;

  IF v_config_id IS NULL THEN
    RAISE EXCEPTION 'config row not found';
  END IF;

  UPDATE public.config
  SET
    vip_public_enabled = p_enabled,
    vip_public_updated_at = v_updated_at,
    vip_public_updated_by = v_admin_user_id
  WHERE id = v_config_id;

  INSERT INTO public.vip_public_control_logs (
    admin_user_id,
    previous_enabled,
    current_enabled
  ) VALUES (
    v_admin_user_id,
    v_previous_enabled,
    p_enabled
  );

  RETURN QUERY
  SELECT p_enabled, v_updated_at, v_admin_user_id;
END;
$$;

-- FUNCTION: bump_reading_source_version()
CREATE OR REPLACE FUNCTION public.bump_reading_source_version() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
BEGIN
  NEW.version := OLD.version + 1;
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

-- FUNCTION: can_manage_vip_fields()
CREATE OR REPLACE FUNCTION public.can_manage_vip_fields() RETURNS boolean
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  jwt_role TEXT;
  is_admin BOOLEAN := false;
BEGIN
  jwt_role := auth.role();

  IF jwt_role IS NULL OR jwt_role = '' OR jwt_role = 'service_role' THEN
    RETURN true;
  END IF;

  IF jwt_role <> 'authenticated' THEN
    RETURN false;
  END IF;

  IF to_regprocedure('public.is_vip_admin()') IS NOT NULL THEN
    EXECUTE 'SELECT public.is_vip_admin()' INTO is_admin;
  END IF;

  RETURN COALESCE(is_admin, false);
END;
$$;

-- FUNCTION: douban_cache_get(text, jsonb)
CREATE OR REPLACE FUNCTION public.douban_cache_get(p_path text, p_params jsonb DEFAULT '{}'::jsonb) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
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

-- FUNCTION: douban_cache_set(text, jsonb, jsonb)
CREATE OR REPLACE FUNCTION public.douban_cache_set(p_path text, p_params jsonb DEFAULT '{}'::jsonb, p_data jsonb DEFAULT '{}'::jsonb) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE
  v_cache_key TEXT;
  v_expires TIMESTAMPTZ;
  v_sorted_params TEXT;
BEGIN
  -- 生成缓存 Key
  SELECT COALESCE(string_agg(key || '=' || value, '&' ORDER BY key), '')
  INTO v_sorted_params
  FROM jsonb_each_text(p_params)
  WHERE value IS NOT NULL AND value != '' AND value != 'null';
  v_cache_key := md5(p_path || '|' || v_sorted_params);
  -- 计算过期时间
  v_expires := (date_trunc('day', now() AT TIME ZONE 'Asia/Shanghai')
               + interval '1 day' - interval '1 second')
               AT TIME ZONE 'Asia/Shanghai';
  -- 【自动清理】每次写入时，顺便删掉表里过期的记录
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

-- FUNCTION: enforce_single_session_per_device_type()
CREATE OR REPLACE FUNCTION public.enforce_single_session_per_device_type() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
begin
  delete from public.user_sessions
  where user_id = new.user_id
    and device_type = new.device_type
    and device_id <> new.device_id;
  return new;
end;
$$;

-- FUNCTION: get_my_vip_access()
CREATE OR REPLACE FUNCTION public.get_my_vip_access() RETURNS TABLE(is_vip boolean, vip_expire_at timestamp with time zone)
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
  SELECT
    (
      COALESCE(p.vip_status, false) = true
      AND p.vip_expire_at IS NOT NULL
      AND p.vip_expire_at > NOW()
    ) AS is_vip,
    p.vip_expire_at
  FROM (SELECT auth.uid() AS user_id) AS caller
  LEFT JOIN public.profiles p ON p.id = caller.user_id;
$$;

-- FUNCTION: is_current_user_vip()
CREATE OR REPLACE FUNCTION public.is_current_user_vip() RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND COALESCE(p.vip_status, false) = true
      AND p.vip_expire_at IS NOT NULL
      AND p.vip_expire_at > NOW()
  );
$$;

-- FUNCTION: is_vip_admin()
CREATE OR REPLACE FUNCTION public.is_vip_admin() RETURNS boolean
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'public', 'auth'
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.admin_users
    WHERE user_id = auth.uid()
      AND active = true
  );
$$;

-- FUNCTION: limit_user_sessions_per_device_type()
CREATE OR REPLACE FUNCTION public.limit_user_sessions_per_device_type() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
  -- 同一账号、同一设备类型的写入串行化，确保并发登录后仍只有两条会话。
  PERFORM pg_advisory_xact_lock(
    hashtext(NEW.user_id::text),
    hashtext(NEW.device_type)
  );

  DELETE FROM public.user_sessions AS session
  WHERE session.user_id = NEW.user_id
    AND session.device_type = NEW.device_type
    AND session.device_id IN (
      SELECT ranked.device_id
      FROM (
        SELECT device_id,
          row_number() OVER (
            ORDER BY
              (device_id = NEW.device_id) DESC,
              last_seen_at DESC,
              device_id DESC
          ) AS session_rank
        FROM public.user_sessions
        WHERE user_id = NEW.user_id
          AND device_type = NEW.device_type
      ) AS ranked
      WHERE ranked.session_rank > 2
    );

  RETURN NEW;
END;
$$;

-- FUNCTION: protect_profile_vip_fields()
CREATE OR REPLACE FUNCTION public.protect_profile_vip_fields() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
BEGIN
  IF public.can_manage_vip_fields() THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    NEW.vip_status := false;
    NEW.vip_expire_at := NULL;
    NEW.vip_level := 0;
    RETURN NEW;
  END IF;

  NEW.vip_status := OLD.vip_status;
  NEW.vip_expire_at := OLD.vip_expire_at;
  NEW.vip_level := OLD.vip_level;
  RETURN NEW;
END;
$$;

-- FUNCTION: set_updated_at()
CREATE OR REPLACE FUNCTION public.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- FUNCTION: update_favorite_updated_at()
CREATE OR REPLACE FUNCTION public.update_favorite_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

-- TABLE: admin_users
CREATE TABLE IF NOT EXISTS public.admin_users (
    user_id uuid NOT NULL,
    role text DEFAULT 'owner'::text NOT NULL,
    active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);

-- TABLE: config
CREATE TABLE IF NOT EXISTS public.config (
    id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    webside text,
    upgrade_title text,
    upgrade_content text,
    upgrade_version text,
    upgrade_force boolean DEFAULT false,
    upgrade_apk text,
    upgrade_ios text,
    review_version text,
    upgrade_build bigint DEFAULT '25033001'::bigint,
    notice text DEFAULT ''::text,
    vip_qrcode_wx text,
    vip_qrcode_ali text,
    vip_price_monthly text DEFAULT '19'::text,
    vip_qrcode_sqb text,
    vip_pay_type bigint DEFAULT '0'::bigint,
    vip_qrcode_sqb_link text,
    android_url text,
    macos_url text,
    windows_url text,
    ios_testflight_url text,
    macos_intel_url text,
    vip_public_enabled boolean DEFAULT true NOT NULL,
    vip_public_updated_at timestamp with time zone,
    vip_public_updated_by uuid
);

-- COMMENT: TABLE config
COMMENT ON TABLE public.config IS '配置表';

-- COMMENT: COLUMN config.review_version
COMMENT ON COLUMN public.config.review_version IS '审核版本 1.0.3+250518';

-- COMMENT: COLUMN config.upgrade_build
COMMENT ON COLUMN public.config.upgrade_build IS 'build number';

-- COMMENT: COLUMN config.vip_qrcode_wx
COMMENT ON COLUMN public.config.vip_qrcode_wx IS '微信收款二维码';

-- COMMENT: COLUMN config.vip_qrcode_ali
COMMENT ON COLUMN public.config.vip_qrcode_ali IS '支付宝收款二维码';

-- COMMENT: COLUMN config.vip_price_monthly
COMMENT ON COLUMN public.config.vip_price_monthly IS '月价格';

-- COMMENT: COLUMN config.vip_public_enabled
COMMENT ON COLUMN public.config.vip_public_enabled IS '是否向非 VIP 用户展示 VIP 推广、入口、专属功能和开通引导';

-- TABLE: config2
CREATE TABLE IF NOT EXISTS public.config2 (
    id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    live_m3u text DEFAULT ''::text,
    live_m3u_little text
);

-- COMMENT: TABLE config2
COMMENT ON TABLE public.config2 IS '配置表';

-- COMMENT: COLUMN config2.live_m3u_little
COMMENT ON COLUMN public.config2.live_m3u_little IS '低配版m3u';

-- SEQUENCE: config2_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.config2'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.config2 ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.config2_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- SEQUENCE: config_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.config'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.config ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.config_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: contribute
CREATE TABLE IF NOT EXISTS public.contribute (
    id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    url text,
    wechat_url text,
    flag bigint DEFAULT '0'::bigint
);

-- COMMENT: TABLE contribute
COMMENT ON TABLE public.contribute IS '贡献配置表';

-- SEQUENCE: contribute_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.contribute'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.contribute ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.contribute_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: custom_live_resource
CREATE TABLE IF NOT EXISTS public.custom_live_resource (
    id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    uuid uuid,
    m3u text,
    email text
);

-- COMMENT: TABLE custom_live_resource
COMMENT ON TABLE public.custom_live_resource IS '自定义直播源';

-- SEQUENCE: custom_live_resource_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.custom_live_resource'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.custom_live_resource ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.custom_live_resource_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: custom_vod_resource
CREATE TABLE IF NOT EXISTS public.custom_vod_resource (
    id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    uid uuid,
    name text,
    url text,
    jx_url text,
    flag bigint DEFAULT '100'::bigint,
    danmaku_api_url text
);

-- COMMENT: TABLE custom_vod_resource
COMMENT ON TABLE public.custom_vod_resource IS '用户自定义源';

-- SEQUENCE: custom_vod_resource_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.custom_vod_resource'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.custom_vod_resource ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.custom_vod_resource_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: data_center
CREATE TABLE IF NOT EXISTS public.data_center (
    id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    accounts bigint DEFAULT '0'::bigint,
    duration bigint DEFAULT '20'::bigint,
    cost bigint DEFAULT '768'::bigint,
    income bigint DEFAULT '1065'::bigint,
    movie_count text DEFAULT '10w+'::text,
    resource_count bigint DEFAULT '8'::bigint,
    wechat_count bigint DEFAULT '204456'::bigint,
    daily_users bigint DEFAULT '2000'::bigint
);

-- COMMENT: TABLE data_center
COMMENT ON TABLE public.data_center IS '数据中心';

-- SEQUENCE: data_center_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.data_center'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.data_center ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.data_center_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: douban_cache
CREATE TABLE IF NOT EXISTS public.douban_cache (
    id bigint NOT NULL,
    cache_key text NOT NULL,
    request_path text NOT NULL,
    request_params jsonb DEFAULT '{}'::jsonb,
    response_data jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    expires_at timestamp with time zone NOT NULL
);

-- COMMENT: TABLE douban_cache
COMMENT ON TABLE public.douban_cache IS '数据缓存表';

-- SEQUENCE: douban_cache_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.douban_cache'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.douban_cache ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.douban_cache_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: favorite
CREATE TABLE IF NOT EXISTS public.favorite (
    id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    uuid uuid,
    vod_name text DEFAULT ''::text,
    vod_pic text DEFAULT ''::text,
    vod_id bigint,
    vod_sub text,
    vod_area text,
    vod_lang text,
    vod_year text,
    vod_pubdate text,
    "sourceName" text,
    vod_reurl text,
    "sourceUrl" text,
    "jxUrl" text,
    flag bigint,
    douban_id integer,
    sources jsonb,
    preferred_source_name text,
    updated_at timestamp with time zone DEFAULT now(),
    favorited_at timestamp with time zone DEFAULT now() NOT NULL,
    content_type text
);

-- COMMENT: TABLE favorite
COMMENT ON TABLE public.favorite IS '收藏表';

-- COMMENT: COLUMN favorite."sourceName"
COMMENT ON COLUMN public.favorite."sourceName" IS '资源名称';

-- COMMENT: COLUMN favorite.vod_reurl
COMMENT ON COLUMN public.favorite.vod_reurl IS 'json解析接口';

-- COMMENT: COLUMN favorite."jxUrl"
COMMENT ON COLUMN public.favorite."jxUrl" IS '播放器解析';

-- COMMENT: COLUMN favorite.flag
COMMENT ON COLUMN public.favorite.flag IS '标志';

-- COMMENT: COLUMN favorite.douban_id
COMMENT ON COLUMN public.favorite.douban_id IS '豆瓣ID,用于影片去重和匹配';

-- COMMENT: COLUMN favorite.sources
COMMENT ON COLUMN public.favorite.sources IS '所有播放源信息,JSONB格式存储';

-- COMMENT: COLUMN favorite.preferred_source_name
COMMENT ON COLUMN public.favorite.preferred_source_name IS '用户偏好的播放源名称';

-- COMMENT: COLUMN favorite.updated_at
COMMENT ON COLUMN public.favorite.updated_at IS '最后更新时间';

-- COMMENT: COLUMN favorite.favorited_at
COMMENT ON COLUMN public.favorite.favorited_at IS '首次收藏时间；后台补全播放源时不得改写';

-- COMMENT: COLUMN favorite.content_type
COMMENT ON COLUMN public.favorite.content_type IS '客户端归一后的内容类型：movie/tv/variety/anime/documentary/shortDrama/other';

-- SEQUENCE: favorite_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.favorite'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.favorite ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.favorite_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: profiles
CREATE TABLE IF NOT EXISTS public.profiles (
    id uuid NOT NULL,
    updated_at timestamp with time zone,
    username text,
    full_name text,
    avatar_url text,
    website text,
    email text,
    cdkey text,
    gender bigint DEFAULT '0'::bigint,
    vip_status boolean DEFAULT false,
    vip_expire_at timestamp with time zone,
    vip_level integer DEFAULT 0,
    CONSTRAINT username_length CHECK ((char_length(username) >= 3))
);

-- COMMENT: COLUMN profiles.email
COMMENT ON COLUMN public.profiles.email IS '邮箱';

-- COMMENT: COLUMN profiles.cdkey
COMMENT ON COLUMN public.profiles.cdkey IS '【已废弃】旧版 CDK 兑换码，已迁移至 VIP 体系。保留字段仅供数据回溯，不再被新代码写入。';

-- COMMENT: COLUMN profiles.gender
COMMENT ON COLUMN public.profiles.gender IS '性别 0女 1男';

-- COMMENT: COLUMN profiles.vip_status
COMMENT ON COLUMN public.profiles.vip_status IS 'VIP 是否有效';

-- COMMENT: COLUMN profiles.vip_expire_at
COMMENT ON COLUMN public.profiles.vip_expire_at IS 'VIP 到期时间';

-- COMMENT: COLUMN profiles.vip_level
COMMENT ON COLUMN public.profiles.vip_level IS 'VIP 等级：0=免费用户, 1=月费VIP';

-- TABLE: reading_media_sources
CREATE TABLE IF NOT EXISTS public.reading_media_sources (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    source_type text NOT NULL,
    source_url text NOT NULL,
    name text NOT NULL,
    group_name text DEFAULT ''::text NOT NULL,
    definition jsonb NOT NULL,
    original_definition jsonb,
    enabled boolean DEFAULT false NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    min_engine_version integer DEFAULT 1 NOT NULL,
    version integer DEFAULT 1 NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT reading_media_source_identity CHECK (((definition ? 'bookSourceUrl'::text) AND ((definition ->> 'bookSourceUrl'::text) = source_url))),
    CONSTRAINT reading_media_sources_definition_check CHECK ((jsonb_typeof(definition) = 'object'::text)),
    CONSTRAINT reading_media_sources_min_engine_version_check CHECK ((min_engine_version > 0)),
    CONSTRAINT reading_media_sources_name_check CHECK ((length(btrim(name)) > 0)),
    CONSTRAINT reading_media_sources_original_definition_check CHECK (((original_definition IS NULL) OR (jsonb_typeof(original_definition) = 'object'::text))),
    CONSTRAINT reading_media_sources_source_type_check CHECK ((source_type = ANY (ARRAY['comic'::text, 'audio'::text]))),
    CONSTRAINT reading_media_sources_source_url_check CHECK ((source_url ~ '^https?://'::text)),
    CONSTRAINT reading_media_sources_version_check CHECK ((version > 0))
);

-- COMMENT: TABLE reading_media_sources
COMMENT ON TABLE public.reading_media_sources IS '后台发布的漫画和有声书源；客户端仅登录后读取已启用源';

-- COMMENT: COLUMN reading_media_sources.definition
COMMENT ON COLUMN public.reading_media_sources.definition IS '客户端实际执行的已校验规则';

-- COMMENT: COLUMN reading_media_sources.original_definition
COMMENT ON COLUMN public.reading_media_sources.original_definition IS '经敏感字段核查后可选保留的原始定义';

-- TABLE: reading_sources
CREATE TABLE IF NOT EXISTS public.reading_sources (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    source_url text NOT NULL,
    name text NOT NULL,
    group_name text DEFAULT ''::text NOT NULL,
    definition jsonb NOT NULL,
    enabled boolean DEFAULT false NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    version integer DEFAULT 1 NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    original_definition jsonb,
    CONSTRAINT reading_source_identity CHECK (((definition ? 'bookSourceUrl'::text) AND ((definition ->> 'bookSourceUrl'::text) = source_url))),
    CONSTRAINT reading_sources_definition_check CHECK ((jsonb_typeof(definition) = 'object'::text)),
    CONSTRAINT reading_sources_name_check CHECK ((length(btrim(name)) > 0)),
    CONSTRAINT reading_sources_original_definition_check CHECK (((original_definition IS NULL) OR (jsonb_typeof(original_definition) = 'object'::text))),
    CONSTRAINT reading_sources_source_url_check CHECK ((source_url ~ '^https?://'::text)),
    CONSTRAINT reading_sources_version_check CHECK ((version > 0))
);

-- COMMENT: TABLE reading_sources
COMMENT ON TABLE public.reading_sources IS '后台发布的 Legado 文本书源；客户端仅登录后只读';

-- COMMENT: COLUMN reading_sources.definition
COMMENT ON COLUMN public.reading_sources.definition IS 'App 实际执行的静态规则定义；启用前须完成真实链路验证';

-- COMMENT: COLUMN reading_sources.original_definition
COMMENT ON COLUMN public.reading_sources.original_definition IS '经敏感字段检查的适配前书源定义；原样可用的旧记录可为空';

-- TABLE: resource
CREATE TABLE IF NOT EXISTS public.resource (
    id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    name text,
    url text,
    flag bigint,
    jx_url text,
    json_parse text,
    danmaku_api_url text,
    vip_only boolean DEFAULT false
);

-- COMMENT: TABLE resource
COMMENT ON TABLE public.resource IS '视频资源表';

-- COMMENT: COLUMN resource.flag
COMMENT ON COLUMN public.resource.flag IS '-1 表示不可用, 0 是正常, 1 是短剧, 18 是色情, 100 是自定义';

-- COMMENT: COLUMN resource.vip_only
COMMENT ON COLUMN public.resource.vip_only IS '是否为 VIP 专属影视源';

-- SEQUENCE: resource_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.resource'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.resource ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.resource_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: short_drama_follows
CREATE TABLE IF NOT EXISTS public.short_drama_follows (
    user_id uuid NOT NULL,
    content_key text NOT NULL,
    source_code text NOT NULL,
    vod_id text NOT NULL,
    title text NOT NULL,
    poster text,
    remarks text,
    episode_count integer DEFAULT 0 NOT NULL,
    snapshot jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

-- TABLE: short_drama_parsers
CREATE TABLE IF NOT EXISTS public.short_drama_parsers (
    id bigint NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    adapter text DEFAULT 'json_url'::text NOT NULL,
    endpoint text NOT NULL,
    http_method text DEFAULT 'GET'::text NOT NULL,
    static_query jsonb DEFAULT '{}'::jsonb NOT NULL,
    request_headers jsonb DEFAULT '{}'::jsonb NOT NULL,
    input_location text DEFAULT 'query'::text NOT NULL,
    input_field text DEFAULT 'url'::text NOT NULL,
    success_code_path text DEFAULT 'code'::text NOT NULL,
    success_values jsonb DEFAULT '[200]'::jsonb NOT NULL,
    result_url_path text DEFAULT 'url'::text NOT NULL,
    timeout_ms integer DEFAULT 15000 NOT NULL,
    is_enabled boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT short_drama_parsers_http_method_check CHECK ((http_method = ANY (ARRAY['GET'::text, 'POST'::text]))),
    CONSTRAINT short_drama_parsers_input_location_check CHECK ((input_location = ANY (ARRAY['query'::text, 'body'::text]))),
    CONSTRAINT short_drama_parsers_timeout_ms_check CHECK (((timeout_ms >= 1000) AND (timeout_ms <= 60000)))
);

-- COMMENT: TABLE short_drama_parsers
COMMENT ON TABLE public.short_drama_parsers IS '客户端直连短剧解析器配置；凭证为公开客户端凭证';

-- SEQUENCE: short_drama_parsers_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.short_drama_parsers'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.short_drama_parsers ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.short_drama_parsers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: short_drama_sources
CREATE TABLE IF NOT EXISTS public.short_drama_sources (
    id bigint NOT NULL,
    name text,
    base_url text,
    tid bigint,
    need_parse boolean,
    parse_url text,
    priority integer,
    is_enabled boolean DEFAULT true,
    code text NOT NULL,
    adapter text DEFAULT 'maccms_v10_json'::text,
    endpoint text,
    static_query jsonb DEFAULT '{}'::jsonb NOT NULL,
    request_headers jsonb DEFAULT '{}'::jsonb NOT NULL,
    parser_id bigint,
    resolve_mode text DEFAULT 'ifNeeded'::text NOT NULL,
    failure_threshold integer DEFAULT 2 NOT NULL,
    cooldown_seconds integer DEFAULT 300 NOT NULL,
    request_timeout_ms integer DEFAULT 20000 NOT NULL,
    genre_aliases jsonb DEFAULT '[]'::jsonb NOT NULL,
    page_size integer DEFAULT 20 NOT NULL,
    update_at timestamp with time zone,
    CONSTRAINT short_drama_sources_page_size_check CHECK (((page_size >= 1) AND (page_size <= 100))),
    CONSTRAINT short_drama_sources_resolve_mode_check CHECK ((resolve_mode = ANY (ARRAY['always'::text, 'ifNeeded'::text, 'never'::text])))
);

-- COMMENT: COLUMN short_drama_sources.base_url
COMMENT ON COLUMN public.short_drama_sources.base_url IS '旧客户端兼容字段，本变更不删除';

-- COMMENT: COLUMN short_drama_sources.parse_url
COMMENT ON COLUMN public.short_drama_sources.parse_url IS '旧客户端兼容字段，本变更不删除';

-- COMMENT: COLUMN short_drama_sources.genre_aliases
COMMENT ON COLUMN public.short_drama_sources.genre_aliases IS '题材映射数组，例如 [{"label":"都市","keywords":["都市日常"]}]';

-- SEQUENCE: short_drama_sources_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.short_drama_sources'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.short_drama_sources ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.short_drama_sources_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: user_sessions
CREATE TABLE IF NOT EXISTS public.user_sessions (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    device_type text NOT NULL,
    device_id text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    last_seen_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT user_sessions_device_type_check CHECK ((device_type = ANY (ARRAY['phone'::text, 'tablet'::text, 'desktop'::text])))
);

ALTER TABLE ONLY public.user_sessions REPLICA IDENTITY FULL;

-- SEQUENCE: user_sessions_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.user_sessions'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.user_sessions ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.user_sessions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- TABLE: vip_admin_logs
CREATE TABLE IF NOT EXISTS public.vip_admin_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    admin_user_id uuid NOT NULL,
    target_user_id uuid NOT NULL,
    target_email text NOT NULL,
    action text NOT NULL,
    old_expire_at timestamp with time zone,
    new_expire_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

-- TABLE: vip_public_control_logs
CREATE TABLE IF NOT EXISTS public.vip_public_control_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    admin_user_id uuid NOT NULL,
    previous_enabled boolean NOT NULL,
    current_enabled boolean NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

-- TABLE: watch_progress
CREATE TABLE IF NOT EXISTS public.watch_progress (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    content_key text NOT NULL,
    vod_id text,
    vod_name text,
    vod_pic text,
    source_name text DEFAULT ''::text,
    source_url text DEFAULT ''::text,
    jx_url text DEFAULT ''::text,
    episode_index integer DEFAULT 0 NOT NULL,
    episode_name text DEFAULT ''::text,
    position_seconds integer DEFAULT 0 NOT NULL,
    duration_seconds integer DEFAULT 0 NOT NULL,
    history_time bigint DEFAULT 0 NOT NULL,
    is_short_drama boolean DEFAULT false NOT NULL,
    is_completed boolean DEFAULT false NOT NULL,
    snapshot jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    short_drama_source_code text
);

-- TABLE: websides
CREATE TABLE IF NOT EXISTS public.websides (
    id bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    name text,
    url text,
    flag bigint DEFAULT '0'::bigint
);

-- COMMENT: TABLE websides
COMMENT ON TABLE public.websides IS '网页资源列表';

-- SEQUENCE: websides_id_seq
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = 'public.websides'::regclass AND attname = 'id' AND attidentity <> '')) THEN
    ALTER TABLE public.websides ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.websides_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);
  END IF;
END
$do$;

-- CONSTRAINT: admin_users admin_users_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'admin_users_pkey' AND conrelid = 'public.admin_users'::regclass)) THEN
    ALTER TABLE ONLY public.admin_users
    ADD CONSTRAINT admin_users_pkey PRIMARY KEY (user_id);
  END IF;
END
$do$;

-- CONSTRAINT: config2 config2_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'config2_pkey' AND conrelid = 'public.config2'::regclass)) THEN
    ALTER TABLE ONLY public.config2
    ADD CONSTRAINT config2_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: config config_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'config_pkey' AND conrelid = 'public.config'::regclass)) THEN
    ALTER TABLE ONLY public.config
    ADD CONSTRAINT config_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: contribute contribute_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'contribute_pkey' AND conrelid = 'public.contribute'::regclass)) THEN
    ALTER TABLE ONLY public.contribute
    ADD CONSTRAINT contribute_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: custom_live_resource custom_live_resource_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'custom_live_resource_pkey' AND conrelid = 'public.custom_live_resource'::regclass)) THEN
    ALTER TABLE ONLY public.custom_live_resource
    ADD CONSTRAINT custom_live_resource_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: custom_vod_resource custom_vod_resource_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'custom_vod_resource_pkey' AND conrelid = 'public.custom_vod_resource'::regclass)) THEN
    ALTER TABLE ONLY public.custom_vod_resource
    ADD CONSTRAINT custom_vod_resource_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: data_center data_center_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'data_center_pkey' AND conrelid = 'public.data_center'::regclass)) THEN
    ALTER TABLE ONLY public.data_center
    ADD CONSTRAINT data_center_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: douban_cache douban_cache_cache_key_key
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'douban_cache_cache_key_key' AND conrelid = 'public.douban_cache'::regclass)) THEN
    ALTER TABLE ONLY public.douban_cache
    ADD CONSTRAINT douban_cache_cache_key_key UNIQUE (cache_key);
  END IF;
END
$do$;

-- CONSTRAINT: douban_cache douban_cache_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'douban_cache_pkey' AND conrelid = 'public.douban_cache'::regclass)) THEN
    ALTER TABLE ONLY public.douban_cache
    ADD CONSTRAINT douban_cache_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: favorite favorite_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'favorite_pkey' AND conrelid = 'public.favorite'::regclass)) THEN
    ALTER TABLE ONLY public.favorite
    ADD CONSTRAINT favorite_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: profiles profiles_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'profiles_pkey' AND conrelid = 'public.profiles'::regclass)) THEN
    ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: reading_media_sources reading_media_source_unique
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'reading_media_source_unique' AND conrelid = 'public.reading_media_sources'::regclass)) THEN
    ALTER TABLE ONLY public.reading_media_sources
    ADD CONSTRAINT reading_media_source_unique UNIQUE (source_type, source_url);
  END IF;
END
$do$;

-- CONSTRAINT: reading_media_sources reading_media_sources_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'reading_media_sources_pkey' AND conrelid = 'public.reading_media_sources'::regclass)) THEN
    ALTER TABLE ONLY public.reading_media_sources
    ADD CONSTRAINT reading_media_sources_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: reading_sources reading_sources_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'reading_sources_pkey' AND conrelid = 'public.reading_sources'::regclass)) THEN
    ALTER TABLE ONLY public.reading_sources
    ADD CONSTRAINT reading_sources_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: reading_sources reading_sources_source_url_key
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'reading_sources_source_url_key' AND conrelid = 'public.reading_sources'::regclass)) THEN
    ALTER TABLE ONLY public.reading_sources
    ADD CONSTRAINT reading_sources_source_url_key UNIQUE (source_url);
  END IF;
END
$do$;

-- CONSTRAINT: resource resource_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'resource_pkey' AND conrelid = 'public.resource'::regclass)) THEN
    ALTER TABLE ONLY public.resource
    ADD CONSTRAINT resource_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: short_drama_follows short_drama_follows_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'short_drama_follows_pkey' AND conrelid = 'public.short_drama_follows'::regclass)) THEN
    ALTER TABLE ONLY public.short_drama_follows
    ADD CONSTRAINT short_drama_follows_pkey PRIMARY KEY (user_id, content_key);
  END IF;
END
$do$;

-- CONSTRAINT: short_drama_parsers short_drama_parsers_code_key
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'short_drama_parsers_code_key' AND conrelid = 'public.short_drama_parsers'::regclass)) THEN
    ALTER TABLE ONLY public.short_drama_parsers
    ADD CONSTRAINT short_drama_parsers_code_key UNIQUE (code);
  END IF;
END
$do$;

-- CONSTRAINT: short_drama_parsers short_drama_parsers_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'short_drama_parsers_pkey' AND conrelid = 'public.short_drama_parsers'::regclass)) THEN
    ALTER TABLE ONLY public.short_drama_parsers
    ADD CONSTRAINT short_drama_parsers_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: short_drama_sources short_drama_sources_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'short_drama_sources_pkey' AND conrelid = 'public.short_drama_sources'::regclass)) THEN
    ALTER TABLE ONLY public.short_drama_sources
    ADD CONSTRAINT short_drama_sources_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: user_sessions user_sessions_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'user_sessions_pkey' AND conrelid = 'public.user_sessions'::regclass)) THEN
    ALTER TABLE ONLY public.user_sessions
    ADD CONSTRAINT user_sessions_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: vip_admin_logs vip_admin_logs_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'vip_admin_logs_pkey' AND conrelid = 'public.vip_admin_logs'::regclass)) THEN
    ALTER TABLE ONLY public.vip_admin_logs
    ADD CONSTRAINT vip_admin_logs_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: vip_public_control_logs vip_public_control_logs_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'vip_public_control_logs_pkey' AND conrelid = 'public.vip_public_control_logs'::regclass)) THEN
    ALTER TABLE ONLY public.vip_public_control_logs
    ADD CONSTRAINT vip_public_control_logs_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: watch_progress watch_progress_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'watch_progress_pkey' AND conrelid = 'public.watch_progress'::regclass)) THEN
    ALTER TABLE ONLY public.watch_progress
    ADD CONSTRAINT watch_progress_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- CONSTRAINT: websides websides_pkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'websides_pkey' AND conrelid = 'public.websides'::regclass)) THEN
    ALTER TABLE ONLY public.websides
    ADD CONSTRAINT websides_pkey PRIMARY KEY (id);
  END IF;
END
$do$;

-- INDEX: idx_douban_cache_expires
CREATE INDEX IF NOT EXISTS idx_douban_cache_expires ON public.douban_cache USING btree (expires_at);

-- INDEX: idx_douban_cache_key
CREATE INDEX IF NOT EXISTS idx_douban_cache_key ON public.douban_cache USING btree (cache_key);

-- INDEX: idx_favorite_douban_id
CREATE INDEX IF NOT EXISTS idx_favorite_douban_id ON public.favorite USING btree (douban_id) WHERE (douban_id IS NOT NULL);

-- INDEX: idx_favorite_updated_at
CREATE INDEX IF NOT EXISTS idx_favorite_updated_at ON public.favorite USING btree (updated_at DESC);

-- INDEX: idx_favorite_user_douban
CREATE UNIQUE INDEX IF NOT EXISTS idx_favorite_user_douban ON public.favorite USING btree (uuid, douban_id) WHERE (douban_id IS NOT NULL);

-- INDEX: idx_favorite_uuid
CREATE INDEX IF NOT EXISTS idx_favorite_uuid ON public.favorite USING btree (uuid);

-- INDEX: idx_favorite_uuid_favorited_at
CREATE INDEX IF NOT EXISTS idx_favorite_uuid_favorited_at ON public.favorite USING btree (uuid, favorited_at DESC);

-- INDEX: idx_short_drama_follows_user_updated
CREATE INDEX IF NOT EXISTS idx_short_drama_follows_user_updated ON public.short_drama_follows USING btree (user_id, updated_at DESC);

-- INDEX: idx_short_drama_sources_code
CREATE UNIQUE INDEX IF NOT EXISTS idx_short_drama_sources_code ON public.short_drama_sources USING btree (code);

-- INDEX: idx_short_drama_sources_enabled_priority
CREATE INDEX IF NOT EXISTS idx_short_drama_sources_enabled_priority ON public.short_drama_sources USING btree (is_enabled, priority);

-- INDEX: reading_media_sources_published_order
CREATE INDEX IF NOT EXISTS reading_media_sources_published_order ON public.reading_media_sources USING btree (source_type, sort_order, id) WHERE (enabled = true);

-- INDEX: reading_sources_published_order
CREATE INDEX IF NOT EXISTS reading_sources_published_order ON public.reading_sources USING btree (sort_order, id) WHERE (enabled = true);

-- INDEX: user_sessions_user_device_uidx
CREATE UNIQUE INDEX IF NOT EXISTS user_sessions_user_device_uidx ON public.user_sessions USING btree (user_id, device_id);

-- INDEX: user_sessions_user_type_last_seen_idx
CREATE INDEX IF NOT EXISTS user_sessions_user_type_last_seen_idx ON public.user_sessions USING btree (user_id, device_type, last_seen_at DESC);

-- INDEX: vip_admin_logs_created_at_id_idx
CREATE INDEX IF NOT EXISTS vip_admin_logs_created_at_id_idx ON public.vip_admin_logs USING btree (created_at DESC, id DESC);

-- INDEX: vip_admin_logs_target_email_created_at_id_idx
CREATE INDEX IF NOT EXISTS vip_admin_logs_target_email_created_at_id_idx ON public.vip_admin_logs USING btree (lower(target_email), created_at DESC, id DESC);

-- INDEX: vip_admin_logs_target_user_created_at_id_idx
CREATE INDEX IF NOT EXISTS vip_admin_logs_target_user_created_at_id_idx ON public.vip_admin_logs USING btree (target_user_id, created_at DESC, id DESC);

-- INDEX: vip_public_control_logs_created_at_idx
CREATE INDEX IF NOT EXISTS vip_public_control_logs_created_at_idx ON public.vip_public_control_logs USING btree (created_at DESC, id DESC);

-- INDEX: watch_progress_user_content_key_idx
CREATE UNIQUE INDEX IF NOT EXISTS watch_progress_user_content_key_idx ON public.watch_progress USING btree (user_id, content_key);

-- INDEX: watch_progress_user_history_time_idx
CREATE INDEX IF NOT EXISTS watch_progress_user_history_time_idx ON public.watch_progress USING btree (user_id, history_time DESC);

-- TRIGGER: user_sessions limit_user_sessions_per_device_type
CREATE OR REPLACE TRIGGER limit_user_sessions_per_device_type AFTER INSERT OR UPDATE OF device_type, device_id, last_seen_at ON public.user_sessions FOR EACH ROW EXECUTE FUNCTION public.limit_user_sessions_per_device_type();

-- TRIGGER: profiles protect_profile_vip_fields_trigger
CREATE OR REPLACE TRIGGER protect_profile_vip_fields_trigger BEFORE INSERT OR UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.protect_profile_vip_fields();

-- TRIGGER: reading_media_sources reading_media_source_version
CREATE OR REPLACE TRIGGER reading_media_source_version BEFORE UPDATE ON public.reading_media_sources FOR EACH ROW EXECUTE FUNCTION public.bump_reading_source_version();

-- TRIGGER: reading_sources reading_source_version
CREATE OR REPLACE TRIGGER reading_source_version BEFORE UPDATE ON public.reading_sources FOR EACH ROW EXECUTE FUNCTION public.bump_reading_source_version();

-- TRIGGER: user_sessions trg_enforce_single_device_type
CREATE OR REPLACE TRIGGER trg_enforce_single_device_type BEFORE INSERT OR UPDATE ON public.user_sessions FOR EACH ROW EXECUTE FUNCTION public.enforce_single_session_per_device_type();

-- TRIGGER: favorite trigger_favorite_updated_at
CREATE OR REPLACE TRIGGER trigger_favorite_updated_at BEFORE UPDATE ON public.favorite FOR EACH ROW EXECUTE FUNCTION public.update_favorite_updated_at();

-- TRIGGER: short_drama_follows trigger_short_drama_follows_updated_at
CREATE OR REPLACE TRIGGER trigger_short_drama_follows_updated_at BEFORE UPDATE ON public.short_drama_follows FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- TRIGGER: short_drama_parsers trigger_short_drama_parsers_updated_at
CREATE OR REPLACE TRIGGER trigger_short_drama_parsers_updated_at BEFORE UPDATE ON public.short_drama_parsers FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- TRIGGER: short_drama_sources trigger_short_drama_sources_updated_at
CREATE OR REPLACE TRIGGER trigger_short_drama_sources_updated_at BEFORE UPDATE ON public.short_drama_sources FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- TRIGGER: watch_progress watch_progress_set_updated_at
CREATE OR REPLACE TRIGGER watch_progress_set_updated_at BEFORE UPDATE ON public.watch_progress FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- FK CONSTRAINT: custom_live_resource custom_live_resource_uuid_fkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'custom_live_resource_uuid_fkey' AND conrelid = 'public.custom_live_resource'::regclass)) THEN
    ALTER TABLE ONLY public.custom_live_resource
    ADD CONSTRAINT custom_live_resource_uuid_fkey FOREIGN KEY (uuid) REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE CASCADE;
  END IF;
END
$do$;

-- FK CONSTRAINT: custom_vod_resource custom_vod_resource_uid_fkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'custom_vod_resource_uid_fkey' AND conrelid = 'public.custom_vod_resource'::regclass)) THEN
    ALTER TABLE ONLY public.custom_vod_resource
    ADD CONSTRAINT custom_vod_resource_uid_fkey FOREIGN KEY (uid) REFERENCES public.profiles(id) ON DELETE SET DEFAULT;
  END IF;
END
$do$;

-- FK CONSTRAINT: favorite favorite_uuid_fkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'favorite_uuid_fkey' AND conrelid = 'public.favorite'::regclass)) THEN
    ALTER TABLE ONLY public.favorite
    ADD CONSTRAINT favorite_uuid_fkey FOREIGN KEY (uuid) REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE CASCADE;
  END IF;
END
$do$;

-- FK CONSTRAINT: profiles profiles_id_fkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'profiles_id_fkey' AND conrelid = 'public.profiles'::regclass)) THEN
    ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id);
  END IF;
END
$do$;

-- FK CONSTRAINT: short_drama_follows short_drama_follows_user_id_fkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'short_drama_follows_user_id_fkey' AND conrelid = 'public.short_drama_follows'::regclass)) THEN
    ALTER TABLE ONLY public.short_drama_follows
    ADD CONSTRAINT short_drama_follows_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
  END IF;
END
$do$;

-- FK CONSTRAINT: short_drama_sources short_drama_sources_parser_id_fkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'short_drama_sources_parser_id_fkey' AND conrelid = 'public.short_drama_sources'::regclass)) THEN
    ALTER TABLE ONLY public.short_drama_sources
    ADD CONSTRAINT short_drama_sources_parser_id_fkey FOREIGN KEY (parser_id) REFERENCES public.short_drama_parsers(id);
  END IF;
END
$do$;

-- FK CONSTRAINT: user_sessions user_sessions_user_id_fkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'user_sessions_user_id_fkey' AND conrelid = 'public.user_sessions'::regclass)) THEN
    ALTER TABLE ONLY public.user_sessions
    ADD CONSTRAINT user_sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
  END IF;
END
$do$;

-- FK CONSTRAINT: watch_progress watch_progress_user_id_fkey
DO $do$
BEGIN
  IF NOT (EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'watch_progress_user_id_fkey' AND conrelid = 'public.watch_progress'::regclass)) THEN
    ALTER TABLE ONLY public.watch_progress
    ADD CONSTRAINT watch_progress_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
  END IF;
END
$do$;

-- ROW SECURITY: admin_users
ALTER TABLE public.admin_users ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: config
ALTER TABLE public.config ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: config2
ALTER TABLE public.config2 ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: contribute
ALTER TABLE public.contribute ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: custom_live_resource
ALTER TABLE public.custom_live_resource ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: custom_vod_resource
ALTER TABLE public.custom_vod_resource ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: data_center
ALTER TABLE public.data_center ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: favorite
ALTER TABLE public.favorite ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: profiles
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: reading_media_sources
ALTER TABLE public.reading_media_sources ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: reading_sources
ALTER TABLE public.reading_sources ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: resource
ALTER TABLE public.resource ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: short_drama_follows
ALTER TABLE public.short_drama_follows ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: short_drama_parsers
ALTER TABLE public.short_drama_parsers ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: short_drama_sources
ALTER TABLE public.short_drama_sources ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: user_sessions
ALTER TABLE public.user_sessions ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: vip_admin_logs
ALTER TABLE public.vip_admin_logs ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: vip_public_control_logs
ALTER TABLE public.vip_public_control_logs ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: watch_progress
ALTER TABLE public.watch_progress ENABLE ROW LEVEL SECURITY;

-- ROW SECURITY: websides
ALTER TABLE public.websides ENABLE ROW LEVEL SECURITY;


-- ============================================================
-- 加固段：RLS、策略、公开资料视图、授权、定时任务（手写，非 pg_dump 产物）
-- ============================================================

-- douban_cache 旧库未开 RLS；开启且不建策略，仅经 SECURITY DEFINER RPC 访问。
ALTER TABLE public.douban_cache ENABLE ROW LEVEL SECURITY;

-- 统一重建 public 下全部策略，保证重复执行结果一致。
DO $do$
DECLARE
  p record;
BEGIN
  FOR p IN SELECT policyname, tablename FROM pg_policies WHERE schemaname = 'public' LOOP
    EXECUTE format('DROP POLICY %I ON public.%I', p.policyname, p.tablename);
  END LOOP;
END
$do$;

-- 运营配置：只读
CREATE POLICY config_read ON public.config FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY config2_read ON public.config2 FOR SELECT TO authenticated USING (true);
CREATE POLICY websides_read ON public.websides FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY data_center_read ON public.data_center FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY contribute_read ON public.contribute FOR SELECT TO anon, authenticated USING (true);

-- 资源源
CREATE POLICY resource_read_regular ON public.resource FOR SELECT TO anon, authenticated
  USING (vip_only IS NOT TRUE);
CREATE POLICY resource_read_valid_vip ON public.resource FOR SELECT TO authenticated
  USING (public.is_current_user_vip());
CREATE POLICY short_drama_sources_read ON public.short_drama_sources FOR SELECT TO anon, authenticated
  USING (is_enabled = true);
CREATE POLICY short_drama_parsers_read ON public.short_drama_parsers FOR SELECT TO anon, authenticated
  USING (is_enabled = true);
CREATE POLICY reading_sources_read ON public.reading_sources FOR SELECT TO authenticated
  USING (enabled = true);
CREATE POLICY reading_media_sources_read ON public.reading_media_sources FOR SELECT TO authenticated
  USING (enabled = true);

-- 用户自建点播源：所有人可读，仅作者可写（旧库 UPDATE 的 USING 为 true）
CREATE POLICY custom_vod_resource_read ON public.custom_vod_resource FOR SELECT TO anon, authenticated
  USING (true);
CREATE POLICY custom_vod_resource_insert_own ON public.custom_vod_resource FOR INSERT TO authenticated
  WITH CHECK ((SELECT auth.uid()) = uid);
CREATE POLICY custom_vod_resource_update_own ON public.custom_vod_resource FOR UPDATE TO authenticated
  USING ((SELECT auth.uid()) = uid) WITH CHECK ((SELECT auth.uid()) = uid);
CREATE POLICY custom_vod_resource_delete_own ON public.custom_vod_resource FOR DELETE TO authenticated
  USING ((SELECT auth.uid()) = uid);

-- 用户自建直播源：仅本人（旧库为任何人可增删改）
CREATE POLICY custom_live_resource_own ON public.custom_live_resource FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = uuid) WITH CHECK ((SELECT auth.uid()) = uuid);

-- 用户数据：仅本人（旧库 favorite 全员可读）
CREATE POLICY favorite_own ON public.favorite FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = uuid) WITH CHECK ((SELECT auth.uid()) = uuid);
CREATE POLICY short_drama_follows_own ON public.short_drama_follows FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = user_id) WITH CHECK ((SELECT auth.uid()) = user_id);
CREATE POLICY user_sessions_own ON public.user_sessions FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = user_id) WITH CHECK ((SELECT auth.uid()) = user_id);
CREATE POLICY watch_progress_own ON public.watch_progress FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = user_id) WITH CHECK ((SELECT auth.uid()) = user_id);

-- profiles：仅本人可读写（旧库全员可读，含 email）；VIP 字段由 protect_profile_vip_fields 触发器保护
CREATE POLICY profiles_select_own ON public.profiles FOR SELECT TO authenticated
  USING ((SELECT auth.uid()) = id);
CREATE POLICY profiles_insert_own ON public.profiles FOR INSERT TO authenticated
  WITH CHECK ((SELECT auth.uid()) = id);
CREATE POLICY profiles_update_own ON public.profiles FOR UPDATE TO authenticated
  USING ((SELECT auth.uid()) = id) WITH CHECK ((SELECT auth.uid()) = id);

-- admin_users、vip_admin_logs、vip_public_control_logs、douban_cache：不建策略，仅经 RPC 访问。

-- 公开资料视图：只暴露非敏感字段，供用户列表与用户数统计使用。
-- 以视图所有者身份执行（security_invoker = false），因此能越过 profiles 的本人策略，只能加列，不能加 email 等字段。
CREATE OR REPLACE VIEW public.profiles_public WITH (security_invoker = false) AS
  SELECT id, username, avatar_url, website, gender, updated_at FROM public.profiles;
COMMENT ON VIEW public.profiles_public IS '公开用户资料（不含 email、cdkey、VIP 字段）';

-- ============================================================
-- 授权：先全部收回，再按最小权限授予
-- ============================================================
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon, authenticated;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon, authenticated;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC, anon, authenticated;

GRANT SELECT ON public.config, public.websides, public.data_center, public.contribute, public.resource,
  public.short_drama_sources, public.short_drama_parsers, public.custom_vod_resource, public.profiles_public
  TO anon, authenticated;
GRANT SELECT ON public.config2, public.reading_sources, public.reading_media_sources TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.custom_vod_resource TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.custom_live_resource, public.favorite,
  public.short_drama_follows, public.user_sessions, public.watch_progress TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.profiles TO authenticated;

GRANT EXECUTE ON FUNCTION public.douban_cache_get(text, jsonb), public.douban_cache_set(text, jsonb, jsonb)
  TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_vip_access(), public.is_current_user_vip() TO authenticated;
-- VIP 管理 RPC 内部均校验 is_vip_admin()，只对登录用户开放调用入口。
DO $do$
DECLARE
  f record;
BEGIN
  FOR f IN
    SELECT p.oid::regprocedure AS sig FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname LIKE 'admin\_%'
  LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.sig);
  END LOOP;
END
$do$;

-- ============================================================
-- 定时任务：每天 00:05 清理过期豆瓣缓存（同名任务 cron.schedule 会覆盖）
-- ============================================================
CREATE EXTENSION IF NOT EXISTS pg_cron;
SELECT cron.schedule('clean-douban-cache', '5 0 * * *', $cron$DELETE FROM public.douban_cache WHERE expires_at < now()$cron$);

COMMIT;
