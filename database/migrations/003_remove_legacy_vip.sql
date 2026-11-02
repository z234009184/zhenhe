-- ============================================================
-- 003 删除旧会员体系（OpenSpec: add-coin-invite-membership 任务 7.2）
--
-- 前置：002 已执行，且新客户端已改用金币兑换与新管理接口。
-- 执行前先备份结构：pg_dump --schema-only；在单个事务中执行。
-- 回滚：按 000_baseline.sql 中原定义重建被删函数、vip_admin_logs 与列（数据不可恢复，新库无存量）。
-- 保留：admin_get_vip_public_control / admin_set_vip_public_control、vip_public_control_logs、收款码字段。
-- ============================================================

-- 1. 字段保护函数去掉 vip_level（必须先于删列）
CREATE OR REPLACE FUNCTION public.protect_profile_vip_fields() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  wallet_write boolean := COALESCE(current_setting('zhenhe.allow_wallet_write', true), '') = 'on';
  privileged boolean := COALESCE(auth.role(), '') IN ('', 'service_role');
BEGIN
  -- 邀请码：插入时由服务端生成（特权写入可显式指定），之后客户端不可修改。
  IF TG_OP = 'INSERT' THEN
    IF NOT privileged OR NEW.invite_code IS NULL THEN
      NEW.invite_code := public._generate_invite_code();
    END IF;
    IF NOT (wallet_write OR privileged) THEN
      NEW.coin_balance := 0;
    END IF;
  ELSE
    IF NOT privileged THEN
      NEW.invite_code := OLD.invite_code;
    END IF;
    IF NOT (wallet_write OR privileged) THEN
      NEW.coin_balance := OLD.coin_balance;
    END IF;
  END IF;

  -- 会员字段：管理员 / 服务端或钱包内部函数可写，其余恢复旧值。
  IF wallet_write OR public.can_manage_vip_fields() THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    NEW.vip_status := false;
    NEW.vip_expire_at := NULL;
    RETURN NEW;
  END IF;

  NEW.vip_status := OLD.vip_status;
  NEW.vip_expire_at := OLD.vip_expire_at;
  RETURN NEW;
END;
$$;

-- 2. 删除旧的按档位加减 / 取消会员、旧查询与旧日志函数
DROP FUNCTION IF EXISTS
  public.admin_cancel_vip_by_email(text),
  public.admin_extend_vip_by_email(text),
  public.admin_extend_vip_7_days_by_email(text),
  public.admin_extend_vip_3_months_by_email(text),
  public.admin_extend_vip_6_months_by_email(text),
  public.admin_extend_vip_1_year_by_email(text),
  public.admin_reduce_vip_by_email(text),
  public.admin_reduce_vip_7_days_by_email(text),
  public.admin_reduce_vip_3_months_by_email(text),
  public.admin_reduce_vip_6_months_by_email(text),
  public.admin_reduce_vip_1_year_by_email(text),
  public.admin_get_vip_user_by_email(text),
  public.admin_list_vip_logs(uuid, text, text, timestamptz, uuid, integer);

-- 3. 删除旧会员操作日志表
DROP TABLE IF EXISTS public.vip_admin_logs;

-- 4. 删除废弃列
ALTER TABLE public.profiles
  DROP COLUMN IF EXISTS cdkey,
  DROP COLUMN IF EXISTS vip_level;

ALTER TABLE public.config
  DROP COLUMN IF EXISTS vip_price_monthly,
  DROP COLUMN IF EXISTS vip_pay_type;
