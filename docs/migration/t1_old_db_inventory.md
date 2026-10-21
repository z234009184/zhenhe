# T1 旧 danbo 数据库盘点（只读）

- 时间：2026-10-21
- 来源：`danbo-server` 容器 `supabase-db`（PostgreSQL 15.8），会话参数 `default_transaction_read_only=on`，未修改旧库任何对象或数据。
- 目标：新库 `zhenhe-server` `supabase-db`（PostgreSQL 17.6，public 为空）。
- 客户端使用情况来自 `lib/` 静态扫描（`.from()`、`.rpc()`、表名字符串）。

## 1. ⚠️ 必须先知会的安全问题（旧项目现网）

1. **`profiles.password` 明文存储用户密码，且任何持有 anon key 的人都能读取。**
   - 274,254 行中 121,029 行 `password` 非空，121,047 行 `email` 非空；
   - `profiles` 的 SELECT 策略为 `true`（public），`anon` 拥有 `password` 列的 SELECT 权限；
   - 写入方：`lib/app_session.dart` `updateProfileAccount()` 把登录邮箱和密码 upsert 到 `profiles`。
   - 旧项目处置不在本仓库范围内，**建议你尽快在 danbo 侧收紧该列并考虑通知用户/强制改密**。新项目绝不能复制这一设计（见 §5）。
2. 客户端还把扫码登录用的邮箱+密码明文写入本地 GetStorage（`_qrLoginCredentialsKey`，`lib/app_session.dart`），新项目建议改用 refresh token 或系统钥匙串。
3. 其他过宽的 RLS（新库建议收紧，见 §5）：`favorite` SELECT 全员可读；`custom_live_resource` ALL `true`（任何人可增删改）；`custom_vod_resource` UPDATE 的 USING 为 `true`；`messages` 已登录用户 ALL `true`；`douban_cache` 未开 RLS。

## 2. public 表

| 表 | 约行数 | 大小 | 客户端使用 | 建议（结构 / 数据） |
|---|---:|---:|---|---|
| `config` | 1 | 64 kB | 是 | 迁 / 迁，后改品牌值 |
| `config2` | 1 | 64 kB | 是（1 处） | 迁 / 迁 |
| `websides` | 8 | 64 kB | 是 | 迁 / 迁，后改官网 |
| `data_center` | 1 | 64 kB | 是 | 迁 / 迁 |
| `resource` | 22 | 72 kB | 是 | 迁 / 迁 |
| `custom_vod_resource` | 3,516 | 744 kB | 是 | 迁 / 迁；`uid` 外键引用 `profiles`，迁数据时需置空 `uid` |
| `custom_live_resource` | 4,459 | 1.4 MB | 是 | 迁 / 迁（同样核对 `uid`） |
| `short_drama_sources` | 3 | 96 kB | 是 | 迁 / 迁 |
| `short_drama_parsers` | 1 | 80 kB | 是（`short_drama_repository.dart` 内嵌关联） | 迁 / 迁 |
| `reading_sources` | 15 | 160 kB | 是 | 迁 / 迁 |
| `reading_media_sources` | 少量 | 64 kB | 是 | 迁 / 迁 |
| `contribute` | 4 | 64 kB | 是 | 迁 / 迁 |
| `douban_cache` | 3,589 | 15 MB | 是（RPC `douban_cache_get/set`） | 迁 / 不迁（缓存，会自动重建） |
| `profiles` | 274,254 | 62 MB | 是 | 迁（删 `password` 列）/ 不迁 |
| `favorite` | 145,462 | 196 MB | 是 | 迁 / 不迁 |
| `short_drama_follows` | 126 | 352 kB | 是 | 迁 / 不迁 |
| `user_sessions` | 79,431 | 25 MB | 是 | 迁 / 不迁 |
| `watch_progress` | 908,867 | 6.7 GB | 是（`history_service.dart` 云端历史） | 迁 / 不迁（计划原表格漏列） |
| `admin_users` | 1 | 64 kB | 间接（`is_vip_admin()`） | 迁 / 不迁，新库手工指定管理员 |
| `vip_admin_logs` | 3,238 | 1.4 MB | 间接（`admin_list_vip_logs`） | 迁 / 不迁 |
| `vip_public_control_logs` | 2 | 72 kB | 间接（VIP 公开开关 RPC） | 迁 / 不迁 |
| `vip_refund_requests` | 0 | 88 kB | 否 | 待定（迁移脚本中有，客户端未用） |
| `live_resource` | 47 | 72 kB | 否 | 待定，建议丢弃 |
| `cdkey` | 3 | 64 kB | 否（仅 `profiles.cdkey` 字段） | 待定，建议丢弃 |
| `messages` | 0 | 56 kB | 否（但在 Realtime publication 中） | 待定，建议丢弃 |
| `payment_orders` | 0 | 16 kB | 否 | 待定，建议丢弃 |

