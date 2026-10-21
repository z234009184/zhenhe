-- VIP 对外开放开关。
-- 在 Supabase Dashboard -> SQL Editor 执行；先部署本迁移，再发布客户端。

ALTER TABLE public.config
  ADD COLUMN IF NOT EXISTS vip_public_enabled BOOLEAN NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS vip_public_updated_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS vip_public_updated_by UUID;

UPDATE public.config
SET vip_public_updated_at = COALESCE(vip_public_updated_at, NOW())
WHERE vip_public_updated_at IS NULL;

COMMENT ON COLUMN public.config.vip_public_enabled IS
  '是否向非 VIP 用户展示 VIP 推广、入口、专属功能和开通引导';

CREATE TABLE IF NOT EXISTS public.vip_public_control_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_user_id UUID NOT NULL,
  previous_enabled BOOLEAN NOT NULL,
  current_enabled BOOLEAN NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.vip_public_control_logs ENABLE ROW LEVEL SECURITY;

CREATE INDEX IF NOT EXISTS vip_public_control_logs_created_at_idx
  ON public.vip_public_control_logs (created_at DESC, id DESC);

CREATE OR REPLACE FUNCTION public.admin_get_vip_public_control()
RETURNS TABLE (
  vip_public_enabled BOOLEAN,
  vip_public_updated_at TIMESTAMPTZ,
  vip_public_updated_by UUID
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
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

CREATE OR REPLACE FUNCTION public.admin_set_vip_public_control(
  p_enabled BOOLEAN
)
RETURNS TABLE (
  vip_public_enabled BOOLEAN,
  vip_public_updated_at TIMESTAMPTZ,
  vip_public_updated_by UUID
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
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

REVOKE ALL ON FUNCTION public.admin_get_vip_public_control() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_set_vip_public_control(BOOLEAN) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.admin_get_vip_public_control() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_vip_public_control(BOOLEAN) TO authenticated;
