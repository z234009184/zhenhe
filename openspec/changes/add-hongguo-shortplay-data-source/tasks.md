# Tasks

## 1. 签名与传输基础

- [x] 1.1 新增 `lib/app/services/shortplay/hongguo/hongguo_sign.dart`，实现经典 `X-Gorgon`、评论版 `X-Gorgon`、`X-Argus`、`X-Ladon` 与 SM3；用固定时间戳与固定 nonce 生成金标向量并写入单测，运行 `fvm flutter test test/app/services/shortplay/hongguo_sign_test.dart` 通过
- [x] 1.2 新增 `hongguo_device.dart`，生成并持久化 19 位 `device_id/iid`（GetStorage 键 `shortplay_hongguo_device_v1`），并发初始化只执行一次；用临时存储目录测试首次生成、重启复用与非法值重建
- [x] 1.3 新增 `hongguo_transport.dart`，统一公共 query、请求头、签名装配、30 秒接收超时、`CancelToken` 透传与阶段化中文错误；用 Dio mock adapter 验证目录请求头包含 `X-Gorgon`、播放请求额外包含 `X-Argus`/`X-Ladon`，取消后抛取消错误

## 2. 模型映射

- [x] 2.1 新增 `hongguo_mapper.dart`：目录行（含嵌套 `video_data`）→ `ShortplaySeries`，覆盖缺失标题/封面、去重与非法 ID 跳过；单测覆盖正常、缺字段、重复 ID
- [x] 2.2 详情响应 → `ShortplayEpisodeDirectory`，按 `vid_index` 升序且从 1 连续编号，剧集身份不一致时抛错；单测覆盖正常、乱序、他剧混入、空分集
- [x] 2.3 `video_model` 响应 → `List<ShortplayMediaSource>`，包含 `spade_a` 本地解码、`bytevc2` 过滤、清晰度优先级与非法地址跳过；用已抓取的真实响应片段做离线单测，断言密钥为 32 位 hex

## 3. 数据源能力

- [x] 3.1 实现 `ShortplayCatalogApi`：推荐用空 genre，真人剧/漫剧/AI剧用对应 genre，携带 `filter_ids` 去重与 `offset/session_id` 游标；单测验证四个分类的参数、去重追加与「offset 不前进即停止」
- [x] 3.2 实现 `ShortplayDirectoryApi`：详情接口取分集并合并剧名/封面/简介/连载状态；复用 2.2 的异常路径
- [x] 3.3 实现 `ShortplayApi` 与 `ShortplayQualityApi`：`resolve`/`resolveQuality` 走 `video_model`，按档位筛选并返回 `definitions`；单测覆盖默认档、指定档不存在、全部编码不受支持
- [x] 3.4 实现 `ShortplaySearchApi`：抓取 `hongguoduanju.com/search/{keyword}` 的 `_ROUTER_DATA`，解析 `searchList`，单页返回 `nextOffset = null`；单测覆盖命中、空结果、结构异常、超大响应拒绝
- [x] 3.5 实现 `ShortplayDanmakuApi`：评论接口 + 评论版签名，30 秒窗口映射到 `ShortplayDanmakuPage`；单测覆盖正常窗口、空弹幕、接口失败；真机冒烟失败时保留「弹幕暂不可用」降级
- [x] 3.6 实现 `ShortplayShareApi`：本地提取候选 ID 并逐个用详情校验，标题优先级为服务端剧名 > 《…》 > 兜底；单测覆盖成功、多候选、全部无效、无数字

## 4. 接线与移除中转

- [x] 4.1 新增 `shortplay_api_factory.dart` 并由 4 个控制器改用工厂，`ShortplayApiException` 迁移到独立文件；运行 `fvm flutter test test/app/modules/shortplay` 验证控制器行为不变
- [x] 4.2 调整 `ShortplayCategory` 为 `recommend/live/comic/ai`，`hasAudience` 全为 false，更新默认值、视图标签与相关测试；运行 `fvm flutter test test/app/modules/shortplay test/app/data/shortplay` 通过
- [x] 4.3 真机验证通过后删除 `shortplay_api_client.dart` 与 `test/app/services/shortplay/shortplay_*_api_test.dart` 中已失效用例，确认 `grep -rn "api.weeou.com" lib/` 无结果

## 5. 验证

- [x] 5.1 运行 `fvm dart format --output=none --set-exit-if-changed` 与 `fvm dart analyze lib/app/services/shortplay lib/app/modules/shortplay lib/app/data/shortplay`，0 error 且无新增告警
- [x] 5.2 运行 `fvm flutter test test/app/services/shortplay test/app/modules/shortplay test/app/data/shortplay` 全部通过
- [x] 5.3 国内网络 + Android 真机走通：推荐流 → 切分类 → 搜索 → 分享识别 → 播放 → 切集 → 预热 → 缓存 → 历史/续播，记录每一步结果与失败阶段
- [ ] 5.4 运行 `fvm flutter build apk --debug` 与 `fvm flutter build ios --debug --no-codesign`，确认无新增依赖与原生差异
- [x] 5.5 执行 `git diff --check` 与 `git status --short`，确认没有临时探针脚本、调试日志或用户原有修改被覆盖

## 6. 移除编译开关与旧签名门禁

