# 实现设计

## Context

动机与范围见 `proposal.md`。已只读核对：

- 普通影视链路为 `Routes.VIDEO_DETAIL` → `VideoDetailBinding` → `VideoDetailController` → `PlayerController` → 当前注册的视频后端；详情 Controller 管理影片与观看记录，播放器持有原生实例和播放 generation。
- `PlayerController.didChangeAppLifecycleState()` 在 hidden/paused 记录恢复意图并暂停；开启移动端定时器或 PiP active 时保留后台播放。前台原策略可自动恢复，卡片不改变这项既有行为。
- `historyPosition`/`historyDuration` 已转换为原片时间轴；HLS 过滤后的播放器 position 不能直接作为冷启动断点。
- `HistoryService` 按身份分区、以豆瓣 ID/名称年份/源身份确定内容键；现有保存 API 为 void，底层 GetStorage 写入未向调用方暴露等待和历史变更信号。
- 已实现的 `ShortplayResumeCardService` 拥有原生桥和串行队列，但强依赖 ShortplayLibraryService。不能再注册第二个服务竞争同一 MethodChannel handler 或系统活动。
- iOS/Android 现有载荷只含 episodeNumber，视图固定显示第 N 集；普通影视需增加兼容副标题。现有 iOS 图标资源已修为 20pt 1x/2x/3x，需原样保留。
- `CastService.hasActiveSession` 能识别 DLNA；系统 AirPlay 由原生系统播放器管理，当前 Dart 链路未暴露同等可靠的外放路由状态。方案要求增加只读路由检测以排除 AirPlay，不扩展投屏控制功能。
- 工作区包含整套尚未提交的短剧卡片实现和其他活动变更；本轮以其现状为基础，不重置、重打包正式版本或补记其他任务完成。

## Goals / Non-Goals

**Goals:** 将系统卡片编排统一，把内容记录和恢复交给各自领域适配器；普通影视的播放资源、详情和历史继续由现有所有者管理。

**Non-Goals:** 不新增第二套媒体服务，不改变投屏/定时/画中画逻辑，不在普通影视页面偷偷切全局播放器后端，不增加远程推送、云端表或平台权限，不拓展旧短剧、直播与桌面。

## Decisions

### 1. 单一共享编排器与内容适配器

在 `lib/app/services/` 增加通用续播卡片编排，抽出已有短剧的原生桥、串行发布/点击队列、过期与 generation 防护。两类内容通过明确的 kind 和适配器提供身份、有效记录、展示快照、校验及恢复操作；短剧保留现有 ShortplayWatchSession 和离线恢复语义。

启动只注册一个原生桥和一个编排器。普通影视 Binding 注入适配器，PlayerController 在真实有效初始化/进度后准备、常规后台暂停并落盘后 show。短剧现有调用迁入同一编排器；不得让两个服务分别 prepare/dismiss 同一活动。

备选是新增独立普通影视服务直接复用原生桥，改动表面更小，但会覆盖通道点击处理器、互相清卡片，故不采用。原生类/URL/频道名称仍保留历史标识，避免无关签名、通知设置和链接迁移。

### 2. 展示协议兼容

为原生 payload 和 Activity ContentState 增加可空的副标题字段，包含真实剧集名称及已看进度；缺失时按原 episodeNumber 回退，确保旧短剧载荷和系统已存在的 Activity 状态仍可解码。副标题做长度/类型校验，不包含播放地址。iOS 全部岛样式和 Android 两套布局统一取展示字段。

沿用现有 Widget target、App Group、URL scheme、不透明 token、Android 通知 ID/频道及权限决定 key；频道显示名称/用途说明泛化为影视与短剧。保留已拒绝权限的结果，不重复请求。不会新增 App Group、修改证书团队、Bundle ID 或最低系统版本。

### 3. 本地索引与历史真源

增加独立版本化单条通用索引，包含 kind、随机 token、当前身份分区、内容键、记录修订与过期时间；短剧额外的离线模式信息保持原语义。索引不含影片 JSON、URL 或解密参数。

普通影视在 HistoryService 增加可 await 的本地快照保存/读取校验和变更信号；保留现有 void 调用兼容。写入按当前身份捕获与串行队列完成，已有保存/删除/清空/云端合并统一发出 revision，防止索引校验绕过删除和切号。新卡片等待本地历史及索引写入成功后才发布；云端上报仍走原逻辑，不作为卡片成功前提。

