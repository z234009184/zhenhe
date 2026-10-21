## ADDED Requirements
### Requirement: Source-level Danmaku API Configuration
播放器 SHALL 使用当前影视源配置的弹幕解析地址加载弹幕，而不是使用应用内硬编码的固定弹幕接口。

#### Scenario: 当前源配置了弹幕解析地址
- **GIVEN** 当前播放的影视源包含 `danmaku_api_url`
- **AND** 当前剧集播放源地址非空
- **WHEN** 播放器加载弹幕
- **THEN** 播放器 SHALL 使用该源的 `danmaku_api_url` 拼接编码后的播放源地址发起弹幕请求
- **AND** 弹幕数据 SHALL 按现有弹幕解析规则显示

#### Scenario: 当前源未配置弹幕解析地址
- **GIVEN** 当前播放的影视源未包含 `danmaku_api_url`
- **WHEN** 播放器尝试加载弹幕
- **THEN** 播放器 SHALL 不请求硬编码弹幕接口
- **AND** 播放器 SHALL 将弹幕数据状态置为空

### Requirement: Danmaku API Field Propagation
应用 SHALL 在资源拉取、搜索结果、影视详情、多源切换和收藏恢复流程中保留当前影视源的弹幕解析地址。

#### Scenario: 从搜索结果进入播放页
- **GIVEN** Supabase 资源表返回某影视源的 `danmaku_api_url`
- **WHEN** 用户通过该源搜索到影片并进入详情播放
- **THEN** 影片详情实体 SHALL 携带该源的弹幕解析地址
- **AND** 播放器 SHALL 可读取该配置加载弹幕

#### Scenario: 从收藏进入播放页
- **GIVEN** 收藏记录保存了源级弹幕解析地址
- **WHEN** 用户从收藏恢复影片并播放
- **THEN** 播放器 SHALL 使用收藏中当前源对应的弹幕解析地址

### Requirement: Danmaku Cache Isolation By API
弹幕缓存 SHALL 同时按播放源地址和弹幕解析地址区分，避免不同解析接口之间复用错误数据。

#### Scenario: 同一播放地址使用不同弹幕接口
- **GIVEN** 两个影视源拥有相同剧集播放地址
- **AND** 两个影视源配置了不同的 `danmaku_api_url`
- **WHEN** 用户分别播放这两个源
- **THEN** 应用 SHALL 为两个弹幕接口保存不同缓存
- **AND** 播放器 SHALL 不复用另一个接口的弹幕结果
