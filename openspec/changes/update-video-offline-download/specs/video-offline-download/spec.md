## ADDED Requirements
### Requirement: Offline HLS Package
系统 SHALL 将每个 M3U8 影视下载保存为独立的离线 HLS 包，包内 MUST 包含本地播放列表、切片目录和元数据清单。

#### Scenario: 下载普通 M3U8 剧集
- **WHEN** 用户下载一个普通 TS 切片格式的 M3U8 剧集
- **THEN** 系统创建稳定任务目录并保存 `manifest.json`、`index.m3u8` 和全部切片文件
- **AND** 本地 `index.m3u8` 使用相对路径引用包内切片

#### Scenario: 任务目录稳定
- **WHEN** 应用重启后重新加载同一个下载任务
- **THEN** 系统 MUST 使用相同的稳定目录 ID 定位离线包
- **AND** 系统 MUST NOT 依赖 Dart `hashCode` 作为持久化目录名

### Requirement: Download Completion Integrity
系统 SHALL 只在离线包完整且可验证时将影视下载任务标记为完成。

#### Scenario: 全部切片成功
- **WHEN** M3U8 播放列表中的全部切片均已下载且文件有效
- **AND** 本地 `index.m3u8` 和 `manifest.json` 均已写入
- **THEN** 系统将任务标记为已完成

#### Scenario: 部分切片失败
- **WHEN** 任一必需切片下载失败、缺失或文件大小为 0
- **THEN** 系统 MUST NOT 将任务标记为已完成
- **AND** 系统保留可恢复的下载状态或标记为失败并展示友好错误

#### Scenario: 播放列表缺失
- **WHEN** 本地切片数量完整但 `index.m3u8` 缺失
- **THEN** 系统 MUST 重新生成播放列表或将任务标记为需修复
- **AND** 系统 MUST NOT 直接显示为已完成

### Requirement: Resumable And Queued Downloads
系统 SHALL 正确处理暂停、恢复、失败重试、备用源切换和下载队列并发计数。

#### Scenario: 下载失败后重试
- **WHEN** 活跃下载任务失败且仍有重试次数
- **THEN** 系统释放该次活跃下载占用的并发计数
- **AND** 系统将任务状态更新为可重试状态后重新开始下载

#### Scenario: 切换备用源
- **WHEN** 当前源达到重试上限且存在备用源
- **THEN** 系统切换到下一个备用源并重置重试次数
- **AND** 系统 MUST 保持队列并发计数正确，不阻塞后续任务

### Requirement: Local Playback For Offline Downloads
系统 SHALL 在播放已完成下载的视频时优先使用本地离线包，并通过统一的本地 HTTP 服务暴露播放地址。

#### Scenario: 播放已完成 M3U8 下载
- **WHEN** 用户播放一个已完成的 M3U8 下载任务
- **THEN** 系统启动或复用本地 HTTP 服务
- **AND** 播放器使用本地 HTTP 地址加载该任务的 `index.m3u8`

#### Scenario: 本地文件缺失
- **WHEN** 用户播放已记录为完成但文件校验失败的下载任务
- **THEN** 系统停止使用本地文件
- **AND** 系统提示文件已被移动或删除，并更新任务状态

### Requirement: Download Path Management
系统 SHALL 提供跨平台合规的影视下载路径管理能力。

#### Scenario: 桌面端选择下载目录
- **WHEN** 桌面端用户选择影视下载目录
- **THEN** 系统持久化该目录作为后续影视下载根目录
- **AND** 下载前系统检查目录是否存在且可写，不可用时提示重新选择

#### Scenario: 移动端默认目录
- **WHEN** 移动端用户未选择目录时开始影视下载
- **THEN** 系统使用应用文档目录下的 `DBVideo` 目录保存离线包
- **AND** iOS 构建 MUST 支持用户在文件 App 中查看应用文档目录内容

#### Scenario: Android 存储权限
- **WHEN** Android 用户下载影视内容到默认应用目录
- **THEN** 系统 SHOULD NOT 请求管理所有文件权限
- **AND** 用户需要分享源文件时通过导出或分享流程完成

### Requirement: Offline Package Export
系统 SHALL 支持用户导出或分享单集离线包，方便在文件 App 中保存或分享源文件。

#### Scenario: 导出完整离线包
- **WHEN** 用户对已完成下载任务选择导出
- **THEN** 系统先校验离线包完整性
- **AND** 系统生成可分享的压缩包或文件并调用系统分享/保存入口

#### Scenario: 导出前校验失败
- **WHEN** 用户导出时离线包缺失播放列表、清单或切片
- **THEN** 系统 MUST 阻止导出
- **AND** 系统提示用户重新下载或修复任务

### Requirement: Experimental MP4 Export
系统 SHALL 在支持的平台上提供实验性 MP4 导出能力，将完整离线 HLS 包无损转封装为 MP4 文件。

#### Scenario: 支持平台导出 MP4
- **WHEN** 用户在 Android、iOS 或 macOS 对完整离线 HLS 包选择导出 MP4
- **THEN** 系统使用 ffmpeg 对本地 `index.m3u8` 执行 `-c copy` 转封装
- **AND** 转封装成功后系统提供生成的 MP4 文件供用户保存或分享

#### Scenario: 不支持平台隐藏入口
- **WHEN** 用户在 Windows、Linux 或 Web 查看已下载任务
- **THEN** 系统 MUST NOT 展示依赖 Flutter ffmpeg 插件的 MP4 导出入口
- **AND** 系统继续提供离线包导出或文件夹定位能力

#### Scenario: MP4 转封装失败
- **WHEN** ffmpeg 因编码、切片、时间戳或容器兼容性问题转封装失败
- **THEN** 系统 MUST 保留原离线 HLS 包和下载完成状态
- **AND** 系统提示“当前源暂不支持导出 MP4”或等价友好错误

### Requirement: Legacy Download Compatibility
系统 SHALL 兼容或迁移旧版影视下载任务，避免升级后已下载内容直接丢失。

#### Scenario: 旧 hashCode 目录存在且完整
- **WHEN** 系统加载旧任务并发现旧 `hashCode` 目录仍存在且内容完整
- **THEN** 系统可以继续读取旧目录或迁移到稳定目录
- **AND** 系统为该任务生成缺失的 `manifest.json`

#### Scenario: 旧任务文件不完整
- **WHEN** 旧任务缺少关键文件或切片不完整
- **THEN** 系统将任务标记为失败或需重新下载
- **AND** 系统 MUST NOT 继续显示为已完成
