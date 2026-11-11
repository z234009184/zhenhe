# Tasks

## 1. 版本与发布基线

- [x] 1.1 版本对齐：`pubspec.yaml` 改为 `1.0.0+1`，`packaging/windows/setup.iss` 的默认 `MyAppVersion` 改为 `1.0.0`；验证：`grep -n "^version:" pubspec.yaml` 输出 `1.0.0+1`，CI 仍按 pubspec 传参不受影响。
- [x] 1.2 构建产物版本核对：iOS 主应用与扩展、Android、macOS 均由 pubspec 驱动，`ios/Flutter/Generated.xcconfig` 与 `macos/Flutter/ephemeral/*` 为忽略文件由构建刷新；验证：`fvm flutter build ios --debug --no-codesign` 后读取 `Runner.app/Info.plist` 与 `PlugIns/ShortplayResumeWidget.appex/Info.plist`，两者均为 `1.0.0 (1)`，并运行 `python3 ios/ResumeCardTests/check_build.py --bundle-id com.zhenhe.app --app <Runner.app>`。
- [ ] 1.3 构建号规则确认：首版构建号为 `1`，后续只增不减，正式发布脚本会把版本规范为 `1.0.0+YYMMDD01`；验证：`python3 -m unittest scripts/tests/test_build_zhenhe.py` 通过，并记录首次上传使用的构建号。

## 2. 后台与数据

- [x] 2.1 新增 `database/migrations/004_capability_gate.sql`：为 `public.config` 幂等添加 `capability_preset`（默认 `review`）、`capability_overrides`、`capability_overrides`、`capability_updated_at`，删除旧 `review_version`，补列注释与预设取值约束；验证：本地只读核对列清单与默认值，回滚段写明 `set capability_preset='full'` 与 `drop column` 两种回退。
- [x] 2.2 提供后台操作说明（`docs/capability-gate.md`）：首次发布默认审核面、逐项覆盖、通过后切 `full` 的 SQL 与验证查询；验证：按文档在测试行执行一遍 `select capability_preset, review_mode_builds` 能读到预期值。
- [x] 2.3 经用户确认后执行迁移，核对线上 `config` 行仍可被 `anon` 读取（现有 `config_read` 策略不变）；验证：匿名客户端执行 `select capability_preset from config` 返回 `review`。

## 3. 能力服务

- [x] 3.1 新增 `lib/app/services/capability/app_capability.dart`、`capability_preset.dart`、`capability_resolver.dart`：能力枚举、`full`/`review` 预设、纯函数解析（预设 → 覆盖 → 应急锁定 → 平台门禁），非法值按审核面处理；验证：`fvm flutter test test/app/services/capability/capability_resolver_test.dart` 覆盖预设、覆盖、应急锁定、非法值、平台差异。
- [x] 3.2 新增 `capability_service.dart`：独立轻量查询 `config`（不改 `AppConfigEntity` 与生成文件）、`AppConstants` 新增缓存键、有缓存同步 seed / 无缓存有界等待一次查询、前台周期刷新与回前台强制刷新、generation 防旧响应覆盖；验证：`capability_service_test.dart` 覆盖缓存优先、游客可读、无缓存成功与失败回退、超时沿用上次值、旧响应丢弃。
- [x] 3.3 在 `AppSession.initService()` 中 Supabase 初始化之后、`runApp` 之前注册能力服务，并让 `checkIsReview()` 只作为兼容入口把 `isReviewing` 交给服务镜像（同时停用旧 `review_version` 匹配）；验证：`capability_service_test.dart` 与 `app_session` 相关用例通过，游客启动时 `isReviewing` 按后台结果置位。

## 4. 根导航

- [x] 4.1 `root_tab_destination.dart` 新增 `RootTabId.player` 与按能力生成入口集合的 `buildRootTabIds`（审核面 `[player, profile]`，完整面按能力与平台裁剪）；验证：`root_tab_destination_test.dart` 覆盖两种预设、短剧平台门禁、桌面与移动端一致。
- [x] 4.2 `RootController` 改为响应式入口集合：懒构建页面映射、能力变化时收敛索引、重建已访问集合、清理 `pendingMediaIndex`/`retainedMediaIndex`，先释放媒体再提交，并保留 `widgets` 可赋值以兼容现有测试；验证：`root_controller_test.dart` 增补「当前入口被关闭」「入口恢复」「媒体释放顺序」用例且原有生命周期用例语义不变。
- [x] 4.3 `root_view.dart` 在 `Obx` 中构建底栏/侧栏项与页面集合，索引仍按 `RootTabId` 解析；验证：`root_view_test.dart` 覆盖审核面两个入口、完整面五个入口、窄屏与宽屏。

## 5. 路由门禁与游客入口

- [x] 5.1 新增 `CapabilityRouteMiddleware` 并在 `AppPages` 构造期一次性注入全部 `GetPage`（`priority -100`，先于 `ReadingAuthGuard`），关闭能力重定向到可用首入口并给出中文提示；验证：新增 `capability_route_middleware_test.dart` 覆盖关闭能力重定向、守卫顺序、未关闭能力正常进入。
- [x] 5.2 `RootBinding` 按能力注册短剧与文音绑定，`ShortplayResumeNavigation` 与 `MethodChannelShortplayResumeCard.prepare/show` 在能力关闭时直接返回；验证：相关测试通过，能力关闭时无短剧数据写入。
- [x] 5.3 首启与登出按能力判定：`lib/main.dart` 的 `initialRoute` 与 `lib/app_session.dart` 的 `signedOut` 在审核面回 `ROOT`、完整面保持进 `LOGIN`；验证：新增首启用例覆盖审核面游客直达 `ROOT`、审核面登出回 `ROOT`、完整面无会话进 `LOGIN`。

