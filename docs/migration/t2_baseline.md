# T2 新库基线 `database/migrations/000_baseline.sql`

- 时间：2026-10-21
- 来源：旧库 public schema 只读 `pg_dump --schema-only --no-owner --no-privileges`（PostgreSQL 15.8），按 `t1_old_db_inventory.md` §5 的已确认决策整理。
- 生成：一次性脚本在会话临时目录中处理导出文件，产物经人工检查后入库；之后修改基线直接改 SQL 或新增 `001_*.sql`，不再重新导出。
- 旧增量迁移 001–011 已归档到 `docs/migration/legacy_migrations/`，不要在新库执行。

## 内容

| 类别 | 数量 | 说明 |
|---|---:|---|
| 表 | 21 | 丢弃 `live_resource`、`cdkey`、`messages`、`payment_orders`、`vip_refund_requests` |
| 函数 | 27 | 丢弃 `handle_new_user`、`delete_old_profile`（未挂载）、`delete_old_avatar`、`delete_avatar`、`delete_storage_object`（硬编码外部 MemFireDB 地址与服务端密钥，目标 bucket 不存在） |
| 触发器 | 10 | 丢弃 `profiles.before_profile_changes`（删旧头像链） |
| 索引 / 约束 | 45 / 54 | 与旧库保留表逐项一致 |
| 列 | 227 | 与旧库一致，仅删除 `profiles.password` |
| 策略 | 23 | 统一重写，见下 |
| 视图 | 1 | 新增 `profiles_public` |
| cron | 1 | `clean-douban-cache`，每天 00:05 |

可重复执行：表、索引 `IF NOT EXISTS`；函数、触发器 `OR REPLACE`；约束与 identity 先判断是否存在；策略先删除 public 下全部策略再重建；授权先全部收回再授予。整个文件在一个事务中。

## 相比旧库的权限变化

| 对象 | 旧库 | 新基线 |
|---|---|---|
| `profiles` | 所有人可读全部列（含 email、明文 password） | 仅本人读写；无 `password` 列；VIP 字段仍由 `protect_profile_vip_fields` 保护 |
| `profiles_public`（新） | — | 匿名与登录用户可读 `id, username, avatar_url, website, gender, updated_at` |
| `favorite` | 所有人可读 | 仅本人 |
| `custom_live_resource` | 任何人可增删改 | 仅本人 |
| `custom_vod_resource` | 所有人可读；UPDATE 的 USING 为 true；INSERT 不校验作者 | 所有人可读；增改删仅作者 |
| `douban_cache` | 未开 RLS | 开 RLS、无策略、表无授权，仅经 `douban_cache_get/set` RPC |
| `watch_progress` | anon 有表权限 | 仅 authenticated 本人 |
| `admin_*` RPC | 12 个对 PUBLIC 可执行（内部校验管理员） | 仅 authenticated 可执行，内部仍校验 `is_vip_admin()` |
| 删除 Storage 对象的函数 | anon 可执行 | 已删除 |

## 验证（PostgreSQL 17.6 临时容器，验证后已删除）

在新服务器用同版本镜像 `supabase/postgres:17.6.1.136` 启动不暴露端口的临时容器，并把 `auth.uid()/role()/email()/jwt()` 替换为新库 GoTrue 的真实定义（裸镜像自带的是只读旧式 claim 的占位版本）。

- 连续执行两次，均 `exit=0`。
- 表、函数、触发器、索引、约束、列与旧库逐项对比一致（仅差 `profiles.password`）；无未开 RLS 的表。
- 匿名：可读 `profiles_public`；读 `profiles`、`favorite` 被拒。
- 用户 A：只看到自己的 `profiles` 行；看不到 B 的收藏与直播源；改不动 B 的直播源；可新增自己的收藏，冒充 B 新增被 RLS 拒绝；自改 VIP 字段被触发器还原，`get_my_vip_access` 返回非 VIP。
- 管理员：`admin_get_vip_user_by_email`、`admin_extend_vip_7_days_by_email` 正常；非管理员调用报 `permission denied`；anon 对 15 个 `admin_*` 均无执行权限。

## 客户端需配合修改（并入 T9）

1. `lib/app/modules/message/controllers/message_controller.dart`：用户列表改查 `profiles_public`。
2. `lib/app/modules/data_center/controllers/data_center_controller.dart`：用户数改为统计 `profiles_public`。
3. `lib/app_session.dart` `updateProfileAccount()`：停止向 `profiles` 写 `password`（`email` 可保留，仅本人可读）。
4. 扫码登录的本地明文密码存储（`_qrLoginCredentialsKey`）另行评估。

## 未覆盖

- 未在真实新库执行（T3，需你确认）。
- Storage bucket `images` 未建：旧库为空，客户端未使用 Storage。
- Realtime publication 未加表：客户端未订阅。
- PostgREST 层（HTTP + publishable key）的端到端验证放在 T3 之后。
