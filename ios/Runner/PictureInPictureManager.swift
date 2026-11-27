import AVKit
import Flutter

class PictureInPictureManager: NSObject {
    private var channel: FlutterMethodChannel?
    private var player: AVPlayer?
    private var pipController: AVPictureInPictureController?
    private var currentTime = 0.0
    private var isPlaying = false
    private var playbackRate = 1.0
    private var containerView: UIView?
    private var playerLayer: AVPlayerLayer?
    private var pendingStartResult: FlutterResult?
    private var startTimeoutWorkItem: DispatchWorkItem?
    private var itemObservation: NSKeyValueObservation?
    private var layerObservation: NSKeyValueObservation?
    private var possibleObservation: NSKeyValueObservation?
    private var seekStarted = false
    private var seekCompleted = false
    private var startRequested = false
    private var didStartPiP = false

    func setMethodChannel(_ channel: FlutterMethodChannel) {
        self.channel = channel
    }

    func isPictureInPictureSupported() -> Bool {
        AVPictureInPictureController.isPictureInPictureSupported()
    }

    func isPictureInPictureRunning() -> Bool {
        pipController?.isPictureInPictureActive == true
    }

    func startPictureInPicture(data: [String: Any], result: @escaping FlutterResult) {
        // 清理时先使旧请求失效，迟到的 seek/KVO/delegate 不能操作新播放器。
        cleanup()
        pendingStartResult = result
        guard isPictureInPictureSupported(),
              let rawURL = data["videoUrl"] as? String,
              let videoURL = URL(string: rawURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = videoURL.scheme?.lowercased(),
              ["http", "https", "file"].contains(scheme),
              let window = keyWindow() else {
            failStart(stage: "参数或窗口不可用")
            return
        }
        let requestedTime = (data["currentTime"] as? Double) ?? 0
        currentTime = requestedTime.isFinite ? max(0, requestedTime) : 0
        isPlaying = (data["isPlaying"] as? Bool) ?? false
        let requestedRate = (data["playbackRate"] as? Double) ?? 1
        playbackRate = requestedRate.isFinite && requestedRate > 0 ? requestedRate : 1

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback, options: [])
            try session.setActive(true)
        } catch {
            failStart(stage: "音频会话", error: error)
            return
        }

        var headers = (data["additionalData"] as? [String: Any])?["headers"] as? [String: String] ?? [:]
        if !headers.keys.contains(where: { $0.caseInsensitiveCompare("User-Agent") == .orderedSame }) {
            headers["User-Agent"] = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        }
        let asset = AVURLAsset(url: videoURL, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let item = AVPlayerItem(asset: asset)
        let player = AVPlayer(playerItem: item)
        self.player = player
        // 准备首帧时静音，只有系统确认进入 PiP 后才交出声音。
        player.isMuted = true
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        playerLayer = layer
        let width = min(320, window.bounds.width)
        let container = UIView(frame: CGRect(x: (window.bounds.width - width) / 2,
                                             y: window.safeAreaInsets.top + 20,
                                             width: width, height: width * 9 / 16))
        container.backgroundColor = .black
        container.layer.cornerRadius = 20
        container.layer.masksToBounds = true
        container.layer.addSublayer(layer)
        layer.frame = container.bounds
        window.addSubview(container)
        containerView = container

        guard let pip = AVPictureInPictureController(playerLayer: layer) else {
            failStart(stage: "创建控制器")
            return
        }
        pipController = pip
        pip.delegate = self
        notifyState("starting")

        // 整个请求（含加载和 seek）只有一个期限，早于 Dart 的 20 秒兜底。
        let timeout = DispatchWorkItem { [weak self, weak pip] in
            guard let self = self, let pip = pip, self.pipController === pip,
                  self.pendingStartResult != nil else { return }
            self.failStart(stage: "准备或启动超时")
        }
        startTimeoutWorkItem = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: timeout)

