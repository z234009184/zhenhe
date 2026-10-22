import ActivityKit
import AVFAudio
import Flutter
import ImageIO
import UIKit

@MainActor
final class ShortplayResumeCardBridge {
  static let clicks = ShortplayResumeClickStore()
  private let channel: FlutterMethodChannel
  private var manager: AnyObject?
  private var clickObserver: NSObjectProtocol?
  private var routeObservers: [NSObjectProtocol] = []
  private var audioRouteAvailable = true
  private var lastExternalPlayback: Bool?
  private var hasExternalPlaybackSample = false

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "zhenhe/shortplay_resume_card", binaryMessenger: messenger)
    if #available(iOS 16.2, *) { manager = ShortplayResumeActivityManager() }
    channel.setMethodCallHandler { [weak self] call, result in
      Task { @MainActor in self?.handle(call, result: result) }
    }
    clickObserver = NotificationCenter.default.addObserver(
      forName: .shortplayResumeClick, object: nil, queue: .main
    ) { [weak self] notification in
      guard let token = notification.object as? String else { return }
      Task { @MainActor in self?.channel.invokeMethod("onClick", arguments: token) }
    }
    observeAudioRoute()
  }

  deinit {
    if let clickObserver { NotificationCenter.default.removeObserver(clickObserver) }
    routeObservers.forEach { NotificationCenter.default.removeObserver($0) }
  }

  private func observeAudioRoute() {
    // 只读监听，不调用 setCategory/setActive，不改变 AirPlay、PiP 或后台播放。
    let notifications: [Notification.Name] = [
      AVAudioSession.routeChangeNotification,
      AVAudioSession.mediaServicesWereLostNotification,
      AVAudioSession.mediaServicesWereResetNotification,
    ]
    for name in notifications {
      let observer = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) {
        [weak self] notification in
        Task { @MainActor in
          guard let self else { return }
          if notification.name == AVAudioSession.mediaServicesWereLostNotification {
            self.audioRouteAvailable = false
          } else if notification.name == AVAudioSession.mediaServicesWereResetNotification {
            self.audioRouteAvailable = true
          }
          self.publishExternalPlaybackChange()
        }
      }
      routeObservers.append(observer)
    }
  }

  private func externalPlaybackActive() -> Bool? {
    guard audioRouteAvailable else { return nil }
    let outputs = AVAudioSession.sharedInstance().currentRoute.outputs.map {
      $0.portType == .airPlay ? ShortplayAudioRouteOutput.airPlay : .other
    }
    return ShortplayExternalPlaybackRoute.active(outputs: outputs)
  }

  private func publishExternalPlaybackChange() {
    let current = externalPlaybackActive()
    guard !hasExternalPlaybackSample || current != lastExternalPlayback else { return }
    hasExternalPlaybackSample = true
    lastExternalPlayback = current
    channel.invokeMethod("onExternalPlaybackChanged", arguments: current)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "externalPlaybackActive" { result(externalPlaybackActive()); return }
    if call.method == "takePendingClick" { result(Self.clicks.take()); return }
    guard #available(iOS 16.2, *), let manager = manager as? ShortplayResumeActivityManager else {
      if call.method == "invalidate" { Self.clicks.invalidate() }
      result(["dismiss", "invalidate"].contains(call.method) ? nil : false)
      return
    }
    switch call.method {
    case "available", "requestPermission":
      // 实时活动使用系统设置，不弹出通知权限，也不在后台申请能力。
      result(ShortplayResumeConfiguration.current != nil && ActivityAuthorizationInfo().areActivitiesEnabled)
    case "prepare", "show":
      guard let arguments = call.arguments as? [String: Any],
        let payload = ShortplayResumePayload(arguments: arguments) else { result(false); return }
      manager.enqueue(payload, mayCreate: call.method == "prepare", result: result)
    case "dismiss", "invalidate":
      if call.method == "invalidate" { Self.clicks.invalidate() }
      manager.dismiss(result: result)
    default: result(FlutterMethodNotImplemented)
    }
  }
}

extension Notification.Name {
  static let shortplayResumeClick = Notification.Name("zhenhe.shortplay.resume.click")
}

@available(iOS 16.2, *)
@MainActor
private final class ShortplayResumeActivityManager {
  private var tail: Task<Void, Never>?
  private var coverTask: Task<Void, Never>?
  private var generation = 0
  private var round = ShortplayResumeRound()
  private var activity: Activity<ShortplayResumeAttributes>?
  private var coverSource: URL?
  private var coverFile: String?

  init() {
    tail = Task {
      for existing in Activity<ShortplayResumeAttributes>.activities {
        if Double(existing.content.state.expiresAtMs) / 1000 <= Date().timeIntervalSince1970 {
          await existing.end(nil, dismissalPolicy: .immediate)
        }
      }
    }
  }

  func enqueue(_ payload: ShortplayResumePayload, mayCreate: Bool, result: @escaping FlutterResult) {
    let expected = generation
    let previous = tail
    tail = Task { [weak self] in
      await previous?.value
      guard let self, expected == self.generation else { result(false); return }
      result(await self.apply(payload, mayCreate: mayCreate, expected: expected))
    }
  }

  func dismiss(result: @escaping FlutterResult) {
    generation += 1
    coverTask?.cancel()
    coverTask = nil
    let previous = tail
    tail = Task { [weak self] in
      await previous?.value
      guard let self else { result(nil); return }
      for existing in Activity<ShortplayResumeAttributes>.activities {
        await existing.end(nil, dismissalPolicy: .immediate)
      }
      self.activity = nil
      self.coverSource = nil
      self.coverFile = nil
      self.round.reset()
      self.removeCovers()
      result(nil)
    }
  }

