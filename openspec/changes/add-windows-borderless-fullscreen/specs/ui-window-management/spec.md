# UI 窗口管理规格

## ADDED Requirements

### Requirement: Windows 无边框全屏
Windows 平台应用在窗口最大化时 SHALL 自动移除边框和标题栏，实现真正的全屏显示。

#### Scenario: 用户点击最大化按钮
- **WHEN** 用户点击窗口右上角的最大化按钮
- **THEN** 窗口立即变为无边框全屏
- **AND** 窗口覆盖整个屏幕（包括任务栏区域）
- **AND** 标题栏和边框完全消失

#### Scenario: 用户通过快捷键最大化
- **WHEN** 用户按下 `Win + ↑` 快捷键
- **THEN** 窗口立即变为无边框全屏
- **AND** 效果与点击最大化按钮相同

#### Scenario: 用户双击标题栏
- **WHEN** 用户双击窗口标题栏
- **THEN** 窗口立即变为无边框全屏
- **AND** 效果与点击最大化按钮相同

#### Scenario: 用户恢复窗口
- **WHEN** 用户按下 `Win + ↓` 快捷键或双击屏幕顶部
- **THEN** 窗口恢复为正常大小
- **AND** 边框和标题栏重新出现
- **AND** 窗口控制按钮（最小化、最大化、关闭）可见

### Requirement: 多显示器支持
Windows 无边框全屏 SHALL 正确处理多显示器场景。

#### Scenario: 窗口在主显示器上最大化
- **WHEN** 窗口位于主显示器上并最大化
- **THEN** 窗口覆盖主显示器的完整区域
- **AND** 不影响其他显示器

#### Scenario: 窗口在副显示器上最大化
- **WHEN** 窗口被拖拽到副显示器并最大化
- **THEN** 窗口覆盖副显示器的完整区域
- **AND** 自动适配该显示器的分辨率和 DPI

#### Scenario: 不同 DPI 的显示器
- **WHEN** 窗口在不同 DPI 缩放（100%, 125%, 150%）的显示器间切换
- **THEN** 窗口最大化时自动适配当前显示器的 DPI
- **AND** 内容清晰度保持最佳

### Requirement: 任务栏覆盖
Windows 无边框全屏 SHALL 覆盖任务栏区域，实现真正的全屏。

#### Scenario: 底部任务栏
- **WHEN** 系统任务栏位于屏幕底部
- **THEN** 最大化窗口覆盖任务栏
- **AND** 窗口高度为显示器完整高度

#### Scenario: 侧边任务栏
- **WHEN** 系统任务栏位于左侧、右侧或顶部
- **THEN** 最大化窗口覆盖任务栏
- **AND** 窗口尺寸为显示器完整尺寸

#### Scenario: 自动隐藏任务栏
- **WHEN** 用户设置了任务栏自动隐藏
- **THEN** 最大化窗口仍覆盖任务栏区域
- **AND** 鼠标移到屏幕边缘时任务栏正常弹出

### Requirement: 窗口样式动态切换
系统 SHALL 在窗口最大化和恢复时动态切换窗口样式。

#### Scenario: 最大化时移除边框
- **WHEN** 接收到 `WM_SIZE` 消息且 `wparam == SIZE_MAXIMIZED`
- **THEN** 移除 `WS_CAPTION` 窗口样式（标题栏）
- **AND** 移除 `WS_THICKFRAME` 窗口样式（可调整边框）
- **AND** 调用 `SetWindowPos` 应用新样式

#### Scenario: 恢复时添加边框
- **WHEN** 接收到 `WM_SIZE` 消息且 `wparam == SIZE_RESTORED`
- **THEN** 添加 `WS_CAPTION` 窗口样式
- **AND** 添加 `WS_THICKFRAME` 窗口样式
- **AND** 调用 `SetWindowPos` 应用新样式

#### Scenario: 控制最大化尺寸
- **WHEN** 接收到 `WM_GETMINMAXINFO` 消息
- **THEN** 设置 `ptMaxPosition` 为显示器左上角坐标（`rcMonitor.left`, `rcMonitor.top`）
- **AND** 设置 `ptMaxSize` 为显示器完整尺寸（`rcMonitor` 宽度和高度）
- **AND** 使用 `MonitorFromWindow` 获取当前显示器信息

### Requirement: 用户退出全屏
系统 SHALL 提供清晰的退出全屏方式。

#### Scenario: 快捷键退出
- **WHEN** 用户在全屏状态下按 `Win + ↓`
- **THEN** 窗口恢复为正常大小
- **AND** 边框和标题栏重新出现

#### Scenario: 双击退出
- **WHEN** 用户在全屏状态下双击屏幕顶部区域
- **THEN** 窗口恢复为正常大小
- **AND** 边框和标题栏重新出现

#### Scenario: 应用内提示（可选）
- **WHEN** 窗口首次进入全屏状态
- **THEN** 应用 MAY 显示一个简短的提示
- **AND** 提示内容包含退出全屏的快捷键（如 "按 Win+↓ 退出全屏"）

