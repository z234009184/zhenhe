# Design

## Context

- 短剧模块的数据契约集中在 `lib/app/services/shortplay/shortplay_api_client.dart`：`ShortplayApi`、`ShortplayCatalogApi`、`ShortplayDirectoryApi`、`ShortplaySearchApi`、`ShortplayQualityApi`、`ShortplayDanmakuApi`、`ShortplayShareApi`。
- 播放链路只消费 `ShortplayMediaSource`（`lib/app/data/shortplay/shortplay_models.dart`），原生播放、预热、下载、缓存都只读取 `url + keyHex + definition`，因此数据源可以整体替换而不触碰播放器。
- 现有客户端强依赖 `api.weeou.com` 的 `X-Dusa` 原生签名（`MethodChannelShortplayNative.sign`）与 `/algorithm/spade` 换钥，是本次要移除的耦合点。
- 分类枚举 `ShortplayCategory`（`shortplay_models.dart:122`）目前映射到中转的 `rank` 参数；红果侧没有同名的「新剧 / 热播 / 飙升」，需要重映射。
- 已实测的协议事实（国内网络、真机外）：
  - 目录 `POST /reading/distribution/category/landpage/v/`，仅需 `X-Gorgon`，返回 `video_data / next_offset / has_more / session_id`。
  - 详情 `POST /novel/player/video_detail/v1/`，仅需 `X-Gorgon`，返回 `video_data.video_list[].vid / vid_index`。
  - 播放 `POST /novel/player/video_model/v1/`，除 `X-Gorgon` 外必须补 `X-Argus` 与 `X-Ladon`，否则返回 200 空包；补齐后返回 5 档媒体。
  - `encrypt_info.spade_a` 可在本地解出 16 字节 CENC 密钥（32 位 hex），与现有 `keyHex` 语义一致。
  - 媒体直链 `Range` 请求返回 206 `video/mp4`，不依赖 `Referer`。
  - 搜索页 `GET https://hongguoduanju.com/search/{keyword}` 的 `_ROUTER_DATA` 内含 `searchList`，首条 ID 与 App 详情返回一致，说明两边是同一套剧集 ID。
  - 男频/女频在红果是数字筛选值，`male/female` 返回空列表，无法直接沿用。

## Goals / Non-Goals

**Goals:**

- 用纯 Dart 实现红果数据源，覆盖目录/推荐、详情、搜索、播放解析、弹幕、分享识别，并完全替代 `api.weeou.com` 的运行时调用。
- 保持 `ShortplayMediaSource` 契约、预热链路、缓存格式、历史记录与续播卡不变。
- 把签名与协议常量集中到一处，降低后续协议变化时的修改面。
- 提供可测试的单元边界：签名、映射、分页守卫、密钥解码、分享解析都能脱离网络验证。

**Non-Goals:**

- 不引入 Go 核心或 FFI，不新增原生代码，不修改 `third_party/danbo_shortplay_native` 的通道与实现。
- 不再保留 `libweeou_sign.so`、`WeeouSign.xcframework` 与原生 `sign` 方法；诊断页只检查解密库。
- 不接入红果以外的站源（韩小圈、鬼片、青空等），不改播放器后端与桌面播放策略。
- 不新增 Supabase 表、字段或 RPC。

## Decisions

### 1. 纯 Dart 直连，而不是复用 guoapp 的 Go 核心

实测目录、详情、播放取流与密钥解码都能在 Dart 侧完成，签名算法只依赖 MD5、SM3、AES 与位运算；Go 核心还会带来 Android/iOS 双工具链、二进制体积与 FFI 生命周期问题。选择纯 Dart，代价是协议变化时需要自行维护。

**备选**：FFI 复用 `duanju_core` —— 复用度高，但构建与发版成本明显更高，且 `core_bridge` 本身不支持 macOS/Linux，与仓库跨平台基线冲突。

### 2. 分层：传输、协议、映射、门面

