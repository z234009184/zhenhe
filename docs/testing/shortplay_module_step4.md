# 短剧模块第 4 步：搜索与本地续播

状态：代码和自动验证完成，等待 iPhone 17 人工验收；暂不进入第 5 步。

## 本步交付

- 短剧首页增加搜索、播放记录入口；子页面不显示主底栏。
- 真实关键词搜索、服务端游标分页、失败重试；搜索历史去重并保留最近 20 条，支持单条删除及清空。
- 播放记录保存稳定剧集 ID、进度和内容元数据，最近观看优先；点击记录明确续播，支持单条删除及清空。
- 游客和不同账号使用独立的本地命名空间，不接云同步或 Danbo 总历史；旧首页短剧保持独立。
- 普通进入播放页自动续播；明确选集优先，已看完的一集从下一集开始，末集从头。目录不再包含原稳定 ID 时从有效回退集的开头播放。
- 复用 Danbo 观看记录开关和历史隐私锁；关记录时不新增记录、不自动续播，仍可在已有记录页明确点续播。
- 每 5 秒及暂停、切集、后台、退出保存；删除和身份变化使旧任务失效，避免迟到保存恢复已删记录。
- 磁盘读写失败展示错误，保留原数据；不会把本地保存问题变成播放错误。临时播放地址、密钥和签名不持久化。

## 主要文件

- `lib/app/data/shortplay/shortplay_models.dart`、`shortplay_playback_record.dart`：搜索字段兼容、安全序列化、记录模型与续播选择。
- `lib/app/services/shortplay/shortplay_api_client.dart`、`shortplay_library_service.dart`：签名搜索、本地分区、身份/删除版本和真实落盘错误处理。
- `lib/app/modules/shortplay/bindings/shortplay_search_binding.dart`、`shortplay_history_binding.dart`、`shortplay_player_binding.dart`：路由依赖、隐私验证和续播参数。
- `lib/app/modules/shortplay/controllers/shortplay_search_controller.dart`、`shortplay_history_controller.dart`、`shortplay_player_route_controller.dart`：搜索竞态、记录列表、续播和保存编排。
- `controllers/shortplay_playback_controller.dart`、`shortplay_validation_controller.dart`：新会话清空旧时间轴，向现有串行播放传递初始进度；原生解析和解密流程不变。
- `views/shortplay_search_view.dart`、`shortplay_history_view.dart`、`shortplay_series_tile.dart`、`shortplay_catalog_view.dart`：两页、目录入口与共享列表卡片。
- `lib/app_session.dart`、`lib/app/routes/app_pages.dart`、`app_routes.dart`：已等待的启动阶段初始化记录设置和模块服务，注册集中路由。
- `test/app/modules/shortplay/`、`test/app/services/shortplay/` 中对应接口、存储、控制器、隐私路由、启动设置及页面测试。

## 真实接口与回归证据

真实搜索响应在顶层 `search_tabs`，短剧项为 11/19，数据中混有广告；使用服务器 `next_offset`，不能按去重后条数递增。脱敏证据见 `shortplay_module_step4_api.json`：第一页 offset=0，原始 6 项、有效短剧 5 项，下一游标 6；第二页 offset=6，原始 9 项、有效短剧 7 项，下一游标 16；两页有效 ID 没有重叠。证据只记录字段名、类型与数量，不保存响应体、地址、签名或密钥。

实现及审查中补齐的回归包括：

- 旧关键词/旧分页响应不覆盖新搜索；身份切换清空当前搜索态。
- 删除、清空、退出账号和关闭记录开关后，旧播放任务不重新写回。
- 已初始化 GetStorage 的真正 flush 失败可被捕获，回滚当前键的内存值并允许重试；不是仅等待 SDK 已提前完成的 write Future。
- 当前集首帧先于 progress 时仍可记录零进度；新集不继承旧时长，90 秒的新集续播不被旧 68 秒时长裁剪。
- 冷启动先恢复记录/隐私设置和服务，再创建页面，避免后台联网初始化造成记录遗漏或隐私绕过。
- 账号变化期间串行隐私验证，等待锁页退出动画和生命周期完成，只有最新身份取得资格；异常保持锁定并支持重试。
- 损坏记录格式保留原数据，从头播放，不阻断视频。

