# 短剧续播原生协议测试

在仓库根目录执行，无需模拟器或额外 Swift 包：

```sh
xcrun swiftc ios/Runner/ShortplayResumeProtocol.swift ios/ShortplayResumeWidget/ShortplayResumeAttributes.swift ios/ResumeCardTests/main.swift -o /private/tmp/zhenhe-resume-card-tests
/private/tmp/zhenhe-resume-card-tests
```

覆盖旧/新副标题载荷与长度/类型校验、既有 Activity 状态解码、AirPlay/本地/未知输出路由、有效载荷、集数与 8 小时有效期、受控 URL 白名单、伪造/过期点击、持久化与单次消费、前台和 Scene URL 回调乱序、最多两轮点击资格、显式失效和用户移除本轮不重建。

ActivityKit 展示、签名 App Group、锁屏解锁与点击恢复须分别通过 iOS 构建和设备验证；本测试不把协议通过视为真机验收。
