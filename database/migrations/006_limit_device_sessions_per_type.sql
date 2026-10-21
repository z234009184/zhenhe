-- 每个账号的 phone、tablet、desktop 各最多保留两个设备会话。
-- 会话写入由客户端触发；使用事务级咨询锁避免两台设备并发登录时突破上限。

ALTER TABLE public.user_sessions
  ADD COLUMN IF NOT EXISTS last_seen_at timestamptz NOT NULL DEFAULT now();

CREATE INDEX IF NOT EXISTS user_sessions_user_type_last_seen_idx
  ON public.user_sessions (user_id, device_type, last_seen_at DESC);

CREATE OR REPLACE FUNCTION public.limit_user_sessions_per_device_type()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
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

DROP TRIGGER IF EXISTS limit_user_sessions_per_device_type
  ON public.user_sessions;

CREATE TRIGGER limit_user_sessions_per_device_type
AFTER INSERT OR UPDATE OF device_type, device_id, last_seen_at
ON public.user_sessions
FOR EACH ROW
EXECUTE FUNCTION public.limit_user_sessions_per_device_type();
