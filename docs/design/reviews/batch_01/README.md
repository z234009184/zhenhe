# 第 1 批：认证页面视觉验收

本目录截图由 Flutter 组件测试在 390×844 手机及 1200×850 桌面尺寸渲染，用于检查布局与玻璃层次。截图使用模拟的认证状态，不代表真机画面或登录、扫码服务验收；测试渲染器使用系统中文字体替代运行时字体。扫码图展示二维码过期状态，未包含真实登录二维码。

| 页面 | 预览 |
| --- | --- |
| 手机登录 | [login_mobile.png](login_mobile.png) |
| 紫色主题浅色模式登录 | [login_purple_light.png](login_purple_light.png) |
| 桌面登录 | [login_desktop.png](login_desktop.png) |
| 桌面扫码登录 | [login_qrcode_desktop.png](login_qrcode_desktop.png) |
| 手机注册 | [register_mobile.png](register_mobile.png) |
| 手机注册返回按钮按压 | [register_back_pressed.png](register_back_pressed.png) |
| 手机找回密码 | [forgot_password_mobile.png](forgot_password_mobile.png) |

## 设备人工检查

- Android、iOS 26 以下、iOS 26 及以上和 macOS 分别查看登录、注册、找回密码；Windows/Linux 在有设备时补查。
- 核对八套主题的浅色/深色文字对比、玻璃色调、按钮状态和输入焦点。
- 手机、平板和桌面宽度下核对键盘避让、滚动、返回与页面跳转；桌面核对键盘和遥控器焦点。
- 核对邮箱和密码输入、显示密码、记住我、登录、注册、验证码与错误提示；桌面/平板核对账号与扫码模式切换、二维码刷新及真实扫码登录。
- iOS 26 及以上检查系统原生按钮、输入框和切换控件；其他平台检查 Flutter 玻璃控件。
- 在 Profile 模式比较相同设备上的登录页启动、表单滚动和切换耗时；持续掉帧时下调相应控件质量并复测。

静态检查、组件测试和 Android/iOS/macOS 调试构建已通过。Windows/Linux 本机未构建，视觉与性能结果等待设备反馈。

首批反馈修订：认证页返回按钮所在导航栏增高，玻璃按钮改用独立层的按压余量；输入框、按钮及分段切换改为中性深色半透明玻璃。按压截图来自组件测试渲染，是否仍有真机裁切需在原设备复查。