## 6. 审核面播放器

- [x] 6.1 新增 `lib/app/modules/local_player/`（控制器、视图、绑定、路由 `Routes.LOCAL_PLAYER`）：本机文件选择、链接校验与播放、最近播放列表与清除，游客可用；验证：`local_player_controller_test.dart` 覆盖非法链接拒绝、最近播放写入/去重/清除、切换 token 使旧任务失效。
- [ ] 6.2 播放会话复用 `PlayerController.setDataSource` + `playChange`，构造最小 `MovieDetailEntity`（仅 `vodName` 与单集 `episodeList`），离开时按暂停 → 移除监听 → 释放顺序清理；验证：目标文件 `analyze` 0 error，并在 Android 与 iOS 真机各播放一次本机文件与一条 m3u8 链接，记录设备证据。
- [x] 6.3 审核面播放器不发起第三方内容请求、不写豆瓣元数据与会员校验；验证：`local_player` 源码断言 + 运行时抓包确认仅访问用户输入地址。

## 7. 审核面页面白名单

- [x] 7.5 审核面文案改造：设置页播放段只保留播放内核与历史开关，用户协议 / 隐私政策 / 关于改用播放器工具口径（集中在 `review_copy.dart`），游客「我的」补设置入口保证隐私政策可达；验证：`test/app/modules/review_copy_test.dart` 8 项通过。

- [x] 7.4 会员与充值收口：`vip` 能力关闭时不显示会员卡片、金币余额、会员徽标与「开通成功」提示，`requireVip` 直接返回不跳转，会员/金币/后台管理路由由门禁拦截；验证：`test/app/services/vip_capability_test.dart` 4 项通过，profile 与 root 相关测试无回归。

- [x] 7.1 `profile_view.dart` 改为按能力渲染：游客态显示登录卡 + 播放器/工具/设置，登录态显示账户服务、工具、设置，`invite`/`vip` 由能力控制；验证：`profile` 相关测试覆盖审核面游客态、登录态与完整面服务项集合。
- [x] 7.2 `setting_view.dart` 改为白名单：审核面保留隐私政策、用户协议、关于、支持设备、主题与播放设置（且不依赖登录），隐藏内部项；验证：新增源码断言测试（复用 `test/support_style_source.dart` 范式）证明审核面仍能打开隐私政策与用户协议。
- [x] 7.3 `tool_view.dart` 按 `tool` 能力决定可达性，第三方站点列表仅在完整面加载；验证：`tool` 相关测试通过，审核面不请求 `websides`。

## 8. iOS 提交要件

- [x] 8.1 新增 `ios/Runner/PrivacyInfo.xcprivacy` 并加入 Runner target resources，按 Pods 内实际 SDK 与网络行为声明追踪、数据收集与 required-reason API；验证：`fvm flutter build ios --debug --no-codesign` 后确认 `Runner.app/PrivacyInfo.xcprivacy` 存在且可被 `plutil` 解析。
- [x] 8.2 收窄 `ios/Runner/Info.plist` 的 ATS 例外为 `NSAllowsArbitraryLoadsForMedia` + `NSAllowsLocalNetworking`（或给出保留 `NSAllowsArbitraryLoads` 的说明并写入审核备注）；验证：iOS Debug 构建成功，本机文件与 m3u8 链接播放正常，HTTP 直链行为记录在验收备注。
- [x] 8.3 扩展显示名改为 `$(ZHENHE_WIDGET_DISPLAY_NAME)`，审核面使用中性名称；`shortplay` 关闭时不写 App Group、不启动实时活动；验证：能力关闭后冷启动，桌面小组件无短剧内容，`check_build.py` 记录的扩展显示名符合预期。
- [ ] 8.4 整理 App Store Connect 首次提交清单（名称/副标题/分类/隐私政策与支持 URL/年龄分级/审核备注含演示账号与开关说明）；验证：清单逐项与线上表单对照打勾，提审人可查阅。

## 9. 集成验证与文档

- [x] 9.1 全链路回归：`fvm dart format`、目标目录 `fvm dart analyze`、`fvm flutter test`（能力、导航、路由、首启、播放器工具、页面）；验证：本次不新增分析诊断且 0 ERROR，相关测试全绿。
- [x] 9.2 三端 Debug 构建：Android Debug、`fvm flutter build ios --debug --no-codesign`、macOS Debug；验证：三项构建成功，Windows/Linux 交由现有 workflow 并如实标注未在本机验证。
- [x] 9.3 更新 `docs/design/zhenhe_design.md` 与 `AGENTS.md` 中「根导航固定五项 / 审核模式已删除 / 自行分发不上架」的旧表述，改为「按后台能力预设生成入口，完整面固定五项；首次发布以审核面上架 TestFlight」；验证：文档间表述一致，无互相矛盾的门禁描述。
- [ ] 9.4 提审前真机核对：审核面为播放器 + 我的、无短剧/直播/文音入口、游客可播放、隐私政策可达、无第三方站点；通过审核后切 `full` 并确认五个入口恢复；验证：两次切换各留一份截图与 `select` 结果记录。

## Workflow follow-up

- 用户批准并完成上述任务后，再运行 `$openspec-archive-change` 归档本变更。
- 归档前确认 `openspec/specs` 中的 `capability-gate` 与 `local-player` 规格与实现一致。