## 顶部安全区域修复（本步人工反馈）

用户发现搜索框和首条记录出现在状态栏/原生标题栏后面。实际使用的 adaptive_platform_ui 1.0.1 在 iOS26Scaffold 中，把状态栏和 44pt 标题栏高度通过 MediaQuery 的顶部 padding 交给页面消费；这两个页面的 `SafeArea(top: false)` 忽略了避让距离。

仅恢复两页 SafeArea 的默认顶部避让，不修改共享外框或其他页面，不写固定高度补丁。新增 `shortplay_navigation_safe_area_test.dart`，使用依赖的真实 iOS26Scaffold 承接页面 body，在 62pt 状态栏条件下验证搜索框和首条记录起点为 118pt（62+44+12），仅避让一次。修复前起点为 12pt，两个布局断言失败；修复后通过。原 Android 窄屏/大字体/明暗/交互测试继续通过。

## 验证结果

- 本步目标 Dart 格式检查：通过；短剧目标分析无诊断。
- 修复前最终全量测试：751 通过、1 项既有跳过；顶部安全区域修复后的最新结果见下方交付补记。
- 全仓分析：0 ERROR，350 个既有 info/warning，本步无新增诊断。
- Android Debug 构建成功；本步未安装或人工验收 Android。
- iPhone 17 现有签名 Debug 构建、覆盖安装及启动已完成；安全区域修正版的启动结果见交付补记。没有卸载应用或修改签名配置。
- `git diff --check` 和 OpenSpec 严格验证通过；保留用户既有工作区修改。

构建、自动测试及启动不等于真机功能验收。iPhone 11 Pro 延后；Android 人工测试留到计划收尾；桌面不增加短剧入口，本步未做桌面构建。未做 Profile 流畅度/内存验收。

## iPhone 17 人工清单

1. 搜索页与记录页：输入框、首条卡片在标题栏下方；返回、搜索、删除、清空按钮不被刘海/状态栏遮挡。检查明暗模式、键盘弹出和收起。
2. 搜索一个有多条结果的剧名，提交、继续滚动分页，点结果直接播放；快速更换关键词只显示最后一次结果。断网重试能恢复，不丢当前已加载列表。
3. 搜索历史可单条删除及清空；重复关键词置顶但不重复；退出应用后仍保留。
4. 播放到中间暂停并返回，记录显示正确集数和进度；从目录再次点剧自动续播，从记录点剧续播。切集后立即退出/重启，再查记录不会把上一集进度记到新集。
5. 删除单条/清空记录后，退出或迟到任务不会重新出现；明确选集从该集开始，播放完成记录按下一集继续，末集从头。
6. 游客、登录账号、退出登录的记录和搜索历史独立；关观看记录开关不新增/自动续播；开启历史隐私锁后解锁前看不到卡片，取消或失败时不泄露内容。
7. 加载中返回、播放中切后台、快速返回搜索/记录再播放，无残音、旧画面或无法退出；首页旧短剧和现有底栏正常。

收到本步人工通过反馈后才进入第 5 步倍速、清晰度和定时关闭。

## 安全区域修正版交付补记

- 31 个本步 Dart 文件格式检查：0 变化；短剧模块/数据/服务及对应测试目标分析无诊断。
- 搜索/记录 UI 及新增原生布局回归 5 项通过；全量 `fvm flutter test --no-pub --reporter compact`：753 通过、1 项既有跳过、0 失败。
- 全仓分析仍为 350 个既有 info/warning、0 ERROR。
- 最新 `fvm flutter build apk --debug --no-pub` 成功（34.3 秒），未做 Android 真机复测。
- iPhone 17 最新正常 Debug 构建成功（47.5 秒）；安装启动后已收到应用启动日志，并通过 `xcrun devicectl device process launch` 成功打开 `com.danbo.dbxq3`。Flutter 无线 VM 服务发现超过 75 秒，调试连接尚未确认；不影响手机端打开复测。
- 共享 AppGlassNavigationScaffold 无修改。70 个受保护文件中排除本步已授权文件后，其他文件哈希无变化。
- 本步人工验收仍待用户反馈，4.2 不勾选；未进入后续步骤。

用户反馈“好的已测试，请继续下一步吧”，第 4 步人工通过，开始第 5 步。
