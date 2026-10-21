import AVKit
import Flutter
import UIKit

public final class SwiftFlutterToAirplayPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    registrar.register(
      AirPlayRoutePickerFactory(messenger: registrar.messenger()),
      withId: "airplay_route_picker_view"
    )
  }
}

private final class AirPlayRoutePickerFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    AirPlayRoutePickerPlatformView(
      frame: frame,
      viewId: viewId,
      arguments: args as? [String: Any] ?? [:],
      messenger: messenger
    )
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

private final class AirPlayRoutePickerPlatformView: NSObject, FlutterPlatformView {
  private let routePicker: AVRoutePickerView
  private let pickerDelegate: AirPlayRoutePickerDelegate

  init(
    frame: CGRect,
    viewId: Int64,
    arguments: [String: Any],
    messenger: FlutterBinaryMessenger
  ) {
    routePicker = AVRoutePickerView(frame: frame)
    pickerDelegate = AirPlayRoutePickerDelegate(viewId: viewId, messenger: messenger)
    super.init()
    routePicker.prioritizesVideoDevices = arguments["prioritizesVideoDevices"] as? Bool ?? true
    routePicker.tintColor = Self.color(arguments["tintColor"])
    routePicker.activeTintColor = Self.color(arguments["activeTintColor"])
    routePicker.backgroundColor = Self.color(arguments["backgroundColor"]) ?? .clear
    routePicker.delegate = pickerDelegate
  }

  func view() -> UIView { routePicker }

  private static func color(_ value: Any?) -> UIColor? {
    guard let values = value as? [String: NSNumber] else { return nil }
    return UIColor(
      red: CGFloat(truncating: values["red"] ?? 0),
      green: CGFloat(truncating: values["green"] ?? 0),
      blue: CGFloat(truncating: values["blue"] ?? 0),
      alpha: CGFloat(truncating: values["alpha"] ?? 1)
    )
  }
}

private final class AirPlayRoutePickerDelegate: NSObject, AVRoutePickerViewDelegate {
  private let channel: FlutterMethodChannel

  init(viewId: Int64, messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "flutter_to_airplay#\(viewId)",
      binaryMessenger: messenger
    )
  }

  func routePickerViewWillBeginPresentingRoutes(_ routePickerView: AVRoutePickerView) {
    channel.invokeMethod("onShowPickerView", arguments: nil)
  }

  func routePickerViewDidEndPresentingRoutes(_ routePickerView: AVRoutePickerView) {
    channel.invokeMethod("onClosePickerView", arguments: nil)
  }
}