另有 schema `preference`（`content_detail`、`user_content`，均 0 行，客户端未用）和空 schema `sqlj`，建议丢弃。无视图、物化视图。

## 3. 函数、触发器

- public 函数 32 个，均为 plpgsql/sql，多数 `SECURITY DEFINER`：
  - VIP 管理 RPC 15 个（`admin_*`），客户端 `vip_admin_controller.dart` 全部使用；
  - `get_my_vip_access`、`is_current_user_vip`、`is_vip_admin`、`can_manage_vip_fields`、`protect_profile_vip_fields`：VIP 判定与字段保护；
  - `douban_cache_get/set`：客户端使用；
  - `delete_avatar`、`delete_storage_object`、`delete_old_avatar`：依赖 `http` 扩展调用 Storage，配合 `profiles` 触发器删旧头像；
  - `handle_new_user`、`delete_old_profile`：**存在但未挂任何触发器**（`auth.users` 上 0 个自定义触发器），`profiles` 行由客户端 upsert 创建；
  - 通用：`set_updated_at`、`update_favorite_updated_at`、`bump_reading_source_version`、`enforce_single_session_per_device_type`、`limit_user_sessions_per_device_type`。
- 触发器 11 个（public）：`favorite`、`profiles`×2、`reading_sources`、`reading_media_sources`、`short_drama_follows`、`short_drama_parsers`、`short_drama_sources`、`user_sessions`×2、`watch_progress`。storage 上的 4 个为 Supabase 自带。
- `profiles.id` 外键 `auth.users(id)` 正常，无孤儿行。

## 4. 其他对象

| 对象 | 现状 | 建议 |
|---|---|---|
| RLS 策略 | public 36 条，全部 26 张表启用 RLS（`douban_cache` 除外） | 按 §5 收紧后迁 |
| 索引 | 每表 1–6 个，`favorite` 6、`douban_cache`/`vip_admin_logs`/`vip_refund_requests` 各 4 | 随结构迁 |
| 序列 | 16 个 | 迁结构；迁数据的表同步 `setval` |
| 扩展 | `http`、`pg_cron`、`pg_net`、`pgcrypto`、`pgjwt`、`uuid-ossp`、`pg_graphql`、`pgsodium`、`supabase_vault`、`pg_stat_statements` | 新库均可用；`http`、`pg_cron` 需启用 |
| cron | `clean-douban-cache`（每天 00:05 删过期缓存） | 迁 |
| Realtime | publication 包含 `messages`、`profiles`、`user_sessions`；客户端未发现 Realtime 订阅 | 新库暂不加入，有需要再开 |
| Storage | bucket `images`（public，0 个对象），无 storage 策略 | 建 bucket，头像功能确认后再加策略 |
| Edge Functions | `hello`（14 行）、`main`（93 行），为模板 | 不迁 |
| DB Webhooks | 0 | — |
| Auth | 275,484 用户（email 188,350、phone 1）；`ENABLE_EMAIL_AUTOCONFIRM=true`、`MAILER_AUTOCONFIRM=true`、`ENABLE_PHONE_AUTOCONFIRM=true`、`DISABLE_SIGNUP=false`、`ENABLE_ANONYMOUS_USERS=false`；SMTP 为 QQ 邮箱，发件人名 `danbo`；`SITE_URL`/`API_EXTERNAL_URL` 为旧 IP | T5 按新域名重设，SMTP 用新账号 |

## 5. 新库基线建议（T2 执行前需你确认）

1. `profiles` 不建 `password` 列；客户端 `updateProfileAccount()` 停止写密码（并入 T9）。
2. `profiles` SELECT 只公开必要字段（如 `id, username, avatar_url, gender`），`email` 等仅本人可读。
3. `favorite` SELECT 改为仅本人；`custom_live_resource` 改为登录可增、仅作者可改删；`custom_vod_resource` UPDATE 的 USING 改为 `auth.uid() = uid`；`douban_cache` 开 RLS，仅经 RPC 访问。
4. 丢弃：`live_resource`、`cdkey`、`messages`、`payment_orders`、`preference`、`sqlj`、`handle_new_user`/`delete_old_profile`（未挂载）、Edge Function 模板；`vip_refund_requests` 待你决定。
5. PostgreSQL 15 → 17：导出 schema 后需在新库验证 `pgjwt` 依赖函数与 `SECURITY DEFINER` 的 `search_path`。
