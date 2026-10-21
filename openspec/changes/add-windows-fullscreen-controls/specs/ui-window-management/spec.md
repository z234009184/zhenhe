# UI 窗口管理规格

## MODIFIED Requirements

### Requirement: 用户退出全屏
系统 SHALL 提供清晰的退出全屏方式。

#### Scenario: 快捷键退出
- **WHEN** 用户在全屏状态下按 `Win + ↓`
- **THEN** 窗口恢复为正常大小
- **AND** 边框和标题栏重新出现

#### Scenario: ESC 键退出全屏
- **WHEN** 用户在全屏状态下按下 `ESC` 键
- **THEN** 窗口立即恢复为正常大小
- **AND** 边框和标题栏重新出现
- **AND** 效果与 `Win + ↓` 相同

#### Scenario: 双击退出
- **WHEN** 用户在全屏状态下双击屏幕顶部区域
- **THEN** 窗口恢复为正常大小
- **AND** 边框和标题栏重新出现

#### Scenario: 应用内提示（可选）
- **WHEN** 窗口首次进入全屏状态
- **THEN** 应用 MAY 显示一个简短的提示
- **AND** 提示内容包含退出全屏的快捷键（如 "按 Win+↓ 或 ESC 退出全屏"）

## ADDED Requirements

### Requirement: 全屏时窗口控制
系统 SHALL 在全屏模式下提供窗口控制功能（最小化、关闭）。

#### Scenario: ESC 键退出全屏
- **WHEN** 用户在全屏状态下按下 `ESC` 键
- **THEN** 窗口立即恢复为正常大小
- **AND** 窗口控制按钮（最小化、最大化、关闭）重新可见

#### Scenario: 任务栏右键菜单最小化
- **WHEN** 用户在全屏状态下右键点击任务栏中的应用图标
- **THEN** 显示系统菜单（最小化、最大化、还原、关闭）
- **WHEN** 用户选择"最小化"
- **THEN** 窗口最小化到任务栏
- **AND** 窗口恢复时保持为窗口模式（非全屏）

#### Scenario: 任务栏右键菜单还原
- **WHEN** 用户在全屏状态下右键点击任务栏中的应用图标
- **THEN** 显示系统菜单
- **WHEN** 用户选择"还原"
- **THEN** 窗口恢复为正常大小
- **AND** 边框和标题栏重新出现

#### Scenario: 任务栏右键菜单关闭
- **WHEN** 用户在全屏状态下右键点击任务栏中的应用图标
- **THEN** 显示系统菜单
- **WHEN** 用户选择"关闭"
- **THEN** 窗口正常关闭
- **AND** 应用退出（如果设置了 quit_on_close_）

#### Scenario: 系统命令处理
- **WHEN** 系统发送 `WM_SYSCOMMAND` 消息（SC_MINIMIZE、SC_RESTORE、SC_CLOSE）
- **THEN** 窗口正常响应系统命令
- **AND** 全屏状态不影响系统命令的执行

