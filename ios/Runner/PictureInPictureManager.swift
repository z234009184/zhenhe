import AVKit
import Flutter

class PictureInPictureManager: NSObject {
    private var channel: FlutterMethodChannel?
    private var player: AVPlayer?
    private var pipController: AVPictureInPictureController?
    private var currentTime: Double = 0.0
    private var isPlaying: Bool = false
    private var playbackRate: Double = 1.0
    private var containerView: UIView?
    private var playerLayer: AVPlayerLayer?
    private var pendingStartResult: FlutterResult?
    private var startTimeoutWorkItem: DispatchWorkItem?
    private var didStartPiP: Bool = false
    
    // 全局画中画状态
    func setMethodChannel(_ channel: FlutterMethodChannel) {
        self.channel = channel
    }
    
    func isPictureInPictureSupported() -> Bool {
        return AVPictureInPictureController.isPictureInPictureSupported()
    }
    
    // 检查画中画是否正在运行
    func isPictureInPictureRunning() -> Bool {
        return pipController?.isPictureInPictureActive == true
    }
    
    // MARK: - 启动画中画
    func startPictureInPicture(data: [String: Any], result: @escaping FlutterResult) {
        guard let rawUrlString = data["videoUrl"] as? String else {
            result(false)
            return
        }
        let trimmedUrlString = rawUrlString.trimmingCharacters(in: .whitespacesAndNewlines)
        // 若直接构造失败，尝试进行百分号编码（主要覆盖路径/查询中的特殊字符）
        func encoded(_ s: String) -> String {
            let allowed = CharacterSet.urlFragmentAllowed
                .union(.urlHostAllowed)
                .union(.urlPathAllowed)
                .union(.urlQueryAllowed)
                .union(.urlUserAllowed)
            return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
        }
        let candidate1 = trimmedUrlString
        let candidate2 = encoded(trimmedUrlString)
        let finalString = URL(string: candidate1) != nil ? candidate1 : candidate2
        guard let videoUrl = URL(string: finalString) else {
            result(false)
            return
        }
        
        // 获取播放状态
        currentTime = (data["currentTime"] as? Double) ?? 0.0
        isPlaying = (data["isPlaying"] as? Bool) ?? false
        playbackRate = (data["playbackRate"] as? Double) ?? 1.0
        
        // 先清理之前的资源，确保重新开始
        cleanup()
        
        // 配置音频会话，确保后台播放与渲染
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback, options: [])
            try session.setActive(true)
        } catch {}

        // 组装可选 Header（优先使用 Flutter 传入的 additionalData.headers）
        var httpHeaders: [String: String] = [:]
        if let additional = data["additionalData"] as? [String: Any],
           let headers = additional["headers"] as? [String: String] {
            httpHeaders = headers
        }
        if httpHeaders["User-Agent"] == nil {
            httpHeaders["User-Agent"] = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        }
        

        // 使用 AVURLAsset + Header 创建播放器
        let asset = AVURLAsset(url: videoUrl, options: ["AVURLAssetHTTPHeaderFieldsKey": httpHeaders])
        let item = AVPlayerItem(asset: asset)
        player = AVPlayer(playerItem: item)
        guard let player = player else {
            result(false)
            return
        }
        player.automaticallyWaitsToMinimizeStalling = false
        
        // 创建AVPlayerLayer
        let playerLayer = AVPlayerLayer(player: player)
        playerLayer.videoGravity = .resizeAspectFill
        self.playerLayer = playerLayer
        
        // 创建画中画控制器
        guard let pipController = AVPictureInPictureController(playerLayer: playerLayer) else {
            result(false)
            return
        }
        
        self.pipController = pipController
        pipController.delegate = self
        
        // 创建容器视图并添加到主窗口（优先使用 Flutter 传入的全屏坐标 frame）
        let defaultWidth = 320.0
        let defaultHeight = 150.0
        let initialFrame = CGRect(
            x: (UIScreen.main.bounds.width - defaultWidth) * 0.5,
            y: ((keyWindow()?.safeAreaInsets.top ?? 20) + 20.0),
            width: defaultWidth,
            height: defaultHeight
        )
        // 撤销从 Flutter 传 frame 的逻辑，始终使用默认居中尺寸
        
        containerView = UIView(frame: initialFrame)
        containerView?.backgroundColor = UIColor.black
        containerView?.layer.cornerRadius = 20;
        containerView?.layer.masksToBounds = true;
        containerView?.layer.addSublayer(playerLayer)
        playerLayer.frame = containerView!.bounds
        
        if let window = keyWindow() {
            window.addSubview(containerView!)
            // 保持容器对系统可见，确保尽快渲染首帧
            containerView?.isHidden = false
            containerView?.alpha = 1.0
        } else {
            if let window = UIApplication.shared.windows.first {
                window.addSubview(containerView!)
                containerView?.isHidden = false
                containerView?.alpha = 1.0
            } else {}
        }
        
        // 设置播放时间并开始播放
        let safeTime = min(currentTime, 3600.0)
        let seekTime = CMTime(seconds: safeTime, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        
        player.seek(to: seekTime) { [weak self] completed in
            guard let self = self else {
                result(false)
                return
            }
            // 等待播放器准备就绪后启动画中画
            self.waitForPlayerReady(pipController: pipController, result: result)
        }
    }
    
    // MARK: - 等待播放器准备就绪
    private func waitForPlayerReady(pipController: AVPictureInPictureController, result: @escaping FlutterResult) {
        var attempts = 0
        let maxAttempts = 24 // 最多尝试24次，每次间隔0.5秒，总共12秒
        
        func checkReady() {
            attempts += 1
            let isPossible = pipController.isPictureInPicturePossible
            let isActive = pipController.isPictureInPictureActive
            
            let itemStatus = self.player?.currentItem?.status
            let timeControl = self.player?.timeControlStatus
            let waitingReason = self.player?.reasonForWaitingToPlay?.rawValue ?? "nil"
            func statusDesc(_ s: AVPlayerItem.Status?) -> String {
                switch s {
                case .some(.unknown): return "unknown"
                case .some(.readyToPlay): return "readyToPlay"
                case .some(.failed): return "failed"
                default: return String(describing: s)
                }
            }
            func timeCtrlDesc(_ t: AVPlayer.TimeControlStatus?) -> String {
                switch t {
                case .some(.paused): return "paused"
                case .some(.waitingToPlayAtSpecifiedRate): return "waiting"
                case .some(.playing): return "playing"
                default: return String(describing: t)
                }
            }
            let layerReady = self.playerLayer?.isReadyForDisplay ?? false
            let containerHidden = self.containerView?.isHidden ?? true
            let containerAlpha = self.containerView?.alpha ?? 0
            let windowDesc = String(describing: self.containerView?.window)
            
            if itemStatus == .failed {
                self.cleanup()
                self.channel?.invokeMethod("onPictureInPictureStateChanged", arguments: ["state": "none"])
                result(false)
                return
            }
            
            if isPossible && !isActive {
                // 画中画可用，启动画中画
                self.didStartPiP = false
                self.pendingStartResult = result
                // 设置超时看门狗（3秒未收到 didStart 则失败）
                self.startTimeoutWorkItem?.cancel()
                let work = DispatchWorkItem { [weak self] in
                    guard let self = self else { return }
                    if self.didStartPiP == false {
                        self.pendingStartResult?(false)
                        self.pendingStartResult = nil
                        self.cleanup()
                        self.channel?.invokeMethod("onPictureInPictureStateChanged", arguments: ["state": "none"])
                    }
                }
                self.startTimeoutWorkItem = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: work)
                pipController.startPictureInPicture()
            } else if attempts < maxAttempts {
                // 继续等待
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    checkReady()
                }
            } else {
                // 超时，画中画不可用
                cleanup()
                self.channel?.invokeMethod("onPictureInPictureStateChanged", arguments: ["state": "none"])
                result(false)
            }
        }
        
        // 开始检查
        checkReady()
    }

    // MARK: - 获取 keyWindow（更可靠）
    private func keyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
        for scene in scenes {
            if let key = scene.windows.first(where: { $0.isKeyWindow }) {
                return key
            }
        }
        // 兜底
        return UIApplication.shared.windows.first(where: { $0.isKeyWindow })
    }
    
    // MARK: - 停止画中画
    func stopPictureInPicture(result: @escaping FlutterResult) {
        pipController?.stopPictureInPicture()
        result(true)
    }
    
    // MARK: - 清理画中画资源
    func cleanupPictureInPicture(result: @escaping FlutterResult) {
        cleanup()
        result(true)
    }
    
    // MARK: - 清理画中画资源（保留容器视图）
    func cleanupForRetry() {
        // 停止画中画
        if let pipController = pipController {
            pipController.stopPictureInPicture()
        }
        
        // 暂停播放器
        player?.pause()
        
        // 清理播放器和控制器，但保留容器视图
        player = nil
        pipController = nil
    }
    
    // MARK: - 获取当前播放状态
    func getCurrentPlaybackState() -> [String: Any] {
        return [
            "currentTime": currentTime,
            "isPlaying": isPlaying,
            "playbackRate": playbackRate
        ]
    }
    
    // MARK: - 清理资源
    func cleanup() {
        
        // 停止画中画
        if let pipController = pipController {
            pipController.stopPictureInPicture()
        }
        
        // 暂停播放器
        player?.pause()
        
        // 移除容器视图
        containerView?.removeFromSuperview()
        containerView = nil
        
        // 清理资源
        player = nil
        pipController = nil
    }
}

