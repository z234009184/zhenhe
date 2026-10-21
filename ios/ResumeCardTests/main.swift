import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
  if !condition() { fatalError(message) }
}
let now = Date(timeIntervalSince1970: 1_800_000_000)
let expiry = Int64(now.timeIntervalSince1970 * 1000) + 60_000
let token = "11223344-aabb-ccdd-9988-abcdef123456"
let data: [String: Any] = ["token": token, "title": "测试短剧", "episodeNumber": 3, "expiresAtMs": expiry]
check(ShortplayResumePayload(arguments: data, now: now)?.episodeNumber == 3, "应接受真实集数与有效载荷")
var invalid = data
invalid["episodeNumber"] = 0
check(ShortplayResumePayload(arguments: invalid, now: now) == nil, "拒绝无效集数")
invalid = data; invalid["expiresAtMs"] = expiry + 8 * 60 * 60 * 1000
check(ShortplayResumePayload(arguments: invalid, now: now) == nil, "有效期不能超过8小时")
invalid = data; invalid["expiresAtMs"] = Int64(now.timeIntervalSince1970 * 1000)
check(ShortplayResumePayload(arguments: invalid, now: now) == nil, "拒绝过期载荷")
invalid = data; invalid["token"] = "../../secret"
check(ShortplayResumePayload(arguments: invalid, now: now) == nil, "拒绝路径 token")
check(ShortplayResumePayload(arguments: data, now: now)?.subtitle == nil, "旧载荷不要求副标题")
var video = data
video["subtitle"] = "正片 · 已观看 05:20"
check(ShortplayResumePayload(arguments: video, now: now)?.subtitle == "正片 · 已观看 05:20", "普通影视保留真实条目与进度")
video["subtitle"] = NSNull()
check(ShortplayResumePayload(arguments: video, now: now)?.subtitle == nil, "空副标题兼容旧载荷")
video["subtitle"] = "  \n "
check(ShortplayResumePayload(arguments: video, now: now)?.subtitle == nil, "空白副标题使用集数回退")
video["subtitle"] = 3
check(ShortplayResumePayload(arguments: video, now: now) == nil, "拒绝非字符串副标题")
video["subtitle"] = String(repeating: "字", count: 301)
check(ShortplayResumePayload(arguments: video, now: now) == nil, "拒绝超过300字符的副标题")
video["subtitle"] = String(repeating: "字", count: 300)
check(ShortplayResumePayload(arguments: video, now: now)?.subtitle?.count == 300, "副标题接受300字符边界")
let legacyStateJSON = Data("{\"title\":\"旧短剧\",\"episodeNumber\":3,\"expiresAtMs\":1800000060000}".utf8)
let legacyState = try JSONDecoder().decode(ShortplayResumeContentState.self, from: legacyStateJSON)
check(legacyState.subtitle == nil && legacyState.displaySubtitle == "观看至第 3 集", "系统既有Activity缺失副标题仍可解码并回退")
var newState = legacyState
newState.subtitle = "正片 · 已观看 05:20"
let encodedState = try JSONEncoder().encode(newState)
let decodedState = try JSONDecoder().decode(ShortplayResumeContentState.self, from: encodedState)
check(decodedState.displaySubtitle == newState.subtitle, "新Activity副标题往返不丢失")
let oversizedStateJSON = try JSONSerialization.data(withJSONObject: [
  "title": "普通影视", "episodeNumber": 1, "expiresAtMs": expiry,
  "subtitle": String(repeating: "字", count: 301),
])
check((try? JSONDecoder().decode(ShortplayResumeContentState.self, from: oversizedStateJSON)) == nil,
      "Activity状态也拒绝超过300字符的副标题")
