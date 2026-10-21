import Flutter
import UIKit

// 先缓存冷启动点击，再让 Flutter 原有 Scene 链路初始化引擎并通知所有插件。
@objc class ShortplaySceneDelegate: FlutterSceneDelegate {
  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                      options connectionOptions: UIScene.ConnectionOptions) {
    for context in connectionOptions.urlContexts { receive(context.url) }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    for context in URLContexts { receive(context.url) }
    super.scene(scene, openURLContexts: URLContexts)
  }

  private func receive(_ url: URL) {
    guard let token = ShortplayResumeLink.token(from: url),
      ShortplayResumeCardBridge.clicks.receive(token: token) else { return }
    NotificationCenter.default.post(name: .shortplayResumeClick, object: token)
  }
}