  private func apply(_ payload: ShortplayResumePayload, mayCreate: Bool, expected: Int) async -> Bool {
    guard ShortplayResumeConfiguration.current != nil, ActivityAuthorizationInfo().areActivitiesEnabled,
      Date().timeIntervalSince1970 < Double(payload.expiresAtMs) / 1000 else { return false }
    if let current = activity, current.attributes.token != payload.token {
      await current.end(nil, dismissalPolicy: .immediate)
      activity = nil
      coverTask?.cancel()
      coverSource = nil
      coverFile = nil
      removeCovers()
    }
    guard expected == generation else { return false }
    if activity == nil {
      activity = Activity<ShortplayResumeAttributes>.activities.first { $0.attributes.token == payload.token }
    }
    if let current = activity, [.dismissed, .ended].contains(current.activityState) {
      round.didDisappear(token: payload.token)
      activity = nil
      return false
    }
    if payload.coverURL != coverSource { coverFile = nil }
    let state = ShortplayResumeAttributes.ContentState(
      title: payload.title, episodeNumber: payload.episodeNumber,
      expiresAtMs: payload.expiresAtMs, coverFileName: coverFile, subtitle: payload.subtitle)
    let content = ActivityContent(state: state, staleDate: Date(timeIntervalSince1970: Double(payload.expiresAtMs) / 1000))
    do {
      if let current = activity {
        if current.content.state != state { await current.update(content) }
      } else {
        guard mayCreate, UIApplication.shared.applicationState == .active,
          round.mayCreate(token: payload.token) else { return false }
        // 同时只保留一张属于本功能的实时活动。
        for old in Activity<ShortplayResumeAttributes>.activities {
          await old.end(nil, dismissalPolicy: .immediate)
        }
        guard expected == generation, UIApplication.shared.applicationState == .active else { return false }
        // 冷启动后也清理上次活动遗留的海报，App Group 内始终只有当前一张。
        removeCovers()
        activity = try Activity.request(
          attributes: ShortplayResumeAttributes(token: payload.token), content: content, pushType: nil)
        round.didCreate(token: payload.token)
      }
      guard expected == generation else { return false }
      ShortplayResumeCardBridge.clicks.authorize(token: payload.token, expiresAt: payload.expiresAtMs)
      if mayCreate, UIApplication.shared.applicationState == .active, payload.coverURL != coverSource {
        prepareCover(payload, expected: expected)
      }
      return true
    } catch {
      // 不记录 URL、token 或用户内容；失败降级到应用内历史。
      NSLog("短剧续播：实时活动创建失败 (%@)", String(describing: type(of: error)))
      return false
    }
  }

  private func prepareCover(_ payload: ShortplayResumePayload, expected: Int) {
    coverTask?.cancel()
    coverSource = payload.coverURL
    coverFile = nil
    guard let url = payload.coverURL, let folder = coverDirectory else { return }
    coverTask = Task { [weak self] in
      do {
        guard let jpeg = try await Self.downloadCover(url), !Task.isCancelled,
          let self else { return }
        let previous = self.tail
        let completion = Task { [weak self] in
          await previous?.value
          guard let self, self.generation == expected, self.coverSource == url,
            let current = self.activity, current.attributes.token == payload.token,
            ![.dismissed, .ended].contains(current.activityState) else { return }
          do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let name = "poster-\(payload.token).jpg"
            try jpeg.write(to: folder.appendingPathComponent(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            self.coverFile = name
            // 与 prepare/show/dismiss 使用同一队列，海报完成不能覆盖后来的标题或集数。
            var updated = current.content.state
            updated.coverFileName = name
            await current.update(ActivityContent(state: updated, staleDate: current.content.staleDate))
          } catch {
            // App Group 不可写时继续使用占位。
          }
        }
        self.tail = completion
        await completion.value
      } catch {
        // 海报加载失败使用扩展内置占位，不影响卡片和播放。
      }
    }
  }

  // 网络读取、尺寸受限解码与压缩不占用主线程，避免切集/返回时阻塞 UI。
  nonisolated private static func downloadCover(_ url: URL) async throws -> Data? {
    var request = URLRequest(url: url)
    request.timeoutInterval = 15
    let (bytes, response) = try await URLSession.shared.bytes(for: request)
    guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
      response.expectedContentLength <= 4 * 1024 * 1024 else { return nil }
    var data = Data()
    for try await byte in bytes {
      guard !Task.isCancelled, data.count < 4 * 1024 * 1024 else { return nil }
      data.append(byte)
    }
    guard !Task.isCancelled, let source = CGImageSourceCreateWithData(data as CFData, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: 256,
      ] as CFDictionary), let jpeg = UIImage(cgImage: image).jpegData(compressionQuality: 0.8),
      jpeg.count <= 256 * 1024 else { return nil }
    return jpeg
  }

  private var coverDirectory: URL? {
    guard let appGroup = ShortplayResumeAttributes.appGroup else { return nil }
    return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
      .appendingPathComponent("ShortplayResume", isDirectory: true)
  }

  private func removeCovers() {
    guard let directory = coverDirectory,
      let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
    else { return }
    for file in files where file.lastPathComponent.hasPrefix("poster-") && file.pathExtension == "jpg" {
      try? FileManager.default.removeItem(at: file)
    }
  }
}
