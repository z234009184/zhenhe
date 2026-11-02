-- ============================================================
-- 002 金币、邀请与会员兑换（OpenSpec: add-coin-invite-membership）
--
-- 只新增，不删除旧会员体系（旧物在 003 中删除）。
-- 执行方式：在单个事务中执行；先 BEGIN; \i 本文件; \i 验收脚本; ROLLBACK; 试跑。
-- 回滚语句见文件末尾注释。
-- ============================================================

-- ------------------------------------------------------------
-- 1. profiles 新增邀请码与金币余额
-- ------------------------------------------------------------
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS invite_code text,
  ADD COLUMN IF NOT EXISTS coin_balance bigint NOT NULL DEFAULT 0;

ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_coin_balance_nonneg CHECK (coin_balance >= 0);

CREATE UNIQUE INDEX IF NOT EXISTS profiles_invite_code_key
  ON public.profiles (invite_code);

COMMENT ON COLUMN public.profiles.invite_code IS '邀请码：6 位，不含易混淆字符，资料创建时自动生成，客户端不可修改';
COMMENT ON COLUMN public.profiles.coin_balance IS '金币余额：只能由服务端函数修改，每次变动写 coin_ledger';

-- 邀请码生成：去掉 0/O/1/I/L，冲突时重试。
CREATE OR REPLACE FUNCTION public._generate_invite_code() RETURNS text
    LANGUAGE plpgsql VOLATILE
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  code text;
BEGIN
  LOOP
    code := '';
    FOR i IN 1..6 LOOP
      code := code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    END LOOP;
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.profiles WHERE invite_code = code);
  END LOOP;
  RETURN code;
END;
$$;

-- ------------------------------------------------------------
-- 2. 字段保护：会员字段、金币余额与邀请码
--    内部函数通过事务级标记 zhenhe.allow_wallet_write 放行余额与会员字段写入。
-- ------------------------------------------------------------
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
    NEW.vip_level := 0;
    RETURN NEW;
  END IF;

  NEW.vip_status := OLD.vip_status;
  NEW.vip_expire_at := OLD.vip_expire_at;
  NEW.vip_level := OLD.vip_level;
  RETURN NEW;
END;
$$;

-- 为现有资料回填邀请码后设为必填。
UPDATE public.profiles SET invite_code = public._generate_invite_code() WHERE invite_code IS NULL;
ALTER TABLE public.profiles ALTER COLUMN invite_code SET NOT NULL;

-- ------------------------------------------------------------
-- 3. 新表
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.invite_bindings (
    invitee_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    inviter_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT invite_bindings_not_self CHECK (invitee_id <> inviter_id)
);
CREATE INDEX IF NOT EXISTS invite_bindings_inviter_idx ON public.invite_bindings (inviter_id, created_at DESC);
COMMENT ON TABLE public.invite_bindings IS '邀请关系：仅在注册时由 auth.users 触发器写入，不提供修改接口';

