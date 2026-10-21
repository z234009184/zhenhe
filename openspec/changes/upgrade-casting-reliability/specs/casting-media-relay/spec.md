## ADDED Requirements

### Requirement: 直连优先与代理重试
系统 SHALL 优先投送原始媒体 URL，并仅在媒体需要请求头、重定向、HLS 重写或接收端未真实起播时启动局域网代理重试一次。

#### Scenario: 公开媒体可直接播放
- **WHEN** 接收端可以直接访问原始媒体并进入 PLAYING
- **THEN** 系统不得启动本地代理

#### Scenario: 带请求头媒体直连失败
- **WHEN** 原始媒体依赖请求头且接收端未起播
- **THEN** 系统启动代理、转发必要请求头并使用代理 URL 重试一次

### Requirement: 渐进式媒体代理
代理 SHALL 支持 HEAD、GET、Range 请求以及正确的 200/206、Content-Length 和 Content-Range 响应。

#### Scenario: 电视请求部分 MP4
- **WHEN** 接收端发送有效单区间 Range 请求
- **THEN** 代理返回 206 和与上游内容一致的范围元数据

### Requirement: HLS 重写
代理 SHALL 重写 HLS 主从播放列表中的相对媒体地址和 URI 属性，并保留查询参数、密钥、Map、字幕/音轨、I-Frame 与直播刷新语义。

#### Scenario: 主从播放列表
- **WHEN** 主播放列表引用相对路径的子播放列表和音轨
- **THEN** 返回内容中的相关 URI 均指向带会话令牌的本地代理地址

#### Scenario: 加密直播列表
- **WHEN** 直播列表包含 EXT-X-KEY、EXT-X-MAP 和带查询参数的分片
- **THEN** 代理正确转发这些资源且刷新列表时不复用过期正文

### Requirement: 代理访问安全
代理 SHALL 绑定局域网地址和随机端口，为每次会话生成不可预测令牌，并拒绝无效令牌及非目标接收端访问。

#### Scenario: 无效令牌访问
- **WHEN** 请求没有当前会话令牌或令牌错误
- **THEN** 代理拒绝请求且不访问上游媒体

### Requirement: 后台生命周期
Android SHALL 仅在用户主动投屏且代理活动时通过 dataSync 前台服务维持代理，并提供停止操作；iOS DLNA 代理只保证前台运行。

#### Scenario: Android 代理进入后台
- **WHEN** 活动代理会话进入后台
- **THEN** 系统显示持续通知并允许用户从通知停止投屏

#### Scenario: 会话结束
- **WHEN** 投屏停止、失败、网络丢失或超时
- **THEN** 系统关闭代理并停止对应前台服务

### Requirement: 无转码和无永久媒体副本
代理 MUST NOT 转码或永久保存完整媒体文件。

#### Scenario: 接收端不支持媒体编码
- **WHEN** 代理已正确转发但接收端报告不支持编码
- **THEN** 系统返回可诊断失败，不得尝试本地转码
