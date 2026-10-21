## ADDED Requirements

### Requirement: 后台配置短剧源和解析器
系统 SHALL 从 Supabase 读取启用的 MacCMS V10 源及其解析器配置，并兼容旧 `base_url/need_parse/parse_url` 字段。

#### Scenario: 读取新配置
- **WHEN** 后台存在启用且字段完整的源和解析器
- **THEN** 客户端按优先级建立运行时配置且不需要发版修改请求地址

#### Scenario: 回退旧配置
- **WHEN** 源记录尚未填充新字段但存在旧字段
- **THEN** 客户端 SHALL 转换旧字段并继续加载短剧

### Requirement: 分阶段加载目录和播放详情
系统 SHALL 将推荐目录、详情和播放解析分离，并在需要时取消过期请求。

#### Scenario: 推荐首屏
- **WHEN** 用户进入推荐页
- **THEN** 系统先获取轻列表，再批量补齐当前项和后两项详情，且只创建当前播放器

#### Scenario: 快速滑动
- **WHEN** 用户在详情或解析完成前切换到另一部短剧
- **THEN** 旧请求 SHALL 被取消或因 generation 失效，且不得启动旧视频

### Requirement: 配置化解析播放令牌
系统 SHALL 根据解析器请求位置、成功码路径和结果路径解析当前集，并且不得持久化解析结果。

#### Scenario: YYNB 解析成功
- **WHEN** 解析接口返回配置允许的成功码和非空 URL
- **THEN** 系统使用该 URL 初始化播放器，并只在当前播放会话内持有它

#### Scenario: 解析响应异常
- **WHEN** 成功码、结果路径或 URL scheme 不符合配置
- **THEN** 系统显示可重试错误且不得把原始令牌当作视频地址播放

### Requirement: 主源自动容灾
系统 SHALL 在主源连续失败达到阈值后冷却该源并使用下一优先级源，且不得无差别聚合多个源。

#### Scenario: 目录请求容灾
- **WHEN** 主源列表或详情连续失败达到阈值
- **THEN** 当前会话切换到可用备用源并重新加载目录

#### Scenario: 播放容灾无法精确匹配
- **WHEN** 当前解析失败且备用源找不到同名、同剧集位置的内容
- **THEN** 系统保留错误状态并允许重试，不播放模糊匹配结果

### Requirement: 短剧网络日志脱敏
系统 SHALL 避免输出配置 key、播放令牌、解析响应体和真实媒体 URL。

#### Scenario: Debug 请求失败
- **WHEN** CMS 或解析请求在 Debug 模式失败
- **THEN** 日志仅包含阶段、源 code、状态码、耗时和错误类型