CREATE TABLE IF NOT EXISTS public.coin_packages (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL CHECK (char_length(trim(name)) > 0),
    price_cents integer NOT NULL CHECK (price_cents > 0),
    coins integer NOT NULL CHECK (coins > 0),
    enabled boolean NOT NULL DEFAULT true,
    sort integer NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.coin_packages IS '充值套餐：价格（分）与金币数，管理员可配置';

CREATE TABLE IF NOT EXISTS public.vip_plans (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL CHECK (char_length(trim(name)) > 0),
    days integer NOT NULL CHECK (days > 0),
    coin_cost integer NOT NULL CHECK (coin_cost > 0),
    enabled boolean NOT NULL DEFAULT true,
    sort integer NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.vip_plans IS '会员兑换套餐：天数与所需金币，管理员可配置';

CREATE TABLE IF NOT EXISTS public.membership_settings (
    id smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    invite_reward_rate numeric(5, 4) NOT NULL DEFAULT 0 CHECK (invite_reward_rate >= 0 AND invite_reward_rate <= 1),
    invite_reward_cap integer NOT NULL DEFAULT 0 CHECK (invite_reward_cap >= 0),
    updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.membership_settings IS '会员体系全局参数（单行）：邀请奖励比例与单次上限';

CREATE TABLE IF NOT EXISTS public.recharge_orders (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    package_id uuid REFERENCES public.coin_packages(id) ON DELETE SET NULL,
    package_name text NOT NULL,
    price_cents integer NOT NULL,
    coins integer NOT NULL,
    is_first boolean NOT NULL,
    operator_id uuid,
    note text,
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS recharge_orders_user_idx ON public.recharge_orders (user_id, created_at DESC);
COMMENT ON TABLE public.recharge_orders IS '充值记录：保存套餐快照，is_first 标记首充';

CREATE TABLE IF NOT EXISTS public.invite_rewards (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    inviter_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    invitee_id uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
    recharge_order_id uuid NOT NULL REFERENCES public.recharge_orders(id) ON DELETE CASCADE,
    rate numeric(5, 4) NOT NULL,
    coins bigint NOT NULL CHECK (coins >= 0),
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS invite_rewards_inviter_idx ON public.invite_rewards (inviter_id);
COMMENT ON TABLE public.invite_rewards IS '邀请奖励：每个被邀请人最多一条（首充触发）';

CREATE TABLE IF NOT EXISTS public.vip_exchanges (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    plan_id uuid REFERENCES public.vip_plans(id) ON DELETE SET NULL,
    plan_name text NOT NULL,
    days integer NOT NULL,
    coin_cost integer NOT NULL,
    old_expire_at timestamptz,
    new_expire_at timestamptz NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS vip_exchanges_user_idx ON public.vip_exchanges (user_id, created_at DESC);
COMMENT ON TABLE public.vip_exchanges IS '会员兑换记录：保存套餐快照与兑换前后到期时间';

CREATE TABLE IF NOT EXISTS public.coin_ledger (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    delta bigint NOT NULL CHECK (delta <> 0),
    balance_after bigint NOT NULL CHECK (balance_after >= 0),
    kind text NOT NULL CHECK (kind IN ('recharge', 'invite_reward', 'vip_exchange', 'admin_adjust')),
    ref_id uuid,
    note text,
    operator_id uuid,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS coin_ledger_user_idx ON public.coin_ledger (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS coin_ledger_created_idx ON public.coin_ledger (created_at DESC);
COMMENT ON TABLE public.coin_ledger IS '金币流水：唯一账本，累计 delta 等于当前余额';

CREATE OR REPLACE TRIGGER coin_packages_set_updated_at BEFORE UPDATE ON public.coin_packages
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE OR REPLACE TRIGGER vip_plans_set_updated_at BEFORE UPDATE ON public.vip_plans
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE OR REPLACE TRIGGER membership_settings_set_updated_at BEFORE UPDATE ON public.membership_settings
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ------------------------------------------------------------
-- 4. 注册时绑定邀请人（auth.users 插入触发器，任何异常都不影响注册）
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user_invite() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_code text;
  v_inviter uuid;
BEGIN
  BEGIN
    v_code := upper(trim(COALESCE(NEW.raw_user_meta_data ->> 'invite_code', '')));
    IF v_code <> '' THEN
      SELECT p.id INTO v_inviter FROM public.profiles p WHERE p.invite_code = v_code;
      IF v_inviter IS NOT NULL AND v_inviter <> NEW.id THEN
        INSERT INTO public.invite_bindings (invitee_id, inviter_id)
        VALUES (NEW.id, v_inviter)
        ON CONFLICT (invitee_id) DO NOTHING;
      END IF;
    END IF;
  EXCEPTION WHEN others THEN
    RAISE WARNING 'handle_new_user_invite 已跳过: %', SQLERRM;
  END;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER on_auth_user_created_invite AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user_invite();

-- ------------------------------------------------------------
-- 5. 内部函数（不对任何客户端角色开放）
-- ------------------------------------------------------------
-- 资料行由客户端在注册后创建，钱包入口先补建，避免「已注册但无资料」时失败。
CREATE OR REPLACE FUNCTION public._ensure_profile(p_uid uuid) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
BEGIN
  INSERT INTO public.profiles (id, email)
  SELECT u.id, u.email FROM auth.users u WHERE u.id = p_uid
  ON CONFLICT (id) DO NOTHING;
END;
$$;

-- 余额变动唯一入口：锁定资料行、校验非负、更新余额并写流水。
CREATE OR REPLACE FUNCTION public._apply_coin_delta(
    p_uid uuid, p_delta bigint, p_kind text, p_ref uuid, p_note text, p_operator uuid
) RETURNS bigint
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_balance bigint;
BEGIN
  IF p_delta IS NULL OR p_delta = 0 THEN
    RAISE EXCEPTION 'invalid_amount';
  END IF;

  SELECT coin_balance INTO v_balance FROM public.profiles WHERE id = p_uid FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'user_not_found';
  END IF;
  IF v_balance + p_delta < 0 THEN
    RAISE EXCEPTION 'insufficient_balance';
  END IF;

  PERFORM set_config('zhenhe.allow_wallet_write', 'on', true);
  UPDATE public.profiles SET coin_balance = v_balance + p_delta WHERE id = p_uid;
  PERFORM set_config('zhenhe.allow_wallet_write', 'off', true);

  INSERT INTO public.coin_ledger (user_id, delta, balance_after, kind, ref_id, note, operator_id)
  VALUES (p_uid, p_delta, v_balance + p_delta, p_kind, p_ref, p_note, p_operator);

  RETURN v_balance + p_delta;
END;
$$;

CREATE OR REPLACE FUNCTION public._require_vip_admin() RETURNS void
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_vip_admin() THEN
    RAISE EXCEPTION 'permission_denied';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public._find_user_by_email(p_email text) RETURNS uuid
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_uid uuid;
BEGIN
  SELECT u.id INTO v_uid FROM auth.users u WHERE lower(u.email) = lower(trim(COALESCE(p_email, ''))) LIMIT 1;
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'user_not_found';
  END IF;
  RETURN v_uid;
END;
$$;

CREATE OR REPLACE FUNCTION public._mask_email(p_email text) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO 'public', 'pg_temp'
    AS $$
  SELECT CASE
    WHEN p_email IS NULL OR position('@' IN p_email) <= 1 THEN '***'
    ELSE left(p_email, 1) || '***' || substr(p_email, position('@' IN p_email))
  END;
$$;

-- ------------------------------------------------------------
-- 6. 用户函数
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.check_invite_code(p_code text) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles WHERE invite_code = upper(trim(COALESCE(p_code, '')))
  );
$$;

CREATE OR REPLACE FUNCTION public.get_my_wallet()
RETURNS TABLE (
    coin_balance bigint,
    invite_code text,
    vip_expire_at timestamptz,
    is_vip boolean,
    has_inviter boolean,
    invitee_count integer,
    invite_reward_total bigint
)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'not_authenticated';
  END IF;
  PERFORM public._ensure_profile(v_uid);

  RETURN QUERY
  SELECT
    p.coin_balance,
    p.invite_code,
    p.vip_expire_at,
    (COALESCE(p.vip_status, false) AND p.vip_expire_at IS NOT NULL AND p.vip_expire_at > now()),
    EXISTS (SELECT 1 FROM public.invite_bindings b WHERE b.invitee_id = v_uid),
    (SELECT count(*)::integer FROM public.invite_bindings b WHERE b.inviter_id = v_uid),
    (SELECT COALESCE(sum(r.coins), 0)::bigint FROM public.invite_rewards r WHERE r.inviter_id = v_uid)
  FROM public.profiles p
  WHERE p.id = v_uid;
END;
$$;

CREATE OR REPLACE FUNCTION public.list_my_coin_ledger(p_before timestamptz DEFAULT NULL, p_limit integer DEFAULT 20)
RETURNS TABLE (id uuid, delta bigint, balance_after bigint, kind text, note text, created_at timestamptz)
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
  SELECT l.id, l.delta, l.balance_after, l.kind, l.note, l.created_at
  FROM public.coin_ledger l
  WHERE l.user_id = auth.uid()
    AND (p_before IS NULL OR l.created_at < p_before)
  ORDER BY l.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit, 20), 1), 100);
$$;

CREATE OR REPLACE FUNCTION public.list_my_invitees(p_limit integer DEFAULT 20, p_offset integer DEFAULT 0)
RETURNS TABLE (masked_email text, registered_at timestamptz, has_recharged boolean, reward_coins bigint)
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
  SELECT
    public._mask_email(u.email),
    b.created_at,
    EXISTS (SELECT 1 FROM public.recharge_orders o WHERE o.user_id = b.invitee_id),
    COALESCE((SELECT r.coins FROM public.invite_rewards r WHERE r.invitee_id = b.invitee_id), 0)::bigint
  FROM public.invite_bindings b
  JOIN auth.users u ON u.id = b.invitee_id
  WHERE b.inviter_id = auth.uid()
  ORDER BY b.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit, 20), 1), 100)
  OFFSET GREATEST(COALESCE(p_offset, 0), 0);
$$;

CREATE OR REPLACE FUNCTION public.exchange_vip(p_plan_id uuid)
RETURNS TABLE (coin_balance bigint, vip_expire_at timestamptz)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_plan public.vip_plans%ROWTYPE;
  v_old_status boolean;
  v_old_expire timestamptz;
  v_new_expire timestamptz;
  v_exchange uuid;
  v_balance bigint;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'not_authenticated';
  END IF;
  PERFORM public._ensure_profile(v_uid);

  SELECT * INTO v_plan FROM public.vip_plans WHERE id = p_plan_id AND enabled;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'invalid_plan';
  END IF;

  SELECT p.vip_status, p.vip_expire_at INTO v_old_status, v_old_expire
  FROM public.profiles p WHERE p.id = v_uid FOR UPDATE;

  -- 未到期顺延，已过期或未开通从现在起算。
  v_new_expire := GREATEST(
    CASE WHEN COALESCE(v_old_status, false) THEN COALESCE(v_old_expire, now()) ELSE now() END,
    now()
  ) + make_interval(days => v_plan.days);

  INSERT INTO public.vip_exchanges (user_id, plan_id, plan_name, days, coin_cost, old_expire_at, new_expire_at)
  VALUES (v_uid, v_plan.id, v_plan.name, v_plan.days, v_plan.coin_cost, v_old_expire, v_new_expire)
  RETURNING id INTO v_exchange;

  v_balance := public._apply_coin_delta(v_uid, -v_plan.coin_cost, 'vip_exchange', v_exchange, v_plan.name, NULL);

  PERFORM set_config('zhenhe.allow_wallet_write', 'on', true);
  UPDATE public.profiles SET vip_status = true, vip_expire_at = v_new_expire WHERE id = v_uid;
  PERFORM set_config('zhenhe.allow_wallet_write', 'off', true);

  RETURN QUERY SELECT v_balance, v_new_expire;
END;
$$;

-- ------------------------------------------------------------
-- 7. 管理函数（内部先校验管理员身份）
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_recharge(p_email text, p_package_id uuid, p_note text DEFAULT NULL)
RETURNS TABLE (user_id uuid, coin_balance bigint, is_first boolean, inviter_reward bigint)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_uid uuid;
  v_inviter uuid;
  v_pkg public.coin_packages%ROWTYPE;
  v_first boolean;
  v_order uuid;
  v_balance bigint;
  v_rate numeric(5, 4);
  v_cap integer;
  v_reward bigint := 0;
  v_reward_id uuid;
BEGIN
  PERFORM public._require_vip_admin();
  v_uid := public._find_user_by_email(p_email);
  PERFORM public._ensure_profile(v_uid);

  SELECT * INTO v_pkg FROM public.coin_packages WHERE id = p_package_id AND enabled;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'invalid_package';
  END IF;

  SELECT b.inviter_id INTO v_inviter FROM public.invite_bindings b WHERE b.invitee_id = v_uid;

  -- 被邀请人与邀请人按 id 升序加锁，避免并发入账互相等待。
  IF v_inviter IS NOT NULL THEN
    PERFORM public._ensure_profile(v_inviter);
    PERFORM 1 FROM public.profiles WHERE id IN (v_uid, v_inviter) ORDER BY id FOR UPDATE;
  ELSE
    PERFORM 1 FROM public.profiles WHERE id = v_uid FOR UPDATE;
  END IF;

  v_first := NOT EXISTS (SELECT 1 FROM public.recharge_orders o WHERE o.user_id = v_uid);

  INSERT INTO public.recharge_orders (user_id, package_id, package_name, price_cents, coins, is_first, operator_id, note)
  VALUES (v_uid, v_pkg.id, v_pkg.name, v_pkg.price_cents, v_pkg.coins, v_first, auth.uid(), NULLIF(trim(p_note), ''))
  RETURNING id INTO v_order;

  v_balance := public._apply_coin_delta(v_uid, v_pkg.coins, 'recharge', v_order, v_pkg.name, auth.uid());

  IF v_first AND v_inviter IS NOT NULL THEN
    SELECT s.invite_reward_rate, s.invite_reward_cap INTO v_rate, v_cap
    FROM public.membership_settings s WHERE s.id = 1;
    v_reward := LEAST(floor(v_pkg.coins * COALESCE(v_rate, 0))::bigint, COALESCE(v_cap, 0));

    INSERT INTO public.invite_rewards (inviter_id, invitee_id, recharge_order_id, rate, coins)
    VALUES (v_inviter, v_uid, v_order, COALESCE(v_rate, 0), v_reward)
    ON CONFLICT (invitee_id) DO NOTHING
    RETURNING id INTO v_reward_id;

    IF v_reward_id IS NULL THEN
      v_reward := 0;
    ELSIF v_reward > 0 THEN
      PERFORM public._apply_coin_delta(v_inviter, v_reward, 'invite_reward', v_reward_id, '邀请奖励', auth.uid());
    END IF;
  END IF;

  RETURN QUERY SELECT v_uid, v_balance, v_first, v_reward;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_adjust_coins(p_email text, p_delta bigint, p_note text)
RETURNS TABLE (user_id uuid, coin_balance bigint)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_uid uuid;
  v_balance bigint;
BEGIN
  PERFORM public._require_vip_admin();
  IF NULLIF(trim(COALESCE(p_note, '')), '') IS NULL THEN
    RAISE EXCEPTION 'note_required';
  END IF;
  v_uid := public._find_user_by_email(p_email);
  PERFORM public._ensure_profile(v_uid);
  v_balance := public._apply_coin_delta(v_uid, p_delta, 'admin_adjust', NULL, trim(p_note), auth.uid());
  RETURN QUERY SELECT v_uid, v_balance;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_get_user_wallet(p_email text)
RETURNS TABLE (
    user_id uuid,
    email text,
    username text,
    coin_balance bigint,
    invite_code text,
    vip_expire_at timestamptz,
    is_vip boolean,
    inviter_email text,
    invitee_count integer,
    recharge_count integer,
    recharge_total_cents bigint
)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_uid uuid;
BEGIN
  PERFORM public._require_vip_admin();
  v_uid := public._find_user_by_email(p_email);
  PERFORM public._ensure_profile(v_uid);

  RETURN QUERY
  SELECT
    u.id,
    u.email::text,
    p.username,
    p.coin_balance,
    p.invite_code,
    p.vip_expire_at,
    (COALESCE(p.vip_status, false) AND p.vip_expire_at IS NOT NULL AND p.vip_expire_at > now()),
    (SELECT iu.email::text FROM public.invite_bindings b JOIN auth.users iu ON iu.id = b.inviter_id WHERE b.invitee_id = u.id),
    (SELECT count(*)::integer FROM public.invite_bindings b WHERE b.inviter_id = u.id),
    (SELECT count(*)::integer FROM public.recharge_orders o WHERE o.user_id = u.id),
    (SELECT COALESCE(sum(o.price_cents), 0)::bigint FROM public.recharge_orders o WHERE o.user_id = u.id)
  FROM auth.users u
  JOIN public.profiles p ON p.id = u.id
  WHERE u.id = v_uid;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_ledger(
    p_email text DEFAULT NULL, p_before timestamptz DEFAULT NULL, p_limit integer DEFAULT 50
)
RETURNS TABLE (
    id uuid, user_id uuid, email text, delta bigint, balance_after bigint,
    kind text, note text, operator_email text, created_at timestamptz
)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_uid uuid;
BEGIN
  PERFORM public._require_vip_admin();
  IF NULLIF(trim(COALESCE(p_email, '')), '') IS NOT NULL THEN
    v_uid := public._find_user_by_email(p_email);
  END IF;

  RETURN QUERY
  SELECT l.id, l.user_id, u.email::text, l.delta, l.balance_after, l.kind, l.note, ou.email::text, l.created_at
  FROM public.coin_ledger l
  JOIN auth.users u ON u.id = l.user_id
  LEFT JOIN auth.users ou ON ou.id = l.operator_id
  WHERE (v_uid IS NULL OR l.user_id = v_uid)
    AND (p_before IS NULL OR l.created_at < p_before)
  ORDER BY l.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit, 50), 1), 200);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_list_recharges(p_email text DEFAULT NULL, p_limit integer DEFAULT 50)