- `hongguo_sign.dart`：`gorgon` / `commentGorgon` / `argus` / `ladon` + SM3，纯函数，可单测。
- `hongguo_transport.dart`：Dio 请求、公共 query、设备标识、签名装配、超时、取消、错误归一化为 `ShortplayApiException`。
- `hongguo_mapper.dart`：JSON → `ShortplaySeries / ShortplayEpisode / ShortplayMediaSource`，包含编码过滤与清晰度排序。
- `hongguo_shortplay_api.dart`：实现全部 `Shortplay*Api` 接口，内部组合上面的模块；`dispose` 只关闭自己的 Dio。
- `shortplay_api_factory.dart`：唯一构造入口，替换 4 个控制器里的 `ShortplayApiClient.fromHost(...)`。

播放、预热、缓存、历史代码零改动；`ShortplayApiException` 迁移到独立文件，保持控制器现有 `catch` 分支不变。

**备选**：直接在 `ShortplayApiClient` 内加 `if (source == 'hongguo')` 分支 —— 会让旧客户端继续持有 `X-Dusa` 依赖，无法完成「摆脱中转」的目标。

### 3. 签名与设备标识

- 目录/详情/播放统一使用 App 版签名：经典 `X-Gorgon` + `X-Argus`（字段 4 为 `8662`、字段 6 为安装号、字段 13 为请求体 SM3）+ `X-Ladon`（载荷 `时间戳-aid`）。
- 弹幕使用评论版签名：评论版 `X-Gorgon` + `X-Argus`（旧常量、零摘要）+ `X-Ladon`（载荷 `时间戳-1611921764-3019`）。
- 两套签名必须在同一请求里成套使用，不能混装；协议常量集中在 `HongguoSign`。
- `X-Argus` 内部使用 SM3 与自实现轮函数，常量（`3019`、`1611921764`、`6.8.1.32` 等）集中在一个 `const` 区块并标注版本来源，便于协议变化时替换。
- 设备标识首次生成本地数字，随后在签名请求前调用 `https://log.snssdk.com/service/2/device_register/` 换取正式 `device_id` / `install_id`，并持久化到 GetStorage `shortplay_hongguo_device_v1`。
- 源站按设备号分桶，未注册或落在拒绝桶的设备号只返回空包；收到空包时注册新设备号并重试，最多 3 次。注册失败沿用当前设备号并暂停注册 10 分钟。
- 设备注册与换号只作用于非弹幕请求；弹幕失败直接降级，避免换号影响播放准备。
- 请求头固定 `User-Agent`、`X-XS-From-Web: 0`、`Sdk-Version: 2`，与已验证的请求保持一致。

**风险控制**：签名失败或返回空包时抛出带阶段名的中文错误（如「解析：接口拒绝请求」），不返回半成品。

### 4. 媒体解析

- 解析 `data.video_model`（对象或 JSON 字符串两种形态），遍历 `video_list`。
- 跳过 `bytevc2`（当前播放器不支持）以及 `main_url` 非法、`spade_a` 缺失的条目；保留 `h264 / h265 / bytevc1`。
- `spade_a` 本地解码：base64 → 标签长度 → 逐字节反混淆 → 32 位 hex；失败即报错。
- 清晰度取 `video_meta.definition`（`360p`…`1080p`），排序优先级 720p → 540p → 480p → 其余；`definitions` 保持降序去重，沿用现有设置面板的档位展示。
- 实测当前内容只提供 `bytevc2` 的 360p/480p/540p/720p 与 `bytevc1` 的 1080p（换 `aid`、`device_level`、`need_mp4_align`、`video_platform` 均相同）。过滤后实际可播档位只剩 1080p，这一点与现有客户端 `_supported` 过滤后的结果一致，属于内容侧现状而非本次回归；设置面板会只显示一个档位。
- 返回值仍是 `ShortplayMediaSource(url, keyHex, codec, definition, definitions)`，因此预热 `native.warm(url, keyHex)`、播放 `native.create(url, keyHex)` 与缓存下载都无需修改。

### 5. 目录、推荐与分页

- 目录使用 `ShortplayCursor(offset, sessionId)` 承载 `next_offset` 与 `session_id`，与现有控制器 `loadMore` 逻辑天然兼容。
- 分类映射：`推荐` → 空 `genre`（混合流）；`真人剧` → `short_play`；`漫剧` → `comic_series`；`AI剧` → `ai_series`；排序默认 `online_time`。
- 每次请求携带已见 ID 作为 `filter_ids`（有上限，如 200 条），并在客户端再次按 ID 去重，避免推荐流重复。
- 分页守卫沿用控制器现有规则：`next_offset` 未前进或结果为空即结束，防止死循环。

