-- ============================================================
-- 002 金币、邀请与会员兑换 验收脚本
-- 用法（务必在事务中执行并回滚，不留任何测试数据）：
--   BEGIN;
--   \i database/migrations/002_coin_invite_membership.sql   -- 尚未正式执行时
--   \i database/tests/002_coin_invite_membership_check.sql
--   ROLLBACK;
-- 任一断言失败都会抛出异常并中止。
-- ============================================================
\set ON_ERROR_STOP on

-- 测试用户（固定 UUID，事务回滚后不留痕）
\set a     '''aaaaaaaa-0000-4000-8000-000000000001'''
\set b     '''aaaaaaaa-0000-4000-8000-000000000002'''
\set c     '''aaaaaaaa-0000-4000-8000-000000000003'''
\set e     '''aaaaaaaa-0000-4000-8000-000000000005'''
\set f     '''aaaaaaaa-0000-4000-8000-000000000006'''
\set g     '''aaaaaaaa-0000-4000-8000-000000000007'''
\set adm   '''aaaaaaaa-0000-4000-8000-0000000000ad'''

-- 以指定用户身份调用（SET LOCAL ROLE + JWT 声明）；RESET ROLE 后还须清空 JWT 声明，
-- 否则字段保护触发器仍会把 postgres 的写入当作该用户的客户端写入。
CREATE OR REPLACE FUNCTION pg_temp.claims(p_uid uuid) RETURNS text
  LANGUAGE sql AS $$ SELECT json_build_object('sub', p_uid, 'role', 'authenticated')::text $$;
-- psql 变量不会替换进 DO 块，用到中间结果的断言统一调用此函数。
CREATE OR REPLACE FUNCTION pg_temp.assert(p_ok boolean, p_msg text) RETURNS void
  LANGUAGE plpgsql AS $$ BEGIN IF NOT COALESCE(p_ok, false) THEN RAISE EXCEPTION '断言失败：%', p_msg; END IF; END $$;

-- ---------- 准备：A 与管理员先注册并有资料 ----------
INSERT INTO auth.users (id, email, raw_user_meta_data, aud, role)
VALUES (:a, 'alice@test.local', '{}'::jsonb, 'authenticated', 'authenticated'),
       (:adm, 'admin@test.local', '{}'::jsonb, 'authenticated', 'authenticated');
INSERT INTO public.profiles (id, email) VALUES (:a, 'alice@test.local'), (:adm, 'admin@test.local');
INSERT INTO public.admin_users (user_id) VALUES (:adm);
SELECT invite_code AS a_code FROM public.profiles WHERE id = :a \gset

DO $$ BEGIN
  IF (SELECT invite_code FROM public.profiles WHERE email = 'alice@test.local') !~ '^[ABCDEFGHJKMNPQRSTUVWXYZ2-9]{6}$' THEN
    RAISE EXCEPTION '断言失败：邀请码格式不正确';
  END IF;
END $$;

-- ---------- 注册时绑定：B、E、F、G 填 A 的码（含小写与空格），C 填无效码 ----------
INSERT INTO auth.users (id, email, raw_user_meta_data, aud, role) VALUES
  (:b, 'bob@test.local',   json_build_object('invite_code', ' ' || lower(:'a_code') || ' ')::jsonb, 'authenticated', 'authenticated'),
  (:c, 'carol@test.local', '{"invite_code":"ZZZZZZ"}'::jsonb, 'authenticated', 'authenticated'),
  (:e, 'eve@test.local',   json_build_object('invite_code', :'a_code')::jsonb, 'authenticated', 'authenticated'),
  (:f, 'frank@test.local', json_build_object('invite_code', :'a_code')::jsonb, 'authenticated', 'authenticated'),
  (:g, 'grace@test.local', json_build_object('invite_code', :'a_code')::jsonb, 'authenticated', 'authenticated');

DO $$ BEGIN
  IF (SELECT count(*) FROM public.invite_bindings WHERE inviter_id = 'aaaaaaaa-0000-4000-8000-000000000001') <> 4 THEN
    RAISE EXCEPTION '断言失败：A 应绑定 4 个被邀请人';
  END IF;
  IF EXISTS (SELECT 1 FROM public.invite_bindings WHERE invitee_id = 'aaaaaaaa-0000-4000-8000-000000000003') THEN
    RAISE EXCEPTION '断言失败：无效邀请码不应绑定';
  END IF;
