-- ============================================================
-- 003 验收：旧对象已删除，保留对象仍在；随后应再跑 002 验收脚本。
-- 用法：BEGIN; [\i 002]; \i 003; \i 本文件; \i 002 验收; ROLLBACK;
-- ============================================================
\set ON_ERROR_STOP on
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
             WHERE n.nspname = 'public'
               AND (p.proname LIKE 'admin\_extend\_vip%' OR p.proname LIKE 'admin\_reduce\_vip%'
                    OR p.proname IN ('admin_cancel_vip_by_email', 'admin_get_vip_user_by_email', 'admin_list_vip_logs'))) THEN
    RAISE EXCEPTION '断言失败：旧会员管理函数仍存在';
  END IF;
  IF to_regclass('public.vip_admin_logs') IS NOT NULL THEN
    RAISE EXCEPTION '断言失败：vip_admin_logs 仍存在';
  END IF;
  IF EXISTS (SELECT 1 FROM information_schema.columns
             WHERE table_schema = 'public'
               AND ((table_name = 'profiles' AND column_name IN ('cdkey', 'vip_level'))
                 OR (table_name = 'config' AND column_name IN ('vip_price_monthly', 'vip_pay_type')))) THEN
    RAISE EXCEPTION '断言失败：废弃列仍存在';
  END IF;
  IF to_regprocedure('public.admin_get_vip_public_control()') IS NULL
     OR to_regprocedure('public.admin_set_vip_public_control(boolean)') IS NULL
     OR to_regclass('public.vip_public_control_logs') IS NULL THEN
    RAISE EXCEPTION '断言失败：VIP 对外开关相关对象不应被删除';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                 WHERE table_schema = 'public' AND table_name = 'config' AND column_name = 'vip_qrcode_wx') THEN
    RAISE EXCEPTION '断言失败：收款码字段不应被删除';
  END IF;
END $$;
SELECT '003 验收通过' AS result;