### 6. 搜索

- 使用站点搜索页 `_ROUTER_DATA.loaderData["search_(keyword)/page"].searchList`，逐项取 `video_data`，映射为 `ShortplaySeries`。
- 该页面只返回一页（实测约 10 条），因此 `nextOffset` 恒为 `null`，控制器不会显示「加载更多」。
- 响应体限制大小（例如 2 MB），解析失败或 `isSuccess != true` 时抛 `ShortplayApiException('搜索：返回结构无效')`。
- 保留现有 `ShortplayLibraryService` 的搜索历史读写，不改存储格式。

### 7. 弹幕

- 评论接口 `POST /novel/commentapi/comment/list/{videoId}/v1/`，使用评论版签名，请求体包含时间窗口参数。
- 时间窗口沿用 guoapp 的 30 秒切片；映射到现有 `ShortplayDanmakuPage`：`comments` 按偏移升序，`startOffsetMs/endOffsetMs` 为本次窗口，`cursor` 为空且 `hasMore=false`，由播放器按窗口自行续拉。
- 弹幕失败只影响弹幕层，播放与预热不受影响；实现完成后需真机验证一次，失败则保留「弹幕暂不可用」的降级提示。

### 8. 分享识别

- 从分享文本中提取 15–20 位数字候选（去重、最多 5 个），依次用详情接口校验，第一个返回有效分集的候选即采用。
- 标题优先用详情返回的剧名，其次用分享文本中的《…》，最后回退「分享短剧」。
- 无候选或全部校验失败时提示「未识别到有效短剧」，不进入播放器。

### 9. 分类枚举与 UI

- `ShortplayCategory` 改为 `recommend / live / comic / ai`，标签「推荐 / 真人剧 / 漫剧 / AI剧」，默认 `recommend`。
- `hasAudience` 全部返回 `false`，现有视图据此自动隐藏男频/女频行，无需删除组件，减少 UI 改动面。
- 分类不持久化，升级后默认进入「推荐」；测试中的旧分类引用一并更新。

### 10. 切换与回滚

- 先落地新数据源与工厂，控制器切到工厂；真机验证通过后再删除 `ShortplayApiClient` 与其测试。
- 回滚方式：`git revert` 本次提交即可恢复旧客户端；旧实现完整保留在 Git 历史中。
- 原生 `sign` 通道保持可用但不再被调用，避免同一变更同时改动原生工程。

### 11. 入口与自检门禁

- 删除 `SHORTPLAY_VALIDATION` 编译开关与审核模式判断：`ShortplayPlatformPolicy` 只按平台判断（Android / iOS），debug、profile、release 行为一致。
- 删除“必须先通过旧签名库自检”的门禁：播放只探测解密库是否可用（`cryptoAvailable`），不再调用 `MethodChannelShortplayNative.sign`。
- 目录与搜索是纯 HTTP，不依赖任何原生库，未就绪时也能加载；原生探针只影响播放。
- 桌面与 Web 仍不显示入口，因为原生解密播放只支持 Android / iOS。

## Risks / Trade-offs

- [红果私有协议变化导致取流失败] → 签名与常量集中管理，错误信息区分「目录 / 详情 / 解析 / 弹幕 / 搜索」阶段；失败时给出可重试提示，不静默降级。
- [海外或弱网环境取流为空] → 已在国内网络验证；接口返回空包时提示「当前网络暂不可用，请稍后重试」，并保留目录与搜索可用。
- [网页搜索结构改版] → 解析逻辑容错（缺字段跳过），整体失败时提示重试；后续可替换为 App 搜索接口。
- [弹幕接口未在提案阶段最终验证] → 实现时先做接口冒烟；失败则保留弹幕开关但提示暂不可用，不影响主线。
- [移除中转后失去兜底] → 本次不保留双源，但数据源实现独立、可整体替换；后续若需要多源，可在工厂层追加，不影响控制器。
- [搜索只剩单页] → 接受为产品差异，视图不显示「加载更多」，避免误导。
- [实际只剩 1080p / HEVC 一个可播档位] → 低端设备或网络较差时可能起播慢或解码失败；真机验证需覆盖至少一台中低端 Android，失败时按现有播放错误提示处理，不引入伪档位。
- [签名组合按接口区分] → 播放与弹幕对 `X-Argus`/`X-Ladon` 的要求不同，已分别用真机网络验证；修改签名装配时必须以接口为单位回归，不能统一加头。
- [签名实现属于互操作逻辑] → 在文件头注明协议来源与用途，避免被误当作业务代码扩散。