END $$;

-- 自邀被约束拒绝
DO $$ BEGIN
  BEGIN
    INSERT INTO public.invite_bindings (invitee_id, inviter_id)
    VALUES ('aaaaaaaa-0000-4000-8000-000000000003', 'aaaaaaaa-0000-4000-8000-000000000003');
    RAISE EXCEPTION '断言失败：自邀应被拒绝';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
END $$;

-- ---------- 未登录校验邀请码 ----------
SET LOCAL ROLE anon;
SELECT public.check_invite_code(lower(:'a_code')) AS code_ok, public.check_invite_code('ZZZZZZ') AS code_bad \gset
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文
SELECT pg_temp.assert(:'code_ok'::boolean AND NOT :'code_bad'::boolean, 'check_invite_code 结果不正确');

-- ---------- B 首次打开钱包（无资料时自动补建），并尝试直接篡改余额与会员 ----------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:b), true);
SELECT coin_balance AS b_init, has_inviter AS b_has_inviter FROM public.get_my_wallet() \gset
UPDATE public.profiles SET coin_balance = 999999, vip_status = true, vip_expire_at = now() + interval '10 years',
  invite_code = 'AAAAAA' WHERE id = :b;
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文
SELECT pg_temp.assert(:b_init = 0 AND :'b_has_inviter'::boolean, 'B 初始钱包不正确');
DO $$ BEGIN
  IF (SELECT coin_balance FROM public.profiles WHERE email = 'bob@test.local') <> 0 THEN
    RAISE EXCEPTION '断言失败：客户端不应能修改余额';
  END IF;
  IF (SELECT vip_status FROM public.profiles WHERE email = 'bob@test.local') THEN
    RAISE EXCEPTION '断言失败：客户端不应能修改会员字段';
  END IF;
  IF (SELECT invite_code FROM public.profiles WHERE email = 'bob@test.local') = 'AAAAAA' THEN
    RAISE EXCEPTION '断言失败：客户端不应能修改邀请码';
  END IF;
END $$;

-- 客户端不能直接写账目表
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:b), true);
DO $$ BEGIN
  BEGIN
    INSERT INTO public.coin_ledger (user_id, delta, balance_after, kind)
    VALUES ('aaaaaaaa-0000-4000-8000-000000000002', 100, 100, 'recharge');
    RAISE EXCEPTION '断言失败：客户端不应能写流水';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END $$;

-- 普通用户调用管理函数被拒绝
DO $$ BEGIN
  BEGIN
    PERFORM public.admin_adjust_coins('bob@test.local', 100, '偷加');
    RAISE EXCEPTION '断言失败：普通用户不应能调用管理函数';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> 'permission_denied' THEN RAISE; END IF;
  END;
END $$;
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文

-- ---------- 管理员入账：B 首充 330 → A 得 66 ----------
SELECT id AS pkg100 FROM public.coin_packages WHERE coins = 100 \gset
SELECT id AS pkg330 FROM public.coin_packages WHERE coins = 330 \gset
SELECT id AS pkg800 FROM public.coin_packages WHERE coins = 800 \gset

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:adm), true);
SELECT is_first AS r1_first, inviter_reward AS r1_reward, coin_balance AS r1_balance
  FROM public.admin_recharge('BOB@test.local', :'pkg330', '微信 30 元') \gset
SELECT is_first AS r2_first, inviter_reward AS r2_reward, coin_balance AS r2_balance
  FROM public.admin_recharge('bob@test.local', :'pkg330', NULL) \gset
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文
SELECT pg_temp.assert(:'r1_first'::boolean AND :r1_reward = 66 AND :r1_balance = 330, '首充结果不正确');
SELECT pg_temp.assert(NOT :'r2_first'::boolean AND :r2_reward = 0 AND :r2_balance = 660, '二次充值不应发奖');
DO $$ BEGIN
  IF (SELECT coin_balance FROM public.profiles WHERE email = 'alice@test.local') <> 66 THEN
    RAISE EXCEPTION '断言失败：A 应得 66 金币';
  END IF;
END $$;