RETURNS TABLE (
    id uuid, user_id uuid, email text, package_name text, price_cents integer, coins integer,
    is_first boolean, operator_email text, note text, created_at timestamptz
)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
DECLARE
  v_uid uuid;
BEGIN
  PERFORM public._require_vip_admin();
  IF NULLIF(trim(COALESCE(p_email, '')), '') IS NOT NULL THEN
    v_uid := public._find_user_by_email(p_email);
  END IF;

  RETURN QUERY
  SELECT o.id, o.user_id, u.email::text, o.package_name, o.price_cents, o.coins,
         o.is_first, ou.email::text, o.note, o.created_at
  FROM public.recharge_orders o
  JOIN auth.users u ON u.id = o.user_id
  LEFT JOIN auth.users ou ON ou.id = o.operator_id
  WHERE (v_uid IS NULL OR o.user_id = v_uid)
  ORDER BY o.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit, 50), 1), 200);
END;
$$;

-- ------------------------------------------------------------
-- 8. RLS 与策略
-- ------------------------------------------------------------
ALTER TABLE public.invite_bindings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.coin_packages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vip_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.membership_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recharge_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invite_rewards ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vip_exchanges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.coin_ledger ENABLE ROW LEVEL SECURITY;

CREATE POLICY coin_packages_select ON public.coin_packages FOR SELECT TO authenticated
  USING (enabled OR public.is_vip_admin());
