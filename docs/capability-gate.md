# 能力开关与审核面操作说明

## 1. 它是什么

后台 `public.config` 的一行配置决定客户端能看到哪些业务面：

| 字段 | 含义 |
| --- | --- |
| `capability_preset` | `review` = 审核面（播放器 + 我的）；`full` = 完整面（影视 / 短剧 / 直播 / 文音 / 我的） |
| `capability_overrides` | 在预设之上逐项覆盖，键取能力标识，值必须是布尔 |
| `capability_updated_at` | 最后修改时间，便于审计 |

能力标识（`lib/app/services/capability/app_capability.dart`）：
`movies_home`、`live`、`shortplay`、`media_reading`、`media_music`、`local_player`、`tool`、`downloads`、`invite`、`vip`。

审核面预设只打开 `local_player` 与 `tool`：会员、充值、金币、邀请、下载等能力默认全部关闭。

## 2. 首次 TestFlight（当前状态）

迁移 `004_capability_gate.sql` 已执行，`capability_preset = 'review'`，客户端因此按审核面运行：

- 一级入口只有「播放器」「我的」；
- 播放器 = 本机视频 + 链接播放 + 最近播放，**无需登录**；
- 我的 = 账户服务、工具、设置（含隐私政策、用户协议、关于、支持设备）；
- 设置页：标题改为「播放设置」，只保留播放内核与是否记录播放进度；片源管理、自动下一集、支持设备列表隐藏；游客不显示账号安全与退出登录；
- 用户协议、隐私政策、关于页在审核面改用播放器工具口径文案（集中在 `lib/app/services/capability/review_copy.dart`），完整面保留原文；
- 会员、充值、金币、邀请奖励全部隐藏：`vip` 能力关闭时不仅入口不可见，会员状态徽标与「开通成功」提示也不会出现；
- 短剧 / 直播 / 文音 / 影视聚合入口与路由全部关闭，深链与续播卡片也会被门禁拦截；
- 短剧能力关闭时 iOS 实时活动不写共享容器，扩展显示名为「继续观看」。

## 3. 通过审核后恢复完整业务

```sql
update public.config
   set capability_preset = 'full',
       capability_updated_at = now();
```

客户端最多 10 分钟或下次回到前台即生效，不需要重新发版。

如需只放开某一项（例如先放影视、暂不放直播）：

```sql
update public.config
   set capability_preset = 'review',
       capability_overrides = '{"movies_home": true}'::jsonb,
       capability_updated_at = now();
```

清空覆盖项：

```sql
update public.config
   set capability_overrides = '{}'::jsonb,
       capability_updated_at = now();
```

## 4. 回滚

```sql
update public.config
   set capability_preset = 'review',
       capability_updated_at = now();
```

彻底回退（旧客户端/旧字段形态）：

```sql
alter table public.config drop constraint if exists config_capability_preset_check;
alter table public.config
  drop column if exists capability_preset,
  drop column if exists capability_overrides,
  drop column if exists capability_updated_at,
  add column if not exists review_version text;
```

## 5. 本地开发

```bash
# 本地看完整面（仅 Debug 生效）
fvm flutter run --dart-define=CAPABILITY_PRESET=full
```

## 6. 已知边界

- 客户端在完全读不到配置且无本地快照时按审核面兜底（新应用宁严不宽）；有快照时先用快照。
- 首次安装无快照时会最多等待约 1.2 秒做一次查询，随后开屏。
- 能力只控制可见性，不改变服务端数据权限；账号、会员与云端数据仍按原有 RLS 与 RPC 执行。
