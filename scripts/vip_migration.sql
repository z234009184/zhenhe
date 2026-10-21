-- =====================================================
-- 蛋蛋不语 - 搜索前服务端 VIP 授权迁移
-- 执行方式：审计线上数据、RLS 和 Grant 后，在 Supabase SQL Editor 中整段执行
-- =====================================================

BEGIN;

-- =====================================================
-- 1. 确保 profiles 表具备 VIP 字段
-- =====================================================
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS vip_status BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS vip_expire_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS vip_level INTEGER DEFAULT 0;

COMMENT ON COLUMN public.profiles.vip_status IS 'VIP 是否有效';
COMMENT ON COLUMN public.profiles.vip_expire_at IS 'VIP 到期时间';
COMMENT ON COLUMN public.profiles.vip_level IS 'VIP 等级：0=免费用户, 1=月费VIP';

-- =====================================================
-- 2. 确保 resource 表具备会员源标记
-- =====================================================
ALTER TABLE public.resource
  ADD COLUMN IF NOT EXISTS vip_only BOOLEAN DEFAULT false;

COMMENT ON COLUMN public.resource.vip_only IS '是否为 VIP 专属影视源';

-- =====================================================
-- 3. VIP 服务端授权函数
-- =====================================================
-- 权限判断只使用当前 JWT 的 auth.uid() 和数据库时间。
CREATE OR REPLACE FUNCTION public.is_current_user_vip()
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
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

REVOKE ALL ON FUNCTION public.is_current_user_vip() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_current_user_vip() TO authenticated;

-- 搜索前强校验 RPC：不接收 user_id，避免客户端查询或伪造其他用户。
CREATE OR REPLACE FUNCTION public.get_my_vip_access()
RETURNS TABLE (
  is_vip BOOLEAN,
  vip_expire_at TIMESTAMPTZ
)
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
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

REVOKE ALL ON FUNCTION public.get_my_vip_access() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_my_vip_access() TO authenticated;

-- =====================================================
-- 4. resource 表 RLS：旧版客户端无需升级
-- =====================================================
-- PostgreSQL 的多条 permissive SELECT policy 使用 OR 组合。若线上已有其他
-- resource SELECT/ALL policy，必须先人工审计，避免旧的宽松策略绕过会员限制。
DO $$
DECLARE
  unexpected_policies TEXT;
BEGIN
  SELECT string_agg(policyname, ', ' ORDER BY policyname)
  INTO unexpected_policies
  FROM pg_policies
  WHERE schemaname = 'public'
    AND tablename = 'resource'
    AND cmd IN ('SELECT', 'ALL')
    AND policyname NOT IN (
      'resource_read_regular',
      'resource_read_valid_vip'
    );

  IF unexpected_policies IS NOT NULL THEN
    RAISE EXCEPTION
      'resource 表存在未审计的 SELECT/ALL RLS 策略: %',
      unexpected_policies;
  END IF;
END;
$$;

ALTER TABLE public.resource ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS resource_read_regular ON public.resource;
CREATE POLICY resource_read_regular
  ON public.resource
  FOR SELECT
  TO anon, authenticated
  USING (vip_only IS NOT TRUE);

DROP POLICY IF EXISTS resource_read_valid_vip ON public.resource;
CREATE POLICY resource_read_valid_vip
  ON public.resource
  FOR SELECT
  TO authenticated
  USING (public.is_current_user_vip());

-- =====================================================
-- 5. profiles VIP 字段写保护
-- =====================================================
-- Dashboard/迁移脚本、service_role 以及现有 VIP 管理员 RPC 可以修改会员字段；
-- 普通登录用户的 INSERT 强制使用默认值，UPDATE 则静默保留旧值，避免破坏
-- 旧版客户端把整行资料 upsert 回 profiles 的兼容行为。
CREATE OR REPLACE FUNCTION public.can_manage_vip_fields()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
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

REVOKE ALL ON FUNCTION public.can_manage_vip_fields() FROM PUBLIC;

CREATE OR REPLACE FUNCTION public.protect_profile_vip_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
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

REVOKE ALL ON FUNCTION public.protect_profile_vip_fields() FROM PUBLIC;

DROP TRIGGER IF EXISTS protect_profile_vip_fields_trigger
  ON public.profiles;
CREATE TRIGGER protect_profile_vip_fields_trigger
BEFORE INSERT OR UPDATE ON public.profiles
FOR EACH ROW
EXECUTE FUNCTION public.protect_profile_vip_fields();

COMMIT;

-- =====================================================
-- 回滚脚本（如需回滚，按需执行）
-- =====================================================
-- DROP TRIGGER IF EXISTS protect_profile_vip_fields_trigger ON public.profiles;
-- DROP FUNCTION IF EXISTS public.protect_profile_vip_fields();
-- DROP FUNCTION IF EXISTS public.can_manage_vip_fields();
-- DROP POLICY IF EXISTS resource_read_valid_vip ON public.resource;
-- DROP POLICY IF EXISTS resource_read_regular ON public.resource;
-- DROP FUNCTION IF EXISTS public.get_my_vip_access();
-- DROP FUNCTION IF EXISTS public.is_current_user_vip();
-- ALTER TABLE public.resource DROP COLUMN IF EXISTS vip_only;
-- ALTER TABLE public.profiles DROP COLUMN IF EXISTS vip_level;
-- ALTER TABLE public.profiles DROP COLUMN IF EXISTS vip_expire_at;
-- ALTER TABLE public.profiles DROP COLUMN IF EXISTS vip_status;