CREATE POLICY coin_packages_admin_insert ON public.coin_packages FOR INSERT TO authenticated
  WITH CHECK (public.is_vip_admin());
CREATE POLICY coin_packages_admin_update ON public.coin_packages FOR UPDATE TO authenticated
  USING (public.is_vip_admin()) WITH CHECK (public.is_vip_admin());
CREATE POLICY coin_packages_admin_delete ON public.coin_packages FOR DELETE TO authenticated
  USING (public.is_vip_admin());

CREATE POLICY vip_plans_select ON public.vip_plans FOR SELECT TO authenticated
  USING (enabled OR public.is_vip_admin());
CREATE POLICY vip_plans_admin_insert ON public.vip_plans FOR INSERT TO authenticated
  WITH CHECK (public.is_vip_admin());
CREATE POLICY vip_plans_admin_update ON public.vip_plans FOR UPDATE TO authenticated
  USING (public.is_vip_admin()) WITH CHECK (public.is_vip_admin());
CREATE POLICY vip_plans_admin_delete ON public.vip_plans FOR DELETE TO authenticated
  USING (public.is_vip_admin());

CREATE POLICY membership_settings_select ON public.membership_settings FOR SELECT TO authenticated
  USING (true);
CREATE POLICY membership_settings_admin_update ON public.membership_settings FOR UPDATE TO authenticated
  USING (public.is_vip_admin()) WITH CHECK (public.is_vip_admin());

