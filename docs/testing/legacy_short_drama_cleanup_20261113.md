# 旧短剧模块清理验证（2026-11-13）

## 范围与兼容行为

用户明确授权移除旧短剧入口和残留代码、处理历史跳转，并不做备份删除指定三表。

- 删除 `lib/app/modules/short_video/` 的 Binding、Controller、View、专用播放器。
- 删除 `lib/app/services/short_drama_service.dart`、`short_drama_repository.dart`、`short_drama_follow_service.dart` 和 `lib/app/data/short_drama_source_entity.dart`。
- 从 `lib/app/routes/app_pages.dart`、`app_routes.dart`、`lib/app/services/capability/capability_route_guard.dart` 移除旧入口。
- 修改首页、历史、观影分析 Controller：旧短剧记录转入新版短剧搜索，仅传剧名。
- 修改新版搜索 Binding/Controller：校验参数类型、去除首尾空白并预填输入框；用户确认搜索，不自动使用旧 ID 或旧进度播放新版内容。
- 保留 MovieDetailEntity 和 HistoryService 的短剧标记、旧字段读写、用户/游客分区与已有记录。普通影视和新版短剧历史不改变。
- 删除旧模块专用测试及 `database/short_drama_runtime_config.example.sql`；增加历史导航回归测试并更新观影分析、根导航测试。
- 更新设计规范。历史基线 SQL、历史迁移文档仍保留，不能当作当前部署状态。

## 数据库

通过项目 Supabase MCP 的 `execute_sql` 核实依赖，使用 `apply_migration` 执行：
`database/migrations/005_remove_legacy_short_drama.sql`。

删除前：sources 3 行、parsers 1 行、follows 0 行；无其他表反向外键或数据库函数引用，sources 内部引用 parsers，follows 引用 auth.users。

使用事务、5 秒锁超时、30 秒语句超时和 `RESTRICT`，未使用 `CASCADE`，未备份。
线上迁移版本：`20261113033656`，名称：`remove_legacy_short_drama`。

执行后重新查询：
- `public.short_drama_sources`、`public.short_drama_parsers`、`public.short_drama_follows` 均不存在。
- public 业务表由 27 张变为 24 张。
- auth.users 6、profiles 6、watch_progress 8、favorite 1、invite_bindings 1，与删除前一致。

本次未备份，旧源/解析配置数据不可恢复；基线仅可用于恢复结构，不恢复配置数据。

## 验证

- 红灯：观影分析及首页/历史导航测试在旧实现下失败，实际仍进入 `/short-drama-episode`。
- `fvm flutter test --no-pub <本次8个相关测试文件> --reporter compact`：51 项通过。
- `fvm dart analyze <本次修改的Dart文件及routes目录>`：无 ERROR/WARNING，92 项既有路由常量命名 info。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：退出 0，无 ERROR；248 项 info/warning，未改动无关诊断。
- `fvm flutter test --no-pub --reporter compact`：1,358 项通过，1 项跳过。
- `fvm flutter build macos --debug --no-pub`：成功；构建工具提示 flutter_tts、media_kit_libs_macos_video、media_kit_video 尚不支持 macOS SPM，未修改依赖配置。
- `git diff --check`：通过。
- 独立只读代码复核未发现可确认缺陷。

## 未验证与交付边界

未运行客户端真机或模拟器，未验证真实短剧搜索与播放。未构建 iOS、Android、Windows、Linux；本次没有修改其平台工程或插件依赖。
已验证 macOS 编译，不等同于设备功能验收。客户端代码未提交、未发布；已安装旧客户端若进入旧路由会失去旧三表支持，需要更新客户端。
工作区原有画中画、播放器、首页样式及迁移文档改动均保留，不属于本次清理。
