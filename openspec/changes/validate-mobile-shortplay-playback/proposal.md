# Proposal

## Why

用户希望在 Android/iOS 底部导航新增独立的“短剧”Tab，接入 shortplay；首页原有短剧分类及其独立页面继续保留，两套功能分开。先验证新 Tab 的真实播放、切集、切走释放和重新进入，再推进预加载与完整功能。

## What Changes

- 首页“纪录片后的短剧分类 → 原独立短剧页面”在所有现有平台保持不变，旧路由、历史、追剧和源配置继续使用原链路。
- Android/iOS 新增独立 shortplay Tab，普通模式顺序为首页、电视、短剧、我的；平板宽屏导航展示同一组入口。macOS、Windows、Linux 仅不添加这个新 Tab，不隐藏首页旧短剧、不拦截旧路由。既有审核模式导航保持不变。
- 将上游 Android/iOS 原生库与桥接封装为本地 Flutter 插件，先验证库加载、真实目录和单集播放，再验证切集、Tab 切走/切回、根页面关闭、后台及媒体协调。
- 最小验证期间，仅显式开启的非 Release 移动端构建显示新 Tab。新模块使用独立 Binding、Controller、Service 和原生播放器，不复用或替换 SHORT_VIDEO / SHORT_DRAMA_EPISODE；首页旧短剧在验证构建中也保持原样。
- 每完成一个编号步骤，完成自动检查后停止，交由用户人工测试；未获该步“通过、继续”确认不得进入下一步。修复失败项后重新验收同一步。
- 本变更不实现双/三播放器预加载，不删除或替换首页现有短剧功能，不新增下载/弹幕/PiP/投屏，不修改 Supabase schema、账号体系、全局播放器偏好或平台签名配置。
- 旧历史、追剧、源配置与播放器实现保留；最小验证会话不写入业务历史/追剧或云端。后续若接入历史和追剧，单独设计带来源隔离的数据协议，不把两套短剧合并为同一内容身份。

## Capabilities

### New Capabilities

- `mobile-shortplay-validation`：移动端独立 Tab 验证入口、真实数据与单播放器播放、并发与资源生命周期、逐步人工验收和回滚。

### Modified Capabilities

无已发布主规范可修改（`openspec list --specs` 返回空）。旧活动变更 `upgrade-short-drama-experience` 属于首页现有短剧，本次不修改其内容或路由。新 shortplay 是并行模块，不能把旧文档里的底部 Tab 当成复用旧 Controller 的依据。

## Impact

- 导航/模块：RootController、RootView、RootBinding、宽屏导航及新增 `lib/app/modules/shortplay/`。首页分类、旧短剧两个路由、旧历史/继续观看/统计跳转均不修改。
- 播放器：新增独立原生适配器，复用现有媒体协调和常亮服务；不改 `AppSession.switchPlayer()`、普通影视/直播/PiP 后端。
- 依赖/平台工程：本地插件、Android ARM64 `.so`、iOS XCFramework、Media3/OkHttp 依赖解析和 CocoaPods 回退。保持 Flutter 3.44.9 及现有 SPM 设置。
- 外部接口：沿用固定上游版本公开调用流程；请求、签名、解密参数仅在内存中使用，日志不含播放地址、签名或密钥。
- 持久化/Supabase：不新增存储和数据库迁移，不覆盖或清空用户数据。
- 前置风险：核心库源码不可得；Android 解密库 4 KB ELF 对齐；库分发许可与长期维护来源未确认。结果必须区分“开发设备验证通过”与“具备分发条件”。
