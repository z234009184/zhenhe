# Windows 无边框全屏优化

## Why
Windows 版应用在最大化时仍然显示窗口边框和标题栏，无法实现真正的全屏沉浸式体验。用户期望在最大化时获得类似视频播放器的无边框全屏效果，最大化内容显示区域。

## What Changes
- 监听 Windows `WM_SIZE` 消息，检测窗口最大化/恢复状态
- 最大化时动态移除 `WS_CAPTION` 和 `WS_THICKFRAME` 窗口样式
- 通过 `WM_GETMINMAXINFO` 消息设置窗口覆盖整个屏幕（包括任务栏区域）
- 窗口恢复时自动重新添加边框和标题栏
- 支持多显示器和高 DPI 缩放

## Impact
- **影响的规格**: `ui-window-management`（新增）
- **影响的代码**: 
  - `windows/runner/win32_window.cpp` - 修改 `MessageHandler` 方法
- **用户体验**: 
  - ✅ 最大化时无边框全屏，提升沉浸感
  - ✅ 最大化内容显示区域
  - ⚠️ 最大化时标题栏按钮消失，需要通过快捷键退出全屏