-- 账目表不设任何客户端策略：只能经函数读取。

-- ------------------------------------------------------------
-- 9. 授权：Supabase 默认会把新对象开放给 anon / authenticated，先全部收回再按需授予
-- ------------------------------------------------------------
REVOKE ALL ON public.invite_bindings, public.coin_packages, public.vip_plans, public.membership_settings,
  public.recharge_orders, public.invite_rewards, public.vip_exchanges, public.coin_ledger
  FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.coin_packages, public.vip_plans TO authenticated;
GRANT SELECT, UPDATE ON public.membership_settings TO authenticated;

REVOKE ALL ON FUNCTION
  public._generate_invite_code(),
  public.protect_profile_vip_fields(),
  public.handle_new_user_invite(),
  public._ensure_profile(uuid),
  public._apply_coin_delta(uuid, bigint, text, uuid, text, uuid),
  public._require_vip_admin(),
  public._find_user_by_email(text),
  public._mask_email(text),
  public.check_invite_code(text),
  public.get_my_wallet(),
  public.list_my_coin_ledger(timestamptz, integer),
  public.list_my_invitees(integer, integer),
  public.exchange_vip(uuid),
  public.admin_recharge(text, uuid, text),
  public.admin_adjust_coins(text, bigint, text),
  public.admin_get_user_wallet(text),
  public.admin_list_ledger(text, timestamptz, integer),
  public.admin_list_recharges(text, integer)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.check_invite_code(text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION
  public.get_my_wallet(),
  public.list_my_coin_ledger(timestamptz, integer),
  public.list_my_invitees(integer, integer),
  public.exchange_vip(uuid),
  public.admin_recharge(text, uuid, text),
  public.admin_adjust_coins(text, bigint, text),
  public.admin_get_user_wallet(text),
  public.admin_list_ledger(text, timestamptz, integer),
  public.admin_list_recharges(text, integer)
TO authenticated;
-- RLS 策略需要以调用者身份判断管理员；该函数只返回当前用户是否为管理员。
GRANT EXECUTE ON FUNCTION public.is_vip_admin() TO authenticated;

-- ------------------------------------------------------------
-- 10. 默认数据（占位值，上线前在管理后台确认）
-- ------------------------------------------------------------
INSERT INTO public.membership_settings (id, invite_reward_rate, invite_reward_cap)
VALUES (1, 0.2, 500)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.coin_packages (name, price_cents, coins, sort)
SELECT * FROM (VALUES
  ('100 金币', 1000, 100, 10),
  ('330 金币', 3000, 330, 20),
  ('800 金币', 6800, 800, 30)
) AS v(name, price_cents, coins, sort)
WHERE NOT EXISTS (SELECT 1 FROM public.coin_packages);

INSERT INTO public.vip_plans (name, days, coin_cost, sort)
SELECT * FROM (VALUES
  ('7 天会员', 7, 50, 10),
  ('30 天会员', 30, 150, 20),
  ('90 天会员', 90, 400, 30),
  ('365 天会员', 365, 1400, 40)
) AS v(name, days, coin_cost, sort)
WHERE NOT EXISTS (SELECT 1 FROM public.vip_plans);

-- ============================================================
-- 回滚（按需手工执行）：
--   DROP TRIGGER IF EXISTS on_auth_user_created_invite ON auth.users;
--   DROP FUNCTION IF EXISTS public.admin_list_recharges(text, integer), public.admin_list_ledger(text, timestamptz, integer),
--     public.admin_get_user_wallet(text), public.admin_adjust_coins(text, bigint, text), public.admin_recharge(text, uuid, text),
--     public.exchange_vip(uuid), public.list_my_invitees(integer, integer), public.list_my_coin_ledger(timestamptz, integer),
--     public.get_my_wallet(), public.check_invite_code(text), public._mask_email(text), public._find_user_by_email(text),
--     public._require_vip_admin(), public._apply_coin_delta(uuid, bigint, text, uuid, text, uuid), public._ensure_profile(uuid),
--     public.handle_new_user_invite();
--   DROP TABLE IF EXISTS public.coin_ledger, public.vip_exchanges, public.invite_rewards, public.recharge_orders,
--     public.membership_settings, public.vip_plans, public.coin_packages, public.invite_bindings;
--   恢复 protect_profile_vip_fields 为 000_baseline.sql 中的定义后：
--   ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_coin_balance_nonneg;
--   DROP INDEX IF EXISTS public.profiles_invite_code_key;
--   ALTER TABLE public.profiles DROP COLUMN IF EXISTS coin_balance, DROP COLUMN IF EXISTS invite_code;
--   DROP FUNCTION IF EXISTS public._generate_invite_code();
--   REVOKE EXECUTE ON FUNCTION public.is_vip_admin() FROM authenticated;
-- ============================================================