-- ---------- 管理员调整不算首充：E 先调整 +50，再充 100 → 仍为首充，A 得 20 ----------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:adm), true);
SELECT coin_balance AS e_adj FROM public.admin_adjust_coins('eve@test.local', 50, '活动补偿') \gset
SELECT is_first AS e_first, inviter_reward AS e_reward FROM public.admin_recharge('eve@test.local', :'pkg100') \gset
-- 缺备注、扣成负数都被拒绝
DO $$ BEGIN
  BEGIN
    PERFORM public.admin_adjust_coins('eve@test.local', 10, '  ');
    RAISE EXCEPTION '断言失败：缺备注应被拒绝';
  EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'note_required' THEN RAISE; END IF;
  END;
  BEGIN
    PERFORM public.admin_adjust_coins('eve@test.local', -100000, '扣减');
    RAISE EXCEPTION '断言失败：扣成负数应被拒绝';
  EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'insufficient_balance' THEN RAISE; END IF;
  END;
  BEGIN
    PERFORM public.admin_recharge('nobody@test.local', (SELECT id FROM public.coin_packages LIMIT 1));
    RAISE EXCEPTION '断言失败：不存在的用户应被拒绝';
  EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'user_not_found' THEN RAISE; END IF;
  END;
END $$;
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文
SELECT pg_temp.assert(:e_adj = 50 AND :'e_first'::boolean AND :e_reward = 20, '调整不应影响首充判定');

-- ---------- 上限：F 首充 800，比例 20% = 160，上限改为 10 → A 得 10 ----------
UPDATE public.membership_settings SET invite_reward_cap = 10 WHERE id = 1;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:adm), true);
SELECT inviter_reward AS f_reward FROM public.admin_recharge('frank@test.local', :'pkg800') \gset
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文

-- ---------- 比例 0：G 首充不发奖，但记为已发放 ----------
UPDATE public.membership_settings SET invite_reward_rate = 0, invite_reward_cap = 500 WHERE id = 1;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:adm), true);
SELECT inviter_reward AS g_reward FROM public.admin_recharge('grace@test.local', :'pkg100') \gset
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文
UPDATE public.membership_settings SET invite_reward_rate = 0.2 WHERE id = 1;
SELECT pg_temp.assert(:f_reward = 10, '奖励应受上限约束');
SELECT pg_temp.assert(:g_reward = 0, '比例为 0 不应发奖');
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.invite_rewards WHERE invitee_id = 'aaaaaaaa-0000-4000-8000-000000000007' AND coins = 0) THEN
    RAISE EXCEPTION '断言失败：比例为 0 也应标记已发放';
  END IF;
  IF (SELECT coin_balance FROM public.profiles WHERE email = 'alice@test.local') <> 96 THEN
    RAISE EXCEPTION '断言失败：A 累计奖励应为 66 + 20 + 10 = 96';
  END IF;
END $$;

-- 非法参数被约束拒绝
DO $$ BEGIN
  BEGIN
    UPDATE public.membership_settings SET invite_reward_rate = 1.5 WHERE id = 1;
    RAISE EXCEPTION '断言失败：比例超过 100%% 应被拒绝';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
END $$;

-- ---------- 兑换会员：B 余额 660，兑换 30 天（150）两次顺延；过期后兑换 7 天从现在起算 ----------
SELECT id AS plan7 FROM public.vip_plans WHERE days = 7 \gset
SELECT id AS plan30 FROM public.vip_plans WHERE days = 30 \gset
SELECT id AS plan365 FROM public.vip_plans WHERE days = 365 \gset

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:b), true);
SELECT coin_balance AS x1_balance, vip_expire_at AS x1_expire FROM public.exchange_vip(:'plan30') \gset
SELECT coin_balance AS x2_balance, vip_expire_at AS x2_expire FROM public.exchange_vip(:'plan30') \gset
SELECT is_vip AS b_is_vip FROM public.get_my_wallet() \gset
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文
SELECT pg_temp.assert(:x1_balance = 510 AND :x2_balance = 360, '兑换扣费不正确');
SELECT pg_temp.assert(abs(extract(epoch FROM (:'x1_expire'::timestamptz - (now() + interval '30 days')))) <= 5, '首次兑换应从现在起算');
SELECT pg_temp.assert(:'x2_expire'::timestamptz = :'x1_expire'::timestamptz + interval '30 days', '未到期应顺延');
SELECT pg_temp.assert(:'b_is_vip'::boolean, '兑换后应为会员');