- [x] 6.1 删除 `SHORTPLAY_VALIDATION` 与审核模式判断，`ShortplayPlatformPolicy` 只按平台返回；更新根导航、续播导航与策略测试
- [x] 6.2 删除 `validationEnabled` 与 `signaturePassed` 门禁，改为只要求解密库可用；同步播放路由、诊断页与相关测试
- [x] 6.3 运行 `fvm flutter test test/app/modules/shortplay test/app/services/shortplay test/app/modules/root`，除既有分享页布局用例外全部通过
- [ ] 6.4 用不带任何 `--dart-define` 的 Android 构建安装并确认短剧入口可见（需要用户登录后确认）

## 7. 清理中转签名原生资产

- [x] 7.1 删除 Android `libweeou_sign.so`、`sign_result.h` 与 JNI 签名函数，`probe()` 只检查解密库
- [x] 7.2 删除 iOS `WeeouSign.xcframework`、签名头文件与实现，更新 podspec 的头文件搜索与 vendored framework
- [x] 7.3 删除 Dart `sign()`、`signAvailable` 字段与插件测试，更新验证页与宿主测试构造
- [x] 7.4 运行插件测试与宿主短剧测试，确认无签名引用残留
- [x] 7.5 重新构建 Android 包并检查 APK 只含 `libshortplay_crypto.so`，真机探针连续两次通过

## 8. 修复红果风控导致的空包

- [x] 8.1 按参考实现补 App 版 Argus（installId + 请求体 SM3）与 Ladon（时间戳-aid），保留评论版供弹幕使用
- [x] 8.2 增加设备注册与持久化，签名请求前自动注册；空包时换号重试最多 3 次，注册失败暂停 10 分钟
- [x] 8.3 用独立 Python 参考实现交叉校验签名，`X-Gorgon`/`X-Argus`/`X-Ladon` 逐字节一致
- [x] 8.4 更新签名与换号单测，`fvm flutter test test/app/services/shortplay` 通过
- [ ] 8.5 国内网络真机复测目录、详情、播放、预热与弹幕（2026-10-21 实测：签名接口全部空包，待确定兜底方案）

## 9. 2026-10-21 改版：官网 SSR + 新版 App 签名取流

- [x] 9.1 新增 `hongguo_media_codec.dart`，移植 `X-Gorgon`/`X-Helios`/`X-Medusa`/`AesV3`/`xmxor`/`hashF13`/`branchOf`/`deriveContentKey`/`decryptSpadeUrl`；随机源与时间可注入
- [x] 9.2 用 Node 参考实现生成固定向量（query 编码、Gorgon、Helios、Medusa、AES、xmxor、hash branch 0/1/2、spade 密钥与 URL、完整签名请求与请求头），Dart 单测逐字节通过
- [x] 9.3 新增 `hongguo_signed_media.dart`：签名请求、`fallback_api` 跟随、域名白名单、`key_seed` 解密、清晰度排序与 1080p 选择；单测覆盖自动/指定档、H.264 优先、`key_seed`、非法域名与业务失败
- [x] 9.4 新增 `hongguo_web_api.dart`：分类页 `_ROUTER_DATA`、`/player/{sid}` 的 `vid_list`、搜索与分享校验；分页按 `totalPages` 停止，分集按 `vid_list` 下标零基映射
- [x] 9.5 `HongguoShortplayApi` 改为组合 web + signed，保留 `transport` 构造参数兼容桌面探针；`fetchDanmaku` 抛「弹幕暂不可用」
- [x] 9.6 新增 `ShortplayFeatures.danmaku = false`，隐藏移动端弹幕层、设置面板开关与桌面端按钮，`_syncDanmaku` 在关闭时只同步预热；更新弹幕集成测试为「不请求、不绘制、无开关」
- [x] 9.7 `fvm dart analyze lib/app/services/shortplay lib/app/modules/shortplay integration_test` 0 issue；相关单测除既有分享页窄屏布局用例外全部通过
- [x] 9.8 真机 `BYWOTCHUT4FALRYX` 探针通过：目录 → 分集 86 集 → 末集（锁定集）解析 `hevc/1080p` → 原生首帧 → 下一集预热 → 真实缓存（该剧仅提供 1080p）并生成本地 `file://` 地址；`fetchDanmaku` 按预期拒绝
- [x] 9.9 测试构建临时 `applicationIdSuffix = ".debug"` 已还原，`android/app/build.gradle.kts` 无 diff；未修改并行桌面短剧文件
- [ ] 9.10 清理旧设备注册/换号/旧签名：桌面集成探针仍以 `HongguoTransport` 构造 API，需与并行桌面任务协调后再删除；当前生产路径已不再调用

## 10. 2026-11-01 播放协议修复

- [x] 10.1 实现匿名设备注册与并发复用、失败冷却和空包受限换号，以单测验证请求、错误及取消。
- [x] 10.2 采用注册身份取流，支持直接片源与 fallback，测试安全限制、解析与清晰度。
- [ ] 10.3 运行静态分析、相关测试、真实接口探针及设备首帧验证，记录实际结果。
  - 已通过真实接口目录、分集和取流探针，以及 iOS 27.0 模拟器首帧、预热和缓存探针；Android/iOS 真机尚未验证。
