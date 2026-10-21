# 实施任务

## 1. 卡片状态与本地恢复协议

- [x] 1.1 新增可注入原生桥、有效快照/恢复索引及状态机测试；先证明真实后台才 show、无首帧不发布、重复生命周期不重复创建、迟到创建/封面不复活卡片，再实现并通过对应测试。
- [x] 1.2 实现独立版本化单条恢复索引与当前身份/历史校验；使用隔离 GetStorage 目录验证旧记录读取、durable-write 失败、8 小时过期、损坏/伪造 token、游客登录/退出、关闭和删除历史后失效，保证原历史格式不变。

## 2. Flutter 生命周期、启动与导航

- [x] 2.1 在 AppSession 正确阶段注册卡片服务，Binding 注入，Route Controller 接入有效快照、后台/前台与关闭/切剧清理；新增路由生命周期测试覆盖快速往返、inactive、切集交错、定时停止和关闭期间迟到结果。
- [x] 2.2 实现 Navigator ready 后单次消费的热/冷启动恢复入口，校验原生点击后复用当前 route 或 await 旧 route 关闭再构造 ShortplayPlayerRequest；测试重复点击、服务/身份迟到、新选择优先、无网络和缓存恢复。
- [x] 2.3 为新短剧增加受控系统媒体展示策略和后台 Play 防护；扩展 `test/app/services/media_playback_coordinator_test.dart` 与短剧播放测试，验证卡片和媒体通知不重复、后台无声、音乐/有声书/普通影视通知及互斥不回归。

## 3. Android 通知

- [x] 3.1 在 MainActivity 配套原生桥与通知管理类，增加低重要性频道、折叠/展开布局、真实海报/失败占位、单通知 ID、8 小时 timeout；通过原生辅助类/通道测试及 Android 构建，确认不新增前台服务。
- [ ] 3.2 增加 POST_NOTIFICATIONS 声明及前台一次按需申请、检查频道/锁屏可见性；通过授权结果测试与 Android 13+ 真机拒绝/撤销/重新授权检查，不在后台弹授权框。
- [ ] 3.3 增加 immutable 显式 PendingIntent 和初始 Intent/onNewIntent 消费；验证热启动、系统回收后冷启动、正文/按钮、连点、返回栈及其他插件转发保持正常。

## 4. iOS 实时活动

- [x] 4.1 增加 ShortplayResumeWidget target、共享 ActivityAttributes、主 App 支持配置与受控 URL scheme；主 App Bundle ID/最低系统/签名团队不变，扩展标识由现有主标识派生。通过 Xcode 工程配置检查和无签名构建验证嵌入正确。
- [ ] 4.2 增加主 App/扩展封面 App Group 能力与有界本地封面共享、锁屏/灵动岛视图；验证海报缺失占位、长标题/大字体/深浅色，不将海报二进制塞入 Activity 状态；使用现有签名团队验证 capability，不更换团队/证书。
- [ ] 4.3 增加前台预创建、节流更新、后台快照、恢复/失效结束、系统移除后本轮不重建及不支持系统降级；原生桥测试覆盖拒绝/调用失败/旧活动清理，按用户最新要求直接在 iPhone 17 真机验证基本展示，不使用模拟器。
- [ ] 4.4 接入兼容 FlutterSceneDelegate 的 URL 冷/热启动转发和待处理点击；测试固定 scheme/host/path/token 校验、插件转发保留、无任意路由、点击后 App 前台才播放，真机确认锁屏解锁后正确恢复。

## 5. 综合验证与交付

- [x] 5.1 对本次 Dart 文件运行 `fvm dart format --output=none --set-exit-if-changed` 和 `fvm dart analyze`，运行相关 shortplay/媒体协调测试，再运行 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` 与 `fvm flutter test --no-pub --reporter compact`；记录新增诊断与既有基线，验收 0 ERROR 且不新增诊断。
- [x] 5.2 运行 `fvm flutter build apk --debug`、`fvm flutter build ios --debug --no-codesign`；检查扩展嵌入和配置产物，保留现有 SPM/CocoaPods 回退、短剧正式门禁及签名身份；不使用正式打包脚本或 flutter clean。
- [ ] 5.3 在可用 iPhone/Android 真机完成锁屏/Home、真实封面/剧名/集数、按钮/正文点击、当前集/进度、系统回收后冷启动、关闭历史、切账号、其他媒体抢占、定时停止、断网/缓存及用户滑走卡片验收；单独记录强制结束/重启的系统限制，未实测项保持未完成。
- [x] 5.4 检查 `git diff --check`、`git status --short`、目标 diff 和 `openspec validate add-shortplay-resume-card --strict`；交付修改清单、自动检查/构建与设备证据、回滚说明及签名/App Group 阻塞。桌面仅验证 no-op/不初始化移动桥，Windows/Linux 不声称已本地构建。

## 6. 本次交付记录

- 代码和两端构建已完成；未勾选项保留其设备/签名/实际系统交互验收要求，不以协议测试或构建代替。
- 目标回归45项通过，Android原生30条断言及Swift原生协议通过；全仓955项通过、1项原有跳过、1项已在HEAD复现的分享页大字体基线失败。
- iOS无签名构建不验证正式App Group描述文件；没有更换证书、团队或版本。
- 初次真机签名因 Xcode 未登录、描述文件缺少 App Group 而失败；用户登录后主 App/扩展描述文件成功更新，均支持 App Group 和目标 iPhone 17。Profile 签名构建与 codesign 完整性检查通过，已在物理 iPhone 17 覆盖安装、启动并截图确认进入首页，未卸载或清除数据。锁屏卡片与续播等实际交互仍待设备验收。
- 完整证据与设备清单：`docs/testing/shortplay_resume_card_20261016.md`。