-- 过期后兑换从现在起算
UPDATE public.profiles SET vip_expire_at = now() - interval '3 days' WHERE email = 'bob@test.local';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:b), true);
SELECT vip_expire_at AS x3_expire FROM public.exchange_vip(:'plan7') \gset
-- 余额不足：B 余额 310，兑换 365 天（1400）整笔失败
DO $$ BEGIN
  BEGIN
    PERFORM public.exchange_vip((SELECT id FROM public.vip_plans WHERE days = 365));
    RAISE EXCEPTION '断言失败：余额不足应失败';
  EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'insufficient_balance' THEN RAISE; END IF;
  END;
END $$;
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文
SELECT pg_temp.assert(abs(extract(epoch FROM (:'x3_expire'::timestamptz - (now() + interval '7 days')))) <= 5, '过期后应从现在起算');
DO $$ BEGIN
  IF (SELECT coin_balance FROM public.profiles WHERE email = 'bob@test.local') <> 310 THEN
    RAISE EXCEPTION '断言失败：余额不足时余额不应变化';
  END IF;
  IF (SELECT count(*) FROM public.vip_exchanges WHERE user_id = 'aaaaaaaa-0000-4000-8000-000000000002') <> 3 THEN
    RAISE EXCEPTION '断言失败：失败的兑换不应留下记录';
  END IF;
END $$;

-- 停用套餐不能兑换
UPDATE public.vip_plans SET enabled = false WHERE days = 7;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:b), true);
DO $$ BEGIN
  BEGIN
    PERFORM public.exchange_vip((SELECT id FROM public.vip_plans WHERE days = 7));
    RAISE EXCEPTION '断言失败：停用套餐不应可兑换';
  EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'invalid_plan' THEN RAISE; END IF;
  END;
END $$;
-- 普通用户看不到停用套餐
SELECT count(*) AS visible_plans FROM public.vip_plans \gset
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文
UPDATE public.vip_plans SET enabled = true WHERE days = 7;
SELECT pg_temp.assert(:visible_plans = 3, '普通用户应只看到启用套餐');

-- ---------- 邀请记录与流水 ----------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims', pg_temp.claims(:a), true);
SELECT count(*) AS invitee_rows, count(*) FILTER (WHERE has_recharged) AS recharged_rows,
       min(masked_email) AS sample_mask FROM public.list_my_invitees(50, 0) \gset
SELECT count(*) AS a_ledger FROM public.list_my_coin_ledger(NULL, 50) \gset
SELECT invitee_count AS a_invitees, invite_reward_total AS a_reward_total FROM public.get_my_wallet() \gset
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true);  -- 清空身份，回到服务端特权上下文
SELECT pg_temp.assert(:invitee_rows = 4 AND :recharged_rows = 4, '邀请记录不正确');
SELECT pg_temp.assert(:'sample_mask' ~ '^[a-z]\*\*\*@test\.local$', '邮箱应打码');
SELECT pg_temp.assert(:a_ledger = 3 AND :a_invitees = 4 AND :a_reward_total = 96, 'A 的流水或邀请统计不正确');

-- ---------- 对账：每个测试用户的流水累计等于余额，且最后一条 balance_after 等于余额 ----------
DO $$
DECLARE r record;
BEGIN
  FOR r IN
    SELECT p.id, p.coin_balance,
           COALESCE((SELECT sum(l.delta) FROM public.coin_ledger l WHERE l.user_id = p.id), 0) AS total,
           (SELECT l.balance_after FROM public.coin_ledger l WHERE l.user_id = p.id ORDER BY l.created_at DESC LIMIT 1) AS last_after
    FROM public.profiles p WHERE p.email LIKE '%@test.local'
  LOOP
    IF r.total <> r.coin_balance OR (r.last_after IS NOT NULL AND r.last_after <> r.coin_balance) THEN
      RAISE EXCEPTION '断言失败：用户 % 余额 % 与流水 % 不一致', r.id, r.coin_balance, r.total;
    END IF;
  END LOOP;
END $$;

SELECT '002 验收全部通过' AS result;
