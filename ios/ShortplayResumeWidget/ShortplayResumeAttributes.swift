import Foundation

// 主应用与扩展读取同一份构建配置，包名切换无需修改 Swift 源码。
struct ShortplayResumeConfiguration {
  let appGroup: String
  let urlScheme: String

  static var current: Self? { Self(info: Bundle.main.infoDictionary ?? [:]) }

  init?(info: [String: Any]) {
    guard let group = info["ZhenheResumeAppGroup"] as? String,
      group.hasPrefix("group."), group.range(of: "^[A-Za-z0-9.-]+$", options: .regularExpression) != nil,
      let scheme = info["ZhenheResumeURLScheme"] as? String,
      scheme.range(of: "^[a-z][a-z0-9+.-]*$", options: .regularExpression) != nil
    else { return nil }
    appGroup = group
    urlScheme = scheme
  }

  func resumeURL(token: String) -> URL? {
    var components = URLComponents()
    components.scheme = urlScheme
    components.host = "resume"
    components.queryItems = [URLQueryItem(name: "token", value: token)]
    return components.url
  }
}

// 状态保持原 JSON 字段，副标题缺失时兼容系统中已有的短剧活动。
struct ShortplayResumeContentState: Codable, Hashable {
  var title: String
  var episodeNumber: Int
  var expiresAtMs: Int64
  var coverFileName: String?
  var subtitle: String? = nil

  var displaySubtitle: String {
    if let subtitle, !subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return subtitle
    }
    return "观看至第 \(episodeNumber) 集"
  }
}

extension ShortplayResumeContentState {
  private enum CodingKeys: String, CodingKey {
    case title, episodeNumber, expiresAtMs, coverFileName, subtitle
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    title = try values.decode(String.self, forKey: .title)
    episodeNumber = try values.decode(Int.self, forKey: .episodeNumber)
    expiresAtMs = try values.decode(Int64.self, forKey: .expiresAtMs)
    coverFileName = try values.decodeIfPresent(String.self, forKey: .coverFileName)
    if let text = try values.decodeIfPresent(String.self, forKey: .subtitle) {
      guard text.count <= 300 else {
        throw DecodingError.dataCorruptedError(forKey: .subtitle, in: values,
                                               debugDescription: "续播副标题超过300字符")
      }
      let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
      subtitle = trimmed.isEmpty ? nil : trimmed
    } else {
      subtitle = nil
    }
  }
}

#if os(iOS)
import ActivityKit

@available(iOS 16.2, *)
struct ShortplayResumeAttributes: ActivityAttributes {
  typealias ContentState = ShortplayResumeContentState
  var token: String
  static var appGroup: String? { ShortplayResumeConfiguration.current?.appGroup }
}
#endif
