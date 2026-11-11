-- 004: 能力开关（首次 TestFlight 以审核面上架）
--
-- 目的：后台用一个预设字段控制客户端可见业务面。
--   capability_preset = 'review'  -> 审核面：播放器 + 我的（本应用首次发布默认值）
--   capability_preset = 'full'    -> 完整面：影视 / 短剧 / 直播 / 文音 / 我的
-- capability_overrides 用于在预设之上逐项覆盖，key 取 AppCapability.key。
--
-- 同时删除旧审核字段 review_version：改为能力预设后不再按版本号匹配。

begin;

alter table public.config
  add column if not exists capability_preset text not null default 'review',
  add column if not exists capability_overrides jsonb not null default '{}'::jsonb,
  add column if not exists capability_updated_at timestamptz;

comment on column public.config.capability_preset is
  '能力预设：review=审核面（播放器+我的），full=完整面';
comment on column public.config.capability_overrides is
  '能力逐项覆盖，例如 {"live": false, "movies_home": true}';
comment on column public.config.capability_updated_at is
  '能力配置最后修改时间';

alter table public.config
  drop constraint if exists config_capability_preset_check;
alter table public.config
  add constraint config_capability_preset_check
  check (capability_preset in ('full', 'review'));

-- 旧审核字段退出历史舞台，客户端已不再读取。
alter table public.config drop column if exists review_version;

-- 首次发布以审核面开闸；如需完整面，管理员执行：
--   update public.config set capability_preset = 'full', capability_updated_at = now();
update public.config
   set capability_preset = 'review',
       capability_updated_at = now()
 where capability_preset is null;

commit;

-- 回滚：
--   update public.config set capability_preset = 'full', capability_updated_at = now();
--   alter table public.config drop constraint if exists config_capability_preset_check;
--   alter table public.config
--     drop column if exists capability_preset,
--     drop column if exists capability_overrides,
--     drop column if exists capability_updated_at,
--     add column if not exists review_version text;