## 2026-10-21 实测补充

按参考实现完成设备注册、换号与 App 版签名后，在真机（黑龙江电信）与日本网络分别验证：

- `landpage`、`video_detail`、`video_model` 在“无签名 / 仅 Gorgon / App 版 Argus+Ladon”三种组合下均返回 HTTP 200 空包；
- 连续注册 15 个设备号换号重试，仍全部为空；
- 追加 `X-SS-DP`、`X-TT-Token`、Cookie、设备 ID 等 8 组请求头组合，仍全部为空；
- 唯一可用的是未签名的 `GET /reading/bookapi/bookmall/tab/v1/`（目录数据），以及 `hongguoduanju.com` 网页搜索；
- 网页播放页返回 `protectedPlayback: true`，不含 `video_player_info` 或媒体地址。

结论：当前源站对第三方客户端的签名接口整体拒绝，参考仓库的“注册+换号”在本环境不生效；继续直连取流需要抓到官方 App 的真实请求（或换用可用中转）。在确认前，播放链路保持不可用状态，不应假装已修复。

## Migration Plan

1. 新增数据源模块与工厂，控制器切工厂，保留旧客户端文件。
2. 单元测试 + 静态检查 + Android 真机验证（目录 → 详情 → 播放 → 切集 → 预热 → 缓存 → 历史）。
3. 验证通过后删除旧客户端与相关测试，并移除中转签名库、原生 `sign` 方法与 `signAvailable` 字段。
4. 发布后观察错误阶段分布；若播放解析失败率异常，先回滚该提交，再按阶段修复签名。

## 2026-10-21 第二次方案：官网 SSR + 新版 App 签名

> 本节取代上文「3. 签名与设备标识」「4. 媒体解析」「5. 目录、推荐与分页」中依赖旧
> `landpage` / `video_detail` / `video_model` 的部分；搜索、分享、分类枚举与 UI
> 结论继续有效。

### 12. 分层

- `hongguo_web_api.dart`：官网分类页、`/player/{sid}` 分集、搜索与分享校验。只读
  `_ROUTER_DATA` 和 `vid_list` 的 JSON 字面量，不执行页面脚本；HTML 上限 8 MB。
- `hongguo_signed_media.dart`：新版 App 签名请求、`fallback_api` 跟随、响应模型与
  清晰度选择；仅允许 `https` 与白名单域名（接口 `fqnovel.com/snssdk.com`，媒体
  `qznovelvod.com/fqnovelvod.com/douyinvod.com`），拒绝用户信息与非常规端口。
- `hongguo_media_codec.dart`：`X-Gorgon`、`X-Helios`、`X-Medusa`、`AesV3`、`xmxor`、
  `hashF13`/`md5SumV3`、`spade_a` 密钥派生与 `spade URL` 解密。纯函数 + 可注入随机源
  与时间，便于用 Node 参考实现做逐字节回归。
- `hongguo_shortplay_api.dart`：只做接口转换，目录/分集/搜索/分享委托 web，解析委托
  signed；不再持有设备注册与旧签名传输层。

### 13. 签名要点

- 每次请求随机合成 16 位 `iid` / `device_id`，不持久化、不采集真实设备身份。
- query 使用 Python 风格编码（保留 `*`，转义 `!'()`），字段顺序按对象字面量，禁止排序；
  `_rticket` 从当前毫秒开始最多抖动 32 次，直到 `branchOf(url, body, khronos) != 1`。
