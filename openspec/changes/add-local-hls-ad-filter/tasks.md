# Tasks

## 1. 规则与真实样本回归

- [x] 1.1 将用户提供的 master/media 列表加入 `test/fixtures/hls_ad_filter/`，只替换测试域名；验证 fixture 保留 353 个切片、精确标记和 301.342703–327.102703 秒广告区间，不依赖在线 CDN 或凭据。
- [x] 1.2 先补 `test/app/services/hls_ad_filter/hls_ad_filter_test.dart`：真实样本、其他时间点/数量、多个广告、普通断点、伪标记、缺边界、原片不连续、加密/MAP/BYTERANGE/动态列表等用例；运行确认实现前存在预期失败。
- [x] 1.3 实现纯逻辑 `ppvod-ad-injected-v1` 规则及完整校验，六位编号解析允许前缀含数字；运行规则测试验证样本只删除 7 个广告、正片顺序不变、关闭断点保留、疑似结构原样返回。
- [x] 1.4 先补时间映射测试，再实现整数微秒区间映射；验证 360 秒 ↔ 334.24 秒、广告内位置、衔接点、多个区间、结束位置和未过滤恒等映射，误差不超过 fixture 的微秒精度。

## 2. 请求与本地列表资源

- [x] 2.1 实现可注入 Dio 的播放准备服务，支持直接媒体列表和三层以内单变体 master；adapter 测试验证请求头、重定向后的 URI 解析、循环引用、未知类型、非 HLS 与复杂 master 原地址回退。
- [x] 2.2 实现 3 秒总预算、实际响应流 1 MiB 限额及取消控制；测试在超时、超长流、无 Content-Length 和取消后无继续回写或泄漏请求。
- [x] 2.3 实现 `PreparedHlsPlayback` 与回环列表服务，只绑定 `127.0.0.1` 动态端口并提供会话专属 GET/HEAD；真实本机 HTTP 测试验证 MIME、长度、绝对 TS 地址、未知路径/方法拒绝和服务释放。
- [x] 2.4 增加过滤结果及资源使用权测试，验证主播放器和 PiP 共用结果、最后一个使用者释放后服务关闭、过期结果释放不影响新会话；诊断只输出规则/数量/时长/阶段。

## 3. 普通影视播放与恢复接入

- [x] 3.1 在 `PlayerController.playChange()` 的在线解析后接入准备服务，保留下载/本地文件/非 HLS 路径；补初始化测试验证传入各后端的是有效准备地址和原媒体请求头。
- [x] 3.2 显式区分传入续播位置的时间轴，检查全部 `playChange()` 调用点；补历史初播、手动重试、后端降级、卡顿恢复、AirPlay 重建用例，验证换算一次且不从零播放。
- [x] 3.3 接入准备请求取消与 `_playChangeToken` / `PlaybackRecoverySession`，补快速切集、切源、退出和初始化失败竞态测试；验证旧结果不能创建播放器或关闭新会话资源。
- [x] 3.4 实现同媒体会话内最多一次的原地址回退，跨后端降级保留禁用标记；测试过滤加载/定位失败时正确映射可信位置，原地址再次失败进入既有错误重试而非循环过滤。

## 4. 历史、弹幕、画中画与投屏一致性

- [x] 4.1 提供历史原时间轴 getter，修改周期、退出和睡眠保存入口；测试 guest/登录保存路径、旧历史广告内/广告后位置、未过滤流与自动下一集，验证历史 schema 不变且无回环地址写入实体。
- [x] 4.2 弹幕读取、seek 同步和发送位置使用原片源时间；测试广告后弹幕保持同步，被删广告内弹幕不进入正常画面。
- [x] 4.3 iOS PiP 改用会话准备地址及已有 `additionalData.headers`，返回使用同一播放时间轴；channel/mock 测试验证不重新解析含广告地址、过期启动失效及退出释放顺序。
- [x] 4.4 DLNA 使用原解析地址与原时间轴起播，AirPlay 本机切换保留过滤结果；测试电视不会收到回环地址且后端切换不会重复减时。

## 5. 自动验证与交付证据

- [x] 5.1 对本次 Dart 文件执行 `fvm dart format --output=none --set-exit-if-changed <本次文件>` 和 `fvm dart analyze <本次文件>`，再执行 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`；记录本次无新增诊断、全仓 0 ERROR。
- [x] 5.2 运行 `fvm flutter test --no-pub test/app/services/hls_ad_filter/`、本次播放器集成测试、现有 `playback_recovery_test.dart` / `player_controller_recovery_test.dart` 及受影响历史/PiP/弹幕/投屏测试；记录通过数量及任何真实失败。
- [x] 5.3 运行 `fvm flutter test --no-pub --reporter compact`，确认跨模块回归；不修改或归入本次结论的用户原有媒体处理/下载工作。
- [x] 5.4 按受影响平台执行 `fvm flutter build apk --debug`、`fvm flutter build ios --debug --no-codesign`、`fvm flutter build macos --debug`；记录构建结果、外部依赖阻塞及 Windows/Linux 未在本机验证的范围。
- [x] 5.5 检查 `git diff --check`、`git status --short` 和本次目标 diff；交付验证记录，确认只有本次文件变更，无依赖升级、平台权限变更、完整私有地址或临时调试代码。

## 6. 真实播放器验收

- [ ] 6.1 在 iOS 真机使用用户样本从广告前起播，验证广告切片不请求、正片直接衔接、声音画面同步、拖动和接近结束行为；记录系统/FVP 可用后端、设备、系统版本和实际结果，不能以 mock 代替。
- [ ] 6.2 在 iOS 真机验证旧历史续播、广告后重试、快速切集切源、前后台、进入/退出 PiP、后台跨广告衔接；记录失败及回退行为，确认没有重叠声音、从头播放或位置偏移。
- [ ] 6.3 Android/macOS 可用后端补一次真实广告边界播放；Windows/Linux 由对应 workflow 和运行设备补构建/播放证据。未取得设备证据的项目保持未完成并明确说明。
