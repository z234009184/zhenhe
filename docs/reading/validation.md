# 阅读模块验证清单

日期：2026-09-25。本文件记录阅读模块首轮实施时的证据；书源扩展后的新增依赖、五站发布及验证见 `source_expansion_validation.md`。以下明确区分自动化、构建与设备证据。

| 命令／范围 | 结果 |
| --- | --- |
| `fvm dart analyze lib/app/modules/reading lib/app/services/reading lib/app/data/reading test/app/modules/reading test/app/services/reading scripts/import_reading_sources.dart scripts/probe_reading_source.dart` | 无诊断 |
| `fvm flutter test --no-pub test/app/services/reading test/app/modules/reading test/app/modules/root/controllers/root_controller_test.dart test/app/modules/profile/widgets test/app/common/app_glass_navigation_test.dart` | 75 项通过 |
| `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | 0 ERROR，341 项既有 info/warning；目标模块无新增诊断 |
| `openspec validate add-reading-module --strict` | 通过 |
| 目标 Dart format 与 `git diff --check` | 通过 |
| `fvm flutter build apk --debug --no-pub` | 通过 |
| `fvm flutter build macos --debug --no-pub` | 通过 |
| `fvm flutter build ios --debug --no-codesign --no-pub` | 通过（无签名，不代表真机安装） |

构建仍有既有 AGP 将来版本要求、部分 Apple 插件尚未支持 SPM 的提示；未通过升级依赖、清空缓存或变更签名来绕过。本次没有新增依赖、平台权限或播放器修改。

## 数据库和真实书源

009 SQL 已通过 MCP 执行；读取真实 schema、grants、RLS、迁移记录和发布源。匿名 REST 401/42501；SQL 角色实测普通 authenticated + subject 读取成功、无 subject／已禁用源读取 0；匿名读取及 authenticated 增删改拒绝。禁用测试使用事务并 ROLLBACK，没有永久下架。

真实数据库已发布源经 `scripts/probe_reading_source.dart`：搜索 10 条、目录 101 章、正文 7006 字符，临时目录书架、书签、位置与缓存重开一致。该脚本使用真实引擎与存储，但不等同于登录 App 的 UI 流程。

## 设备与 CI 限制

- Android PELM00：保留数据安装调试 APK 成功；安全锁屏。已请求用户解锁，未绕过锁屏或读取凭据。
- macOS：通过 computer-use 检查到已有登录会话；重启最新调试版后，工具获取窗口超时，未完成阅读页面运行验收。不可把旧进程可见首页当作新功能验证。
- iOS：只有无签名构建证据，没有真机阅读操作证据。
- Windows/Linux：当前宿主为 Mac，未执行对应 CI。
- 真实普通账号 JWT、首页／阅读器视觉、日夜模式设备体验、重启断网阅读与真实媒体播放回归仍待确认。
- 首轮三个不同站点为 1/3；后续书源扩展已完成五站云端发布，见 source_expansion_validation.md。

## 设备验收顺序

1. 已登录普通账号打开“我的 → 阅读”，确认无 VIP 拦截。
2. 书源管理显示已启用的五个来源，刷新成功；分别搜索对应的已验证关键词。
3. 查看详情、目录，加入书架，打开正文；切章、添加书签、调整排版。
4. 退出并重启 App，书架、书签和原文位置恢复。
5. 下载部分章节后暂停；重启应为暂停，手动继续；断网读取已缓存章节。
6. 仅清理正文，书架、书签、进度保留；未缓存章节有明确提示。
7. 退出／切换账号，新账号无旧账号书架和正文；重新登录原账号恢复数据。
8. 媒体播放期间打开与返回阅读，确认没有额外停止、重建播放器或改变影视／音乐模式。
