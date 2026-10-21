import Foundation

struct ShortplayResumePayload {
  let token: String
  let title: String
  let subtitle: String?
  let episodeNumber: Int
  let expiresAtMs: Int64
  let coverURL: URL?

  init?(arguments: [String: Any], now: Date = Date()) {
    guard let token = arguments["token"] as? String,
      ShortplayResumeLink.isValidToken(token),
      let title = arguments["title"] as? String,
      !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      title.count <= 300,
      let episode = arguments["episodeNumber"] as? Int,
      (1...100_000).contains(episode),
      let expiry = arguments["expiresAtMs"] as? NSNumber
    else { return nil }
    let millis = expiry.int64Value
    let remaining = Double(millis) / 1000 - now.timeIntervalSince1970
    guard remaining > 0, remaining <= 8 * 60 * 60 else { return nil }
    if let value = arguments["subtitle"], !(value is NSNull) {
      guard let text = value as? String, text.count <= 300 else { return nil }
      let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
      subtitle = trimmed.isEmpty ? nil : trimmed
    } else {
      subtitle = nil
    }
    self.token = token
    self.title = title
    episodeNumber = episode
    expiresAtMs = millis
    if let source = arguments["coverUrl"] as? String, let url = URL(string: source),
      ["https", "http"].contains(url.scheme?.lowercased() ?? ""), url.host != nil {
      coverURL = url
    } else {
      coverURL = nil
    }
  }
}

enum ShortplayResumeLink {
  static func isValidToken(_ value: String) -> Bool {
    (16...128).contains(value.utf8.count)
      && value.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0)
        || (97...122).contains($0) || $0 == 45 || $0 == 95 }
  }

  static func token(from url: URL, expectedScheme: String? = ShortplayResumeConfiguration.current?.urlScheme) -> String? {
    guard let expectedScheme, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
      parts.scheme == expectedScheme, parts.host == "resume", parts.path.isEmpty,
      parts.user == nil, parts.password == nil, parts.port == nil, parts.fragment == nil,
      let query = parts.queryItems, query.count == 1,
      query[0].name == "token", let token = query[0].value, isValidToken(token)
    else { return nil }
    return token
  }
}

// 本地只保存不透明标识及有效期；Dart 仍须检查当前身份与真实历史。
final class ShortplayResumeClickStore {
  private let defaults: UserDefaults
  private let key = "shortplay_resume_native_v1"
  init(defaults: UserDefaults = .standard) { self.defaults = defaults }

  func authorize(token: String, expiresAt: Int64) {
    var records = entries()
    if let index = records.firstIndex(where: { $0["token"] as? String == token }) {
      var current = records.remove(at: index)
      current["expiresAt"] = expiresAt
      records.insert(current, at: 0)
    } else {
      records.insert(["token": token, "expiresAt": expiresAt, "pending": false, "consumed": false], at: 0)
    }
    // resumed 可能先于 Scene 的 URL 回调；保留上轮一次消费资格，不依赖延时。
    defaults.set(["entries": Array(records.prefix(2))], forKey: key)
  }

  @discardableResult func receive(token: String, now: Date = Date()) -> Bool {
    var records = entries()
    guard let index = records.firstIndex(where: { $0["token"] as? String == token }),
      records[index]["consumed"] as? Bool != true, isValid(records[index], now: now)
    else { return false }
    records[index]["pending"] = true
    defaults.set(["entries": records], forKey: key)
    return true
  }

  func take(now: Date = Date()) -> String? {
    var records = entries()
    guard let index = records.firstIndex(where: {
      isValid($0, now: now) && $0["pending"] as? Bool == true && $0["consumed"] as? Bool != true
    }), let token = records[index]["token"] as? String else { return nil }
    records[index]["pending"] = false
    records[index]["consumed"] = true
    defaults.set(["entries": records], forKey: key)
    return token
  }

  func invalidate() { defaults.removeObject(forKey: key) }

  private func entries() -> [[String: Any]] {
    guard let value = defaults.dictionary(forKey: key) else { return [] }
    if let entries = value["entries"] as? [[String: Any]] { return Array(entries.prefix(2)) }
    // 兼容本协议早期单条本地值，不影响 Dart 历史格式。
    return value["token"] as? String == nil ? [] : [value]
  }

  private func isValid(_ value: [String: Any], now: Date) -> Bool {
    guard let expiry = value["expiresAt"] as? NSNumber else { return false }
    return expiry.doubleValue / 1000 > now.timeIntervalSince1970
  }
}

struct ShortplayResumeRound {
  private var created = Set<String>()
  private var disappeared = Set<String>()
  func mayCreate(token: String) -> Bool { !created.contains(token) && !disappeared.contains(token) }
  mutating func didCreate(token: String) { created.insert(token) }
  mutating func didDisappear(token: String) { disappeared.insert(token) }
  mutating func reset() { created.removeAll(); disappeared.removeAll() }
}

// 只描述当前系统输出路由，不改变音频会话或接管播放器。
enum ShortplayAudioRouteOutput { case airPlay, other }

enum ShortplayExternalPlaybackRoute {
  static func active(outputs: [ShortplayAudioRouteOutput]?) -> Bool? {
    guard let outputs, !outputs.isEmpty else { return nil }
    return outputs.contains { if case .airPlay = $0 { return true }; return false }
  }
}