        // 等到 item ready 后再定位；首帧和系统可用性都满足后才请求 PiP。
        itemObservation = item.observe(\.status, options: [.initial, .new]) { [weak self, weak pip] _, _ in
            DispatchQueue.main.async {
                guard let self = self, let pip = pip, self.pipController === pip else { return }
                self.preparePlayer(pip: pip)
            }
        }
        layerObservation = layer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self, weak pip] _, _ in
            DispatchQueue.main.async {
                guard let self = self, let pip = pip, self.pipController === pip else { return }
                self.startIfReady(pip: pip)
            }
        }
        possibleObservation = pip.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self, weak pip] _, _ in
            DispatchQueue.main.async {
                guard let self = self, let pip = pip, self.pipController === pip else { return }
                self.startIfReady(pip: pip)
            }
        }
    }

    private func preparePlayer(pip: AVPictureInPictureController) {
        guard pendingStartResult != nil, let player = player, let item = player.currentItem else { return }
        if item.status == .failed {
            failStart(stage: "加载媒体", error: item.error)
            return
        }
        guard item.status == .readyToPlay, !seekStarted else { return }
        seekStarted = true
        let duration = item.duration.seconds
        // 长片不能裁剪到一小时；直播的 indefinite duration 不参与裁剪。
        let time = duration.isFinite && duration > 0 ? min(currentTime, duration) : currentTime
        player.seek(to: CMTime(seconds: time, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero) { [weak self, weak pip] completed in
            DispatchQueue.main.async {
                guard let self = self, let pip = pip, self.pipController === pip,
                      self.pendingStartResult != nil else { return }
                guard completed else {
                    self.failStart(stage: "定位播放进度")
                    return
                }
                self.seekCompleted = true
                // 主播放器已暂停；先渲染首帧，避免一边等 PiP 可用、一边等 PiP 成功才播放。
                self.player?.playImmediately(atRate: Float(self.playbackRate))
                self.startIfReady(pip: pip)
            }
        }
    }

    private func startIfReady(pip: AVPictureInPictureController) {
        guard pendingStartResult != nil, seekCompleted, !startRequested,
              player?.currentItem?.status == .readyToPlay,
              playerLayer?.isReadyForDisplay == true,
              pip.isPictureInPicturePossible else { return }
        startRequested = true
        pip.startPictureInPicture()
    }

    private func notifyState(_ state: String) {
        channel?.invokeMethod("onPictureInPictureStateChanged", arguments: ["state": state])
    }

    private func failStart(stage: String, error: Error? = nil) {
        // 仅记录阶段和错误码，不输出媒体地址、请求头或 NSError.userInfo。
        let nativeError = error as NSError?
        NSLog("[PiP] 启动失败：%@，错误域=%@，错误码=%ld，首帧=%d，可用=%d", stage,
              nativeError?.domain ?? "none", nativeError?.code ?? 0,
              playerLayer?.isReadyForDisplay == true ? 1 : 0,
              pipController?.isPictureInPicturePossible == true ? 1 : 0)
        cleanup()
        // failed 与正常退出 none 必须区分，否则 Flutter 会误报“播放器已恢复”。
        notifyState("failed")
    }

    private func keyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap { $0.windows }.first { $0.isKeyWindow }
    }

    func stopPictureInPicture(result: @escaping FlutterResult) {
        if let pip = pipController, pip.isPictureInPictureActive {
            pip.stopPictureInPicture()
        } else if pendingStartResult != nil {
            failStart(stage: "取消启动")
        } else {
            cleanup()
        }
        result(true)
    }

    func cleanupPictureInPicture(result: @escaping FlutterResult) {
        cleanup()
        result(true)
    }

    func cleanupForRetry() {
        cleanup()
    }

    func getCurrentPlaybackState() -> [String: Any] {
        ["currentTime": currentTime, "isPlaying": isPlaying, "playbackRate": playbackRate]
    }

    private func cancelStartupObservers() {
        startTimeoutWorkItem?.cancel()
        startTimeoutWorkItem = nil
        itemObservation?.invalidate()
        itemObservation = nil
        layerObservation?.invalidate()
        layerObservation = nil
        possibleObservation?.invalidate()
        possibleObservation = nil
    }

    func cleanup() {
        let pending = pendingStartResult
        pendingStartResult = nil
        let pip = pipController
        pipController = nil
        pip?.delegate = nil
        cancelStartupObservers()
        player?.pause()
        player?.currentItem?.cancelPendingSeeks()
        pip?.stopPictureInPicture()
        playerLayer?.player = nil
        playerLayer?.removeFromSuperlayer()
        playerLayer = nil
        player?.replaceCurrentItem(with: nil)
        player = nil
        containerView?.removeFromSuperview()
        containerView = nil
        seekStarted = false
        seekCompleted = false
        startRequested = false
        didStartPiP = false
        pending?(false)
    }
}

extension PictureInPictureManager: AVPictureInPictureControllerDelegate {
    func pictureInPictureControllerWillStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        guard pipController === pictureInPictureController else { return }
        notifyState("starting")
    }

    func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        guard pipController === pictureInPictureController, pendingStartResult != nil else { return }
        didStartPiP = true
        cancelStartupObservers()
        player?.rate = isPlaying ? Float(playbackRate) : 0
        player?.isMuted = false
        containerView?.isHidden = true
        notifyState("active")
        let pending = pendingStartResult
        pendingStartResult = nil
        pending?(true)
    }

    func pictureInPictureControllerWillStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        guard pipController === pictureInPictureController, didStartPiP else { return }
        if let player = player {
            let position = player.currentTime().seconds
            if position.isFinite { currentTime = max(0, position) }
            isPlaying = player.rate > 0 && player.error == nil
            if player.rate > 0 { playbackRate = Double(player.rate) }
        }
        notifyState("stopping")
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        guard pipController === pictureInPictureController, didStartPiP else { return }
        let playbackState = getCurrentPlaybackState()
        cleanup()
        // 原生已停止后再交还播放权，避免恢复时出现重叠声音。
        channel?.invokeMethod("onPlaybackStateChanged", arguments: playbackState)
        notifyState("none")
    }

    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                    failedToStartPictureInPictureWithError error: Error) {
        guard pipController === pictureInPictureController else { return }
        failStart(stage: "系统启动", error: error)
    }

    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
                                    restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
        completionHandler(pipController === pictureInPictureController && containerView?.window != nil)
    }
}
