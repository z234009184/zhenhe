# 短剧续播原生协议测试

在仓库根目录执行，无需模拟器或额外 Swift 包：

```sh
xcrun swiftc ios/Runner/ShortplayResumeProtocol.swift ios/ShortplayResumeWidget/ShortplayResumeAttributes.swift ios/ResumeCardTests/main.swift -o /private/tmp/zhenhe-resume-card-tests
/private/tmp/zhenhe-resume-card-tests
```

覆盖旧/新副标题载荷与长度/类型校验、既有 Activity 状态解码、AirPlay/本地/未知输出路由、有效载荷、集数与 8 小时有效期、受控 URL 白名单、伪造/过期点击、持久化与单次消费、前台和 Scene URL 回调乱序、最多两轮点击资格、显式失效和用户移除本轮不重建。

ActivityKit 展示、签名 App Group、锁屏解锁与点击恢复须分别通过 iOS 构建和设备验证；本测试不把协议通过视为真机验收。

## 当前 iOS 签名配置

主应用、小组件与 RunnerTests 的 Debug、Release、Profile 均使用开发团队 `29UMX43458`。
主应用 Bundle ID 保持 `com.zhenhe.app`，续播 URL Scheme 保持 `com.zhenhe.app.shortplay`。
旧团队已经使用原小组件标识与 App Group，新团队改用：

- 小组件：`com.zhenhe.app.ShortplayResumeWidget-t29umx43458`
- App Group：`group.com.zhenhe.app.shortplay.t29umx43458`

两者由 `ios/AppIdentity.xcconfig` 统一配置。新共享容器不迁移旧容器中的临时封面，后续续播活动会重新生成封面；锁屏卡片与点击恢复仍需真机验证。

App Store 要求扩展 Bundle ID 在主应用标识后只追加一个非空段，因此团队后缀改用连字符，不能再追加 `.t29umx43458`。此限制针对扩展 Bundle ID，App Group 保持原配置。修改标识后必须重新 Archive，旧归档不会随工程配置更新。

带签名构建使用 Xcode 已登录的新团队账号：

```sh
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination 'generic/platform=iOS' -allowProvisioningUpdates build
python3 ios/ResumeCardTests/check_build.py --bundle-id com.zhenhe.app \
  --app /实际构建目录/Runner.app --signed
```

`check_build.py --signed` 会核对扩展标识的 App Store 单段规则、主应用/扩展实际签名、描述文件所属团队、App Group 授权、版本和点击协议。构建成功不等于真机安装或正式分发验证通过。

## 第三方播放库的 dSYM 警告

当前 `media_kit_libs_ios_video 1.1.4` 使用 `libmpv-darwin-build v0.6.0` 的预编译库，`Ass.framework`、`Avcodec.framework` 等未附带对应 dSYM；上游 `debug.zip` 是构建日志，不是符号包。这类黄色 `Upload Symbols Failed` 警告与红色的扩展 Bundle ID 校验失败不同，会影响这些库的崩溃符号化。

完整修复需要依赖提供方提供与实际二进制 UUID 一致的 dSYM，再纳入归档的 `dSYMs/`。使用 `xcrun dwarfdump --uuid` 核对配对关系；不要生成空符号文件或关闭全部符号上传来掩盖缺失。参见 [Apple 的 dSYM 配对说明](https://developer.apple.com/documentation/xcode/locating-a-missing-debug-symbol-file)及 [Apple 对此类警告的说明](https://developer.apple.com/forums/thread/761589)。
