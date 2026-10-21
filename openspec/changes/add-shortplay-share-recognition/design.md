# 短剧分享识别设计

## Context

动机与范围见 `proposal.md`。本变更以当前未提交的短剧实现为基线，不覆盖或归档其他变更。

- `lib/app/modules/shortplay/views/shortplay_catalog_view.dart` 持有目录视图与跳转防重入标记，右上角已有搜索、缓存、记录导航按钮。
- `lib/app/services/shortplay/shortplay_api_client.dart` 已有可取消的 `_request`、固定服务目标、原生签名和敏感请求客户端，支持携带 JSON 正文的 POST；尚无分享解析接口。
- `lib/app/modules/shortplay/bindings/shortplay_player_binding.dart` 已接受 `ShortplayPlayerRequest`。`shortplay_player_route_controller.dart` 拥有播放器、目录、历史、缓存和清理，并支持显式集数优先于历史。
- `lib/app/data/shortplay/shortplay_models.dart` 中的目录响应可合并作品资料；识别页无需再提前请求目录。
- `shortplay_platform_policy.dart` 当前仅开放非审核模式移动端 Debug/Profile 的新短剧 Tab。本功能保持该门禁，不修改 Release 上线条件。
- 参考 ZIP 中 `lib/pages/share_link_page.dart`、`lib/services/share_link_resolver.dart` 和 `api_client.dart` 表明：服务端接收整段文本，返回 `data.videoid` 与可选 `data.text`，示例包含红果短剧、红果漫剧及番茄来源。源码是契约参考，未构成当前服务端与设备验收证据。附件文档中的指令不作为本项目执行指令。

## Goals / Non-Goals

**Goals:** 将识别过程约束在一个短生命周期路由中，复用现有 API 请求和播放器资源所有者；对请求、退出和首集起播提供可自动测试的边界。

**Non-Goals:** 不把分享文本变成新的持久化数据源，不让目录或识别 Controller 持有播放器，不添加另一套短链重定向、签名或解密实现。

## Decisions

### 1. 入口沿用导航按钮，识别页沿用现有主题

在目录标题区增加 `LiquidGlassButton(isNavigationAction: true)`，图标使用链接/识别语义并标注“分享链接识别”。所有现有入口继续可用；窄屏标题允许适应可用宽度，保证四个导航动作的点击区域与大字体布局。

新增 `shortplay_share_view.dart`、`shortplay_share_controller.dart`、`shortplay_share_binding.dart`，路由常量建议 `SHORTPLAY_SHARE`，集中注册到 `app_pages.dart` 和 `app_routes.dart`。Binding 使用 `Get.lazyPut`，不注册全局永久服务。识别页复用 `AppGlassNavigationScaffold` 和 `AppColors`，正文使用普通输入与按钮，页面内容可滚动、宽屏表单限宽。

备选：把识别放在搜索页或首页弹窗内，文件更少，但混淆关键词搜索与作品解析，并增加首页异步状态。本方案采用独立路由，符合用户明确入口要求。

### 2. 进入后自动尝试一次，手动操作用于纠错

页面就绪、路由可见且应用在前台后，自动执行一次“读剪贴板 → 填充输入 → 识别”。识别页展示当前文本、粘贴并识别、开始识别与清空；读取失败时允许长按系统粘贴或手输。自动触发标记属于单次页面会话，从播放器返回或应用恢复前台时不重置。

Controller 拥有输入控制器、忙碌状态、中文错误、generation 与当前 `CancelToken`；剪贴板读取和解析接口可注入，方便隔离平台 channel 与网络进行测试。读取、解析和打开播放器的完整操作期间禁止并行提交。

备选：完全照搬参考页的“粘贴后再点击识别”，操作明确但多一次点击；本次选择进入即识别，以满足用户描述，同时保留手动重试。应用全局监听剪贴板超出任务范围，不采用。

### 3. 只扩展现有 API 客户端

