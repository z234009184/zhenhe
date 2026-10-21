## ADDED Requirements

### Requirement: 全屏播放器提供截图入口
系统 SHALL 在普通影视播放器全屏且侧边控制可见时显示截图按钮，并将截图按钮排列在锁屏按钮上方。

#### Scenario: 未锁定时显示纵向控制组
- **WHEN** 普通影视播放器已进入全屏、侧边控制可见且屏幕未锁定
- **THEN** 系统显示截图按钮和锁屏按钮，截图按钮位于锁屏按钮上方

#### Scenario: 锁定时只保留解锁入口
- **WHEN** 用户锁定播放器控制
- **THEN** 系统隐藏截图按钮并只保留解锁按钮

#### Scenario: 非全屏不显示截图入口
- **WHEN** 普通影视播放器未处于全屏
- **THEN** 系统不显示与锁屏按钮成组的截图入口

### Requirement: FVP 截取纯净当前帧
系统 SHALL 在 FVP 后端已初始化且未处于画中画时截取当前渲染视频帧，不暂停播放，不包含 Flutter 控制栏或弹幕，并将输出最长边限制为 1920 像素且保持视频比例。

#### Scenario: 播放中成功截图
- **WHEN** 用户在 FVP 视频正常播放时点击截图按钮
- **THEN** 系统截取当前纯净视频帧并保持原播放状态继续播放

#### Scenario: 暂停时成功截图
- **WHEN** 用户在 FVP 视频暂停且画面已初始化时点击截图按钮
- **THEN** 系统截取当前暂停帧且不恢复播放

#### Scenario: 画中画期间拒绝截图
- **WHEN** 画中画处于启动中、活跃或停止中状态
- **THEN** 系统不启动截图并提示用户退出画中画后重试

#### Scenario: 播放器尚不可用
- **WHEN** 播放器未初始化、正在切源或已销毁
- **THEN** 系统不写入图片并给出播放器暂不可截图的反馈

### Requirement: 不支持后端不得改变播放器偏好
系统 MUST 在系统自带或 MediaKit 后端下拒绝取帧，提示用户切换到 FVP，且不得自动切换、重建或暂停当前播放器。

#### Scenario: 非 FVP 后端点击截图
- **WHEN** 用户使用系统自带或 MediaKit 后端点击截图按钮
- **THEN** 系统提示当前播放器暂不支持截图并指引切换 FVP，同时保持当前播放和播放器偏好不变

### Requirement: 截图按平台保存
系统 SHALL 将编码后的 PNG 在 iOS、Android 保存到系统相册，在 macOS、Windows、Linux 保存到下载目录的 `Danbo/Screenshots` 文件夹，并使用 `Danbo_Screenshot_<时间戳>` 命名。

#### Scenario: 移动端相册保存成功
- **WHEN** iOS 或 Android 用户授权相册访问且截图编码成功
- **THEN** 系统把 PNG 保存到系统相册并提示“截图已保存到相册”

#### Scenario: 桌面端下载目录保存成功
- **WHEN** macOS、Windows 或 Linux 用户截图编码成功且下载目录可用
- **THEN** 系统把 PNG 写入 `Danbo/Screenshots` 并提示实际保存路径

#### Scenario: 桌面端不请求照片权限
- **WHEN** macOS、Windows 或 Linux 用户点击截图
- **THEN** 系统直接尝试写入下载目录且不得请求照片图库权限

#### Scenario: 移动端相册权限被拒绝
- **WHEN** iOS 或 Android 用户拒绝保存图片所需权限
- **THEN** 系统不写入截图并提示“需要相册权限才能保存截图”

#### Scenario: 保存失败
- **WHEN** PNG 编码、移动端相册写入或桌面端文件写入失败
- **THEN** 系统保持播放器可用并提示截图保存失败

### Requirement: 截图任务防止重入和旧状态回写
系统 MUST 保证同一普通影视播放器同时只有一个截图任务，并在切源或销毁后阻止旧任务覆盖当前播放器状态。

#### Scenario: 连续点击截图按钮
- **WHEN** 首次截图任务尚未完成时用户再次点击截图按钮
- **THEN** 系统忽略重复请求并保持单个进行中指示

#### Scenario: 截图期间切换播放源
- **WHEN** 截图异步任务执行期间当前 `VideoPlayerController` 被替换
- **THEN** 旧任务不得更新新播放器的按钮状态或显示误导性的成功反馈

#### Scenario: 截图期间退出页面
- **WHEN** 截图异步任务执行期间 `PlayerController` 被销毁
- **THEN** 旧任务不得向已销毁控制器或页面回写状态