// MARK: - AVPictureInPictureControllerDelegate
extension PictureInPictureManager: AVPictureInPictureControllerDelegate {
    func pictureInPictureControllerWillStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        channel?.invokeMethod("onPictureInPictureStateChanged", arguments: ["state": "starting"])
    }
    
    func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        // 设置全局画中画状态
        channel?.invokeMethod("onPictureInPictureStateChanged", arguments: ["state": "active"])
        // 收到 didStart，判定启动成功
        didStartPiP = true
        startTimeoutWorkItem?.cancel()
        startTimeoutWorkItem = nil
        pendingStartResult?(true)
        pendingStartResult = nil
        // 在 PiP 真正启动后再开始播放，避免只有声音无画面
        player?.play()
        // 启动成功后再隐藏容器
        containerView?.isHidden = true
        containerView?.alpha = 0.0
    }
    
    func pictureInPictureControllerWillStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        // 在画中画即将停止时获取播放状态，此时AVPlayer仍然可用
        if let player = player {
            currentTime = CMTimeGetSeconds(player.currentTime())
            // 使用更准确的方式判断播放状态
            isPlaying = player.rate > 0 && player.error == nil
            playbackRate = Double(player.rate)
        }
        
        // 先通知Flutter播放状态变化（在画中画停止前）
        let playbackState = getCurrentPlaybackState()
        channel?.invokeMethod("onPlaybackStateChanged", arguments: playbackState)
        channel?.invokeMethod("onPictureInPictureStateChanged", arguments: ["state": "stopping"])
    }
    
    func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        // 画中画已完全停止，通知状态变化
        channel?.invokeMethod("onPictureInPictureStateChanged", arguments: ["state": "none"])
        // 延迟清理资源，确保状态通知完成
        cleanup()
    }
    
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) {
        channel?.invokeMethod("onPictureInPictureStateChanged", arguments: ["state": "stopping"])
        // 启动失败，清理、回调 false
        startTimeoutWorkItem?.cancel()
        startTimeoutWorkItem = nil
        pendingStartResult?(false)
        pendingStartResult = nil
        cleanup()
    }
}