启动优先读取通用索引。首次采用新协议时仅对当前身份、仍有效的短剧 v1 索引做一次校验迁移；迁移完成后持久标记已接管，不因通用索引后来清空而重新读取旧 v1。任何新目标、显式失效和删除均使旧迁移资格失效。写盘失败或不认识的 schema 安全清理入口，保留历史。

### 4. 播放模式与媒体互斥

以单独可测试的准入策略判断：移动端、有效普通影视记录、常规后台暂停、无 PiP starting/active/stopping、未处于定时后台播放、无 DLNA 会话且无系统 AirPlay。准备期可预建 iOS Activity，但进入排除模式时立即清理，不能等退后台后才阻止 request。

AirPlay 通过现有原生桥增加只读路由状态查询/变更事件，不接管 AVPlayer；状态未知时保守不发普通影视卡片。沿用当前投屏及后台行为，不为卡片修正相邻投屏问题。PiP 状态、定时器和 cast 状态变化都使旧卡片 generation 失效。

扩展现有 VideoSystemControlPolicy，让普通影视仅在常规后台续播阶段隐藏重复媒体通知并拒绝系统后台 Play；PiP/定时后台模式保留既有控制。媒体 owner 继续由 MediaPlaybackCoordinator 持有。其他媒体抢占使卡片失效，不能通过隐藏通知释放互斥权而重叠播放。

### 5. 受控恢复与清理

热恢复比较 kind、当前内容键、源身份、episode 与 playback generation；确属同一有效会话才复用。若已切源或当前会话不同，重新读取最新本地记录并等待旧资源清理后进入 `Routes.VIDEO_DETAIL`，不跳回旧片源。冷恢复等待 ROOT/VIDEO_DETAIL 导航可用并服从 LOGIN/APP_LOCK 门禁；标准路由参数仍为 MovieDetailEntity，集数由既有裁剪规则处理。

普通影视页面销毁现为同步触发异步 dispose，需提供可等待的离开/释放入口，复用原 pause → 移除 listener → dispose 次序、PiP lease 和 HLS 清理流程。异步导航前后复核 token/身份/新选择；消费队列与发布队列继续分离，防止 detach/close 死锁。

有效快照始终使用原片时间轴的历史字段。后台暂停和进度保存使用同一 generation 校验，hidden/paused 不重复处理；inactive 不 show。前台结束上一活动并保留最多上轮一次合法迟到点击资格；账号/历史/页面关闭等显式失效优先，不能被重入恢复覆盖。

## Risks / Trade-offs

- [共享抽取回归已验证短剧] → 保留原用例、迟到 Scene 点击及快速前后台回归；先抽公共核心再接普通适配器，两个阶段分别验证。
- [历史写盘和切号重入] → 记录身份/内容 revision，所有写/删经过可等待队列，写失败不发卡片；不得用清空用户历史解决迁移。
- [PiP 或投屏切换瞬间发出暂停卡片] → 前台准备和后台 show 均复核模式，监听模式变化及时 invalidate；真机专项验证。
- [系统 AirPlay 未连接或测试设备不足] → 验证原生只读检测与未知态保守降级，真实 AirPlay 接收端验证缺口单独记录，不能声称实机通过。
- [普通详情导航重入重复声音] → 等待旧资源释放并在 await 后复核请求代次；测试新选择、返回和权限弹框交错。
- [系统限制] → 沿用 8 小时索引、活动寿命与通知隐私限制，不承诺强制结束/重启后卡片仍存在。

## Migration Plan

1. 方案批准后先补共享单卡片、普通影视历史落盘和模式策略测试，再做最小实现。
2. 接入兼容载荷与索引迁移；旧历史、云端格式、缓存和正式短剧入口保持原样。
3. 验证相关 Flutter/原生测试、静态检查、Android Debug 和 iOS 签名 Profile 构建，直接覆盖安装至 iPhone 17，保留数据；不使用模拟器和正式发布脚本。
4. 回滚时先停止普通影视卡片并清理通用系统入口，移除普通适配器；保留短剧通路及全部真实历史/缓存，索引可单独清除，不降级或覆盖已有历史格式。
