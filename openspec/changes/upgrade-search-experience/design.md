## Context

搜索状态目前由 `lib/app/modules/search/controllers/search_controller.dart` 持有，页面位于 `lib/app/modules/search/views/search_view.dart`，所有请求经 `lib/app/utils/network/http_manager.dart` 的共享 Dio 和 Hive 缓存拦截器发送。即使请求使用 `CachePolicy.noCache`，响应阶段仍会删除 Hive 中的同键记录；`lib/app/utils/cache_util.dart` 又会直接删除仍被 Store 使用的 `danboCache` 目录，这与部分 Android 用户“清缓存后恢复”的现场现象有关，但不能证明旧响应缓存是唯一根因。

搜索还会在每个源返回时全量排序和全量合并，现有 1500 行页面包含持续光晕与嵌套 item 动画，在多源持续回写时会扩大重建成本。影视源由 `AppSession` 异步加载，搜索控制器使用固定轮询等待，可能把“尚未加载”误判为“没有启用源”。

## Goals / Non-Goals

**Goals:**

- 让搜索请求不访问磁盘 HTTP 缓存，并让缓存清理通过当前 Store 安全串行执行。
- 保持最多四路并发、首批结果即时展示和旧会话失效，同时增强坏数据、超时和部分失败处理。
- 通过统一资源就绪 Future 替代固定延时轮询。
- 提供明暗模式一致、手机/平板/桌面自适应且重建范围更小的搜索 UI。
- 增加不记录关键词、URL 或响应正文的阶段耗时日志。

**Non-Goals:**

- 不修改 Supabase schema、资源源接口、历史存储格式、详情页参数或播放器。
- 不增加新的第三方依赖，不改变全局主题结构或平台最低版本。
- 不保证所有第三方资源源始终可用，只保证局部失败不会破坏其他结果。

## Decisions

1. **以复用的 `MemCacheStore` 隔离搜索请求。** `Http` 提供 uncached Options，将 `CachePolicy.noCache` 的 Store 覆盖为内存 Store；这样保留 Dio 拦截器链和请求行为，又不会在响应阶段访问 Hive。备选的第二套 Dio 会重复 TLS、错误拦截和日志配置，未采用。
2. **通过 Store API 清理持久缓存。** `Http.clearPersistentCache()` 调用 `cacheStore.clean()`；`http_cache_hive_store 5.1.1` 已在 Store 内串行读写。清理失败向上抛出，`CacheUtil` 聚合失败并禁止显示假成功。直接删除活动目录不再使用。
3. **由 `AppSession.ensureVideoSourcesReady()` 统一资源就绪。** 已有源立即返回；没有源时复用同一个进行中的 `refreshResources(force: true)` Future，完成后返回副本。控制器不再轮询或增加固定延时。
4. **继续由 `SearchXController` 持有页面会话。** 每次搜索生成 session id 和独立 CancelToken；换词、清空、关闭时先使 session 失效再取消请求。每个源返回一个批次，控制器按帧合并待发布结果并保持单一可写状态。
5. **失败源可定向重试。** 控制器保存本轮失败源，只重试这些源；已有成功结果保留。全部失败进入错误态，部分失败保持成功结果并显示摘要。
6. **响应式内容优先布局。** 搜索栏吸顶，内容限制最大宽度；宽度小于 700px 单列、700–1099px 双列、1100px 以上三列。移除持续 CustomPainter 光晕和每次 Rx 更新都会重播的 item 动画。

## Risks / Trade-offs

- [内存型 no-cache Store 仍经过缓存拦截器] → Store 只存在当前进程内且每次响应删除同键，不依赖磁盘状态，并在 `Http.dispose()` 释放。
- [资源刷新可能与启动刷新并发] → `AppSession` 复用同一个 Future，完成或失败后清空引用。
- [批量发布可能增加几十毫秒结果延迟] → 使用下一帧调度而非固定延时，避免可感知等待并减少重复合并。
- [第三方源返回结构不一致] → 单项解析隔离，保留 `list` 与 `data.list` 两种结构，记录跳过数量但不记录内容。
- [大屏网格卡片信息不足] → 保留海报、片名、有效元数据、源数量和详情入口，未知字段不显示占位标签。

## Migration Plan

1. 先增加网络层 uncached 与安全清理接口，并保持旧缓存目录可直接继续读取。
2. 增加资源就绪协调与搜索状态测试，再替换控制器轮询和磁盘 no-cache 配置。
3. 替换搜索页面组件并补充 Widget 测试。
4. 完成 Android、iOS、macOS 构建和 Android 真机缓存/弱网回归。
5. 若需要回滚，可恢复旧搜索视图和控制器请求选项；搜索历史与资源启用数据没有迁移，无需回滚用户数据。

## Open Questions

无。视觉、布局、触发时机和兼容边界已由批准计划确定。
