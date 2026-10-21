## 1. Database
- [x] 1.1 在 Supabase `resource` 表增加可空字段 `danmaku_api_url text`。
- [x] 1.2 如自定义源需要弹幕配置，在 `custom_vod_resource` 表也增加 `danmaku_api_url text`。
- [x] 1.3 约定字段值保存为完整前缀 URL，例如 `https://api.example.com/api/?key=xxx&dm&url=`，播放器只负责追加编码后的播放源地址。

## 2. Data Flow
- [x] 2.1 给 `VideoSourceEntity` 增加 `danmakuApiUrl` 字段，并兼容读取 `danmaku_api_url`。
- [x] 2.2 给 `MovieDetailEntity` 增加 `danmakuApiUrl` 字段，用于播放器拿到当前源配置。
- [x] 2.3 搜索、收藏恢复、多源聚合和源切换时，把 `source.danmakuApiUrl` 写入对应 `MovieDetailEntity`。
- [x] 2.4 收藏 payload 中保存并恢复 `danmakuApiUrl`，避免从收藏进入详情时丢失配置。

## 3. Player
- [x] 3.1 移除播放器内写死的弹幕 key/base url，改为使用 `movieEntity.danmakuApiUrl`。
- [x] 3.2 新增构造弹幕请求 URL 的小函数，支持字段值以 `url=` 结尾或已有查询参数结尾的常见格式。
- [x] 3.3 未配置弹幕解析地址时，播放器不发起弹幕请求，并隐藏无效弹幕入口或保持无数据状态。
- [x] 3.4 弹幕缓存键加入弹幕解析地址，避免不同接口返回内容互相污染。

## 4. Validation
- [x] 4.1 运行 `fvm flutter analyze`。
- [x] 4.2 增加或更新模型/播放器相关测试，覆盖字段反序列化和弹幕请求 URL 构造。
