# T4 运营数据迁移

- 时间：2026-10-21
- 方式：旧库只读 `pg_dump --data-only`（10 张表）→ 新库以 `postgres` 身份在单个事务中导入；先 `ROLLBACK` 试跑通过再正式执行，`exit=0`。导入文件只放在会话临时目录，不入库。
- 目标表导入前均为空；相关触发器只在 UPDATE 时触发，导入不改写数据。

## 已迁移

| 表 | 行数 | 校验 |
|---|---:|---|
| `config` | 1 | 逐行内容 md5 与旧库一致 |
| `config2` | 1 | 一致 |
| `websides` | 8 | 一致 |
| `data_center` | 1 | 一致 |
| `resource` | 22（VIP 5、非 VIP 17） | 一致 |
| `contribute` | 4 | 一致 |
| `short_drama_parsers` | 1 | 一致 |
| `short_drama_sources` | 3（启用 2） | 一致 |
| `reading_sources` | 15（启用 14） | 一致 |
| `reading_media_sources` | 1 | 一致 |

序列已同步（如 `resource_id_seq=167`、`websides_id_seq=60`）。`favorite_id_seq=3` 来自 T3 回滚测试（序列不随事务回滚），不影响使用。

经公网 PostgREST 匿名读取：`config` 1、`websides` 8、`resource` 17（VIP 源被过滤）、短剧源 2（含 parser 关联）、`contribute` 4；`config2` 返回 401（仅登录可读），与 T2 策略一致。

## ⚠️ 数据中仍指向旧项目的值（上线前需改）

按“先整表复制、后按新品牌改值”执行，以下值原样保留：

| 位置 | 内容 |
|---|---|
| `config.webside`、`upgrade_apk`、`upgrade_ios` | 官网目标地址统一为 `https://zhenhewenyin.top/`（数据库当前值需另行核对） |
| `config.vip_qrcode_wx` / `vip_qrcode_ali` / `vip_qrcode_sqb` | **旧官网上的微信、支付宝、收钱吧收款码图片**，不改会把 VIP 付款引到旧收款方 |
| `config.android_url` / `macos_url` / `windows_url` / `macos_intel_url` | 旧蓝奏云 `danboxq.lanzouq.com` 下载链接 |
| `config2.live_m3u`、`live_m3u_little` | 旧官网 `iptv.m3u` |
| `contribute.wechat_url`（4 行） | 旧官网 |
| `resource.url`（5 行） | 旧服务器 `38.76.202.248:8200–8204` 上的资源服务（部分带 key） |

`config` 中其余文案（升级说明等）也可能含旧品牌字样，改值时一并检查。

## 未迁移（已决定不迁）

`custom_vod_resource`（3,517 行，3,516 行有作者）和 `custom_live_resource`（4,447 行，4,446 行有作者）是旧用户各自添加的私有源：客户端只按当前用户查询（`.eq('uid' / 'uuid', 当前用户)`），新库不迁用户，导入后作者为空，没有任何人能看到或使用；T1 盘点时把它们列为“迁数据”，实际核对后**不迁**（用户 2026-10-22 确认）。