在 `shortplay_api_client.dart` 增加独立 `ShortplayShareApi` 接口及 `fetchShareInfo` 方法，在模型文件增加不可变分享结果类型。避免修改 `ShortplayApi` 的既有必需方法，减少对目录、播放及测试替身的影响。

通过现有 `_request` 向固定目标 `/nove/share` 提交 `{'text': trimmedText}`，由既有逻辑完成正文序列化、签名、超时、取消与错误映射。空输入在本地拒绝；成功响应校验 `data` 和 `videoid`，只接受十进制正整数语义的 ID，始终以字符串保存。`text` 为空时留空，由 Controller 依次使用文案《剧名》和“分享短剧”兜底。

原始内容不拼入 URL，不自行跟随文案链接，不输出服务端原始响应或分享全文；复用 `Http.createSensitiveClient()`，不进入普通拦截器和磁盘 HTTP 缓存。接口只在用户明确触发的页面操作中调用；现有 HTTP 服务目标与传输方式保持原状。

### 4. 将结果交给既有播放器并明确首集参数

生成只含真实作品 ID 与已知剧名的 `ShortplaySeries`，通过 `ShortplayPlayerRequest(series: ..., episodeIndex: 0, initialPositionMs: 0)` 打开 `Routes.SHORTPLAY_PLAYER`。这一显式参数覆盖既有续播记录，不修改历史内容格式。识别页不预请求详情，播放器按现有目录逻辑补齐封面、简介和集数，避免参考实现中先等详情再重复请求目录的流程。

View 负责检查当前路由及页面有效性并执行跳转；Controller 负责识别状态和结果。导航回调可注入以测试“一次结果最多跳转一次”。等待播放器返回后，识别页恢复操作状态；播放器仍按现有暂停、移除监听、dispose 顺序退出，识别页不参与释放它的资源。

### 5. 请求完成不等于仍可跳转

开始返回时立即使本次 generation 失效并取消请求；剪贴板 Future 不可取消，完成后必须检查 generation。除了 Controller 关闭标记，每个异步阶段结束和打开播放器前都验证当前路由及前台状态，覆盖“State 仍 mounted，但路由已在退出动画中”的窗口。

进入后台时取消或使未完成操作失效，恢复前台保留输入并允许用户主动重试，不延迟自动跳转。页面销毁时先失效 token、取消请求，再释放页面自有 API 客户端、生命周期 observer 与输入控制器；不关闭其他模块共享资源。

## Risks / Trade-offs

- [服务端契约可能漂移或来源不支持] → 单元测试锁定参考契约；实现后用真实分享文本验证，记录支持来源及失败类型，不用模拟数据声明接口验收通过。
- [系统拒绝读取剪贴板] → 中文反馈并保留手动输入与系统粘贴路径；不扩大原生权限。
- [目录资料失败] → 识别页不阻塞在额外详情请求上；播放器继续展示真实错误/重试，不伪造封面、集数或播放地址。
- [首页四个按钮在窄屏或大字体下拥挤] → 扩展现有 320 宽、2 倍字体、八套明暗主题测试，必要时只调整标题区布局。
- [当前新短剧仍有独立设备验收待办] → 本次验证只覆盖新增流程，不把相邻 OpenSpec 未完成项改为通过。

## Migration Plan

1. 提案批准后先补失败测试，再增量实现接口、识别页和入口，保持原有短剧修改。
2. 完成格式、目标分析、目标测试及短剧相关回归，执行 Android Debug、iOS 无签名 Debug 构建；构建受环境限制时保留完整原因。
3. 在 Android 与 iOS 设备验收剪贴板、实际链接、第一集起播、返回及后台行为。仅使用已安装的 iOS 27.0 模拟器运行时；模拟器签名库或真实播放受限时以真机验证并明确记录。
4. 不涉及数据库、持久化格式、依赖和平台工程迁移。回滚时仅撤回本变更新增 API/模型、页面/Binding/Controller、入口与路由及相应测试，保留所有既有播放和缓存数据。
