import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var pictureInPictureManager: PictureInPictureManager?
  private var shortplayResumeCardBridge: ShortplayResumeCardBridge?
  
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // UIScene 启动时通过引擎初始化通道，不依赖 AppDelegate 的窗口。
    setupPictureInPicture(messenger: engineBridge.applicationRegistrar.messenger())
    shortplayResumeCardBridge = ShortplayResumeCardBridge(
      messenger: engineBridge.applicationRegistrar.messenger())
  }

  private func setupPictureInPicture(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "zhenhe/pip",
      binaryMessenger: messenger
    )
    
    pictureInPictureManager = PictureInPictureManager()
    pictureInPictureManager?.setMethodChannel(channel)
    
    channel.setMethodCallHandler { [weak self] (call, result) in
      self?.handleMethodCall(call: call, result: result)
    }
  }
  
  private func handleMethodCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let manager = pictureInPictureManager else {
      result(FlutterMethodNotImplemented)
      return
    }
    
    switch call.method {
    case "testCommunication":
      result(true)
      
    case "isPictureInPictureSupported":
      result(manager.isPictureInPictureSupported())
      
    case "isPictureInPictureRunning":
      result(manager.isPictureInPictureRunning())
      
    case "startPictureInPicture":
      guard let data = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      manager.startPictureInPicture(data: data, result: result)
      
    case "stopPictureInPicture":
      manager.stopPictureInPicture(result: result)
      
    case "cleanupPictureInPicture":
      manager.cleanupPictureInPicture(result: result)
      
    case "cleanupForRetry":
      manager.cleanupForRetry()
      result(true)
      
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