check(ShortplayExternalPlaybackRoute.active(outputs: nil) == nil, "无法读取路由时返回未知")
check(ShortplayExternalPlaybackRoute.active(outputs: []) == nil, "空输出路由不能误判本地播放")
check(ShortplayExternalPlaybackRoute.active(outputs: [.other]) == false, "本地或蓝牙输出不视为AirPlay")
check(ShortplayExternalPlaybackRoute.active(outputs: [.other, .airPlay]) == true, "任一AirPlay输出均排除续播卡片")
let url = URL(string: "danbo-shortplay://resume?token=\(token)")!
check(ShortplayResumeLink.token(from: url, expectedScheme: "danbo-shortplay") == token, "解析受控恢复 URL")
for bad in ["https://resume?token=\(token)", "danbo-shortplay://other?token=\(token)", "danbo-shortplay://resume/path?token=\(token)", "danbo-shortplay://resume?token=\(token)&url=https://evil", "danbo-shortplay://resume?token=\(token)&token=other", "danbo-shortplay://resume?token=../../x"] {
  check(ShortplayResumeLink.token(from: URL(string: bad)!, expectedScheme: "danbo-shortplay") == nil, "拒绝非协议 URL")
}
let variants = [
  ("com.danbo.dbxq", "com.danbo.dbxq.shortplay"),
  ("com.danbo.dbxq1", "com.danbo.dbxq1.shortplay"),
  ("com.danbo.dbxq2", "com.danbo.dbxq2.shortplay"),
  ("com.danbo.dbxq3", "danbo-shortplay"),
]
for (bundleID, scheme) in variants {
  let configuration = ShortplayResumeConfiguration(info: [
    "DanboResumeAppGroup": "group.\(bundleID).shortplay", "DanboResumeURLScheme": scheme,
  ])!
  check(configuration.appGroup == "group.\(bundleID).shortplay", "共享目录属于当前包名")
  let ownURL = configuration.resumeURL(token: token)!
  check(ownURL.scheme == scheme, "卡片生成当前版本的点击入口")
  check(ShortplayResumeLink.token(from: ownURL, expectedScheme: scheme) == token, "当前版本可消费自己的卡片")
  for (_, foreignScheme) in variants where foreignScheme != scheme {
    check(ShortplayResumeLink.token(from: ownURL, expectedScheme: foreignScheme) == nil, "多个版本同装时拒绝其他版本的入口")
  }
  check(ShortplayResumeLink.token(from: ownURL, expectedScheme: nil) == nil, "缺少构建配置时不接收任意版本的点击")
}
for info: [String: Any] in [[:], ["DanboResumeAppGroup": "", "DanboResumeURLScheme": "bad scheme"],
  ["DanboResumeAppGroup": "$(DANBO_RESUME_APP_GROUP)", "DanboResumeURLScheme": "$(DANBO_RESUME_URL_SCHEME)"]] {
  check(ShortplayResumeConfiguration(info: info) == nil, "缺失或未展开的构建配置不可静默回退到其他包名")
}
let suite = "resume-card-tests-\(UUID().uuidString)"
let defaults = UserDefaults(suiteName: suite)!
defer { defaults.removePersistentDomain(forName: suite) }
let inbox = ShortplayResumeClickStore(defaults: defaults)
inbox.authorize(token: token, expiresAt: expiry)
check(!inbox.receive(token: "unknown-token-value-123", now: now), "只接受本地已授权 token")
check(inbox.receive(token: token, now: now), "应缓存有效点击")
check(inbox.take(now: now) == token && inbox.take(now: now) == nil, "点击仅消费一次")
check(!inbox.receive(token: token, now: now), "已消费 token 不应再次入队")
inbox.invalidate()
inbox.authorize(token: token, expiresAt: expiry)
check(inbox.receive(token: token, now: now), "显式失效后可以授权")
let reloaded = ShortplayResumeClickStore(defaults: defaults)
check(reloaded.take(now: now) == token, "系统回收后待处理点击仍可消费")
inbox.authorize(token: token, expiresAt: expiry)
_ = inbox.receive(token: token, now: now)
inbox.invalidate()
check(inbox.take(now: now) == nil, "失效必须清除待处理点击")
inbox.authorize(token: token, expiresAt: expiry)
check(!inbox.receive(token: token, now: now.addingTimeInterval(61)), "过期点击不可消费")
inbox.invalidate()
let nextToken = "another-round-token-223344"
let thirdToken = "third-round-token-334455"
inbox.authorize(token: token, expiresAt: expiry)
inbox.authorize(token: nextToken, expiresAt: expiry)
check(inbox.receive(token: token, now: now), "前台 prepare 新轮次后，上轮迟到 URL 仍可接收")
check(inbox.take(now: now) == token, "上轮迟到点击保留单次消费资格")
check(!inbox.receive(token: token, now: now), "上轮已消费点击不可重复")
inbox.authorize(token: thirdToken, expiresAt: expiry)
check(!inbox.receive(token: token, now: now), "最多保留当前与上轮两个 token")
check(inbox.receive(token: nextToken, now: now), "第二轮仍是有效上轮")
inbox.invalidate()
check(inbox.take(now: now) == nil && !inbox.receive(token: nextToken, now: now), "显式失效移除所有轮次")
var round = ShortplayResumeRound()
check(round.mayCreate(token: token), "新轮次可创建")
round.didCreate(token: token)
check(!round.mayCreate(token: token), "同 token 不重复创建")
round.didDisappear(token: token)
check(!round.mayCreate(token: token), "系统手动移除本轮不可重建")
round.reset()
check(round.mayCreate(token: token), "显式前台清理后可准备新轮次")
print("短剧续播原生协议测试通过")