- 请求头同时携带 `X-Gorgon`、`X-Khronos`、`X-Ladon`、`X-Argus`、`X-Helios`、`X-Medusa`、
  `X-SS-STUB`、`X-SS-Req-Ticket` 等；`X-Medusa` 的 protobuf 字段、随机数消耗顺序与
  AES 变体必须与参考实现一致。
- 响应链：`POST multi_video_model/v1` → `data[vid].video_model.fallback_api` →
  `GET fallback_api` → `video_info.data.video_list`。存在 `key_seed` 时先用
  `decryptSpadeUrl` 解出明文 URL；`spade_a` 用 `deriveContentKey` 得到 32 位 hex CENC 密钥。
- 媒体请求不需要 `Referer`，带 `Referer` 反而可能 403；原生播放器继续只消费
  `url + keyHex`。

### 14. 清晰度选择

- 只接受 `h264/avc/avc1` 与 `hevc/h265/hvc1/hev1/bytevc1`，`bytevc1` 归一为 `hevc`。
- `auto`：编码优先级 H.264 → HEVC，同编码内按短边像素降序，因此全 HEVC 内容会选 1080p。
- `resolveQuality`：精确匹配 `definition`，未命中时报「本集暂无所选清晰度」，不静默降级。
- 返回的 `definitions` 为全部可用档位（降序），供设置面板切换。

### 15. 官网映射

- 分类：`recommend/live → real-drama`、`comic → comic-drama`、`ai → ai-drama`；
  分页 `?page=N`，`ShortplayCursor.offset` 直接承载页码，`totalPages` 决定是否还有下一页。
- 分集：`vid_list` 下标即零基集数；`accessible_episode_cnt` 只表示官网免费预览范围，
  签名取流不受限制，最后一集也可解析。
- 分享：提取 15–20 位候选 ID，最多 5 个，逐个 `GET /player/{sid}` 校验，成功即返回剧名。

### 16. 弹幕与旧实现

- `fetchDanmaku` 抛 `ShortplayApiException('弹幕暂不可用')`；`ShortplayFeatures.danmaku`
  为 `false` 时设置面板、移动端弹幕层与桌面端开关都不渲染，`_syncDanmaku` 只保留预热同步。
- 用户已保存的弹幕偏好不删除，接口恢复后可通过该常量重新启用。
- 设备注册/换号/旧签名不再被生产代码引用，验证完成后删除对应文件与测试，避免误用。

### 17. 验证结果

- Node 参考实现生成固定向量，Dart 单测逐字节比对：Python 风格 query、`X-Gorgon`、
  `X-Helios`、`X-Medusa`、`AesV3`、`xmxor`、`hashF13`（branch 0/1/2）、`spade_a` 派生、
  `spade URL` 解密、完整签名请求 URL 与 17 个请求头。
- 单测覆盖分类/分页、分集 457 集解析、分享校验、锁定集（末集）解析、1080p 选择、
  `key_seed` 解密、非白名单域名拒绝、弹幕拒绝与取消/错误路径。
- 弹幕入口隐藏后，原弹幕集成测试改为断言「不请求、不绘制、无开关」，表情层单测保留。
- 2026-10-21 真机（`BYWOTCHUT4FALRYX`）探针通过：推荐目录 → 86 集分集 → 末集（锁定集）
  解析为 `hevc/1080p` → 原生首帧 → 下一集预热 → 该集真实缓存完成并返回 `file://` 地址；
  `fetchDanmaku` 按预期返回「弹幕暂不可用」。探针命令：
  `fvm flutter test integration_test/hongguo_data_probe_test.dart -d BYWOTCHUT4FALRYX`。
- 测试构建临时加的 `applicationIdSuffix = ".debug"` 已还原，`android/app/build.gradle.kts`
  无 diff；并行桌面短剧文件未修改。

## 2026-11-01 播放协议更新

本节取代第 13 节中播放随机设备号与签名的规定：播放前通过红果注册接口创建匿名身份，进程内共享并限制失败重试；请求采用上游已注册设备的播放请求，支持直接 video_list 及旧 fallback。注册不持久化、不采集真实设备标识；取消与释放保持现有链路。保留白名单和媒体解密，失败显示中文错误；验证实际取流及原生首帧，不能以模拟响应代替真机。
