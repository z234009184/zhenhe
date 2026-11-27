import AVKit
import Flutter
import UIKit

// 只替代 Flutter 消息传输；播放器、窗口和画中画控制器使用真实系统实现。
final class RecordingMessenger: NSObject, FlutterBinaryMessenger {
    var calls: [FlutterMethodCall] = []
    func send(onChannel channel: String, message: Data?) {
        if let message = message {
            calls.append(FlutterStandardMethodCodec.sharedInstance().decodeMethodCall(message))
        }
    }
    func send(onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply?) {
        send(onChannel: channel, message: message)
        callback?(nil)
    }
    func setMessageHandlerOnChannel(_ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler?) -> FlutterBinaryMessengerConnection { 0 }
    func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
    var states: [String] {
        calls.filter { $0.method == "onPictureInPictureStateChanged" }
            .compactMap { ($0.arguments as? [String: Any])?["state"] as? String }
    }
}

final class TestApp: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "测试", sessionRole: session.role)
        configuration.delegateClass = TestScene.self
        return configuration
    }
}

final class TestScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    var failures: [String] = []
    var checks = 0

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: scene)
        window?.rootViewController = UIViewController()
        window?.makeKeyAndVisible()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        guard checks == 0 else { return }
        checks = 1
        Task { @MainActor in await runTests() }
    }

    func check(_ value: Bool, _ name: String) {
        checks += 1
        if !value { failures.append(name) }
        print("\(value ? "PASS" : "FAIL"): \(name)")
    }

    func makeManager() -> (PictureInPictureManager, RecordingMessenger) {
        let messenger = RecordingMessenger()
        let manager = PictureInPictureManager()
        manager.setMethodChannel(FlutterMethodChannel(name: "zhenhe/pip", binaryMessenger: messenger))
        return (manager, messenger)
    }

    var data: [String: Any] {
        ["videoUrl": Bundle.main.url(forResource: "sample", withExtension: "mp4")!.absoluteString,
         "currentTime": 5400.0, "isPlaying": true, "playbackRate": 1.5]
    }

    @MainActor func runTests() async {
        // 启动还在 seek/准备阶段时，取消必须立即且只完成一次请求。
        let (cancelled, cancelledEvents) = makeManager()
        var cancelledResults: [Bool] = []
        cancelled.startPictureInPicture(data: data) { cancelledResults.append($0 as? Bool ?? false) }
        cancelled.cleanupPictureInPicture { _ in }
        check(cancelledResults == [false], "准备中清理完成启动请求且仅返回一次 false")
        try? await Task.sleep(nanoseconds: 600_000_000)
        check(!cancelledEvents.states.contains("active"), "取消后旧请求不能激活画中画")

        // 旧控制器的迟到 delegate 不得向当前会话发布状态。
        let (idle, idleEvents) = makeManager()
        let stalePlayer = AVPlayer(url: Bundle.main.url(forResource: "sample", withExtension: "mp4")!)
        if let stale = AVPictureInPictureController(playerLayer: AVPlayerLayer(player: stalePlayer)) {
            idle.pictureInPictureControllerDidStartPictureInPicture(stale)
            idle.pictureInPictureControllerWillStopPictureInPicture(stale)
            idle.pictureInPictureControllerDidStopPictureInPicture(stale)
            check(idleEvents.calls.isEmpty, "忽略非当前控制器的迟到回调")
        } else {
            check(false, "测试设备必须支持创建 AVPictureInPictureController")
        }

        // 无效媒体走真实 AVFoundation 错误路径，不得冒充正常关闭。
        let (failed, failedEvents) = makeManager()
        var invalid = data
        invalid["videoUrl"] = URL(fileURLWithPath: "/missing-pip-video.mp4").absoluteString
        var failedResults: [Bool] = []
        failed.startPictureInPicture(data: invalid) { failedResults.append($0 as? Bool ?? false) }
        let deadline = Date().addingTimeInterval(17)
        while failedResults.isEmpty && Date() < deadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        check(failedResults == [false], "无效媒体完成失败请求")
        check(failedEvents.states.contains("failed") && !failedEvents.states.contains("none"),
              "启动失败发送 failed，不能发送正常退出 none")
        failed.cleanupPictureInPicture { _ in }

        // 真实本地视频启动/退出，检查超过一小时的进度和倍速不会被重置。
        let (playing, playingEvents) = makeManager()
        var started: Bool?
        playing.startPictureInPicture(data: data) { started = $0 as? Bool }
        let startDeadline = Date().addingTimeInterval(17)
        while started == nil && Date() < startDeadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        check(started == true && playing.isPictureInPictureRunning(), "真实视频可进入系统画中画")
        if started == true {
            playing.stopPictureInPicture { _ in }
            let stopDeadline = Date().addingTimeInterval(5)
            while !playingEvents.states.contains("none") && Date() < stopDeadline {
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            let state = playingEvents.calls.last { $0.method == "onPlaybackStateChanged" }?.arguments as? [String: Any]
            check((state?["currentTime"] as? Double ?? 0) >= 5400, "退出保留超过一小时的播放进度")
            check(state?["playbackRate"] as? Double == 1.5, "画中画保留1.5倍速")
            check(playingEvents.states.last == "none", "正常退出才发送 none")
        }
        playing.cleanupPictureInPicture { _ in }

        let (paused, pausedEvents) = makeManager()
        var pausedData = data
        pausedData["isPlaying"] = false
        var pausedStart: Bool?
        paused.startPictureInPicture(data: pausedData) { pausedStart = $0 as? Bool }
        let pausedDeadline = Date().addingTimeInterval(17)
        while pausedStart == nil && Date() < pausedDeadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        check(pausedStart == true, "暂停的视频也能进入画中画")
        if pausedStart == true {
            paused.stopPictureInPicture { _ in }
            let stopDeadline = Date().addingTimeInterval(5)
            while !pausedEvents.states.contains("none") && Date() < stopDeadline {
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            let state = pausedEvents.calls.last { $0.method == "onPlaybackStateChanged" }?.arguments as? [String: Any]
            check(state?["isPlaying"] as? Bool == false, "进入与退出画中画均保留暂停状态")
            check(state?["playbackRate"] as? Double == 1.5, "暂停不把倍速保存成零")
        }
        paused.cleanupPictureInPicture { _ in }

        let result: [String: Any] = ["checks": checks - 1, "failures": failures]
        let output = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("result.json")
        try! JSONSerialization.data(withJSONObject: result, options: .prettyPrinted).write(to: output)
        print("PIP_TESTS_FINISHED")
    }
}

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(TestApp.self))
