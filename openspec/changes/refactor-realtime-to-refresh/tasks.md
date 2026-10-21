## 1. VIP 刷新策略
- [x] 1.1 移除 `VipService` 中 `profiles.stream()` 常驻订阅和重试定时器。
- [x] 1.2 在 `VipService` 中实现带节流的 `refreshVipStatusIfNeeded()`。
- [x] 1.3 登录成功、资源刷新、VIP 页面进入、`requireVip()` 前调用刷新逻辑。
- [x] 1.4 App 前台恢复时触发 VIP 刷新，避免后台恢复后状态过期。

## 2. 设备会话刷新策略
- [x] 2.1 移除 `AppSession._listenSessionInvalidation()` Realtime 订阅。
- [x] 2.2 新增当前设备会话存在性查询方法。
- [x] 2.3 登录后、前台恢复、低频定时检查当前设备会话。
- [x] 2.4 当前设备会话不存在时提示用户并退出登录。

## 3. 在线用户页面降级
- [x] 3.1 移除 `MessageController` Presence 频道和 `track()`。
- [x] 3.2 将 `refreshUserList()` 改为普通 Supabase 查询或当前用户降级展示。
- [x] 3.3 调整相关页面文案，避免继续称为真正实时在线。
- [x] 3.4 保留手动刷新入口。

## 4. 扫码登录短时 Realtime 保护
- [x] 4.1 保留扫码登录 Broadcast，但确保只在二维码有效期内存在。
- [x] 4.2 为订阅超时、频道错误、发送失败添加错误状态和重试入口。
- [x] 4.3 确认 `stopQrLogin()`、扫码页退出和登录完成都会释放频道。

## 5. 验证
- [x] 5.1 运行 `fvm flutter analyze` 触达文件。
- [x] 5.2 验证登录启动不再创建 VIP / 设备 / Presence 常驻 Realtime 连接。
- [ ] 5.3 验证 VIP 开通后通过刷新路径生效。
- [ ] 5.4 验证设备移除后在前台恢复或低频检查时退出登录。
- [ ] 5.5 验证扫码登录仍可完成并按时释放频道。
