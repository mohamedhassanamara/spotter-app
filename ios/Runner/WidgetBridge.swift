import Flutter
import UIKit
import WidgetKit

/// Writes what the home and lock screen widgets show into the App Group and asks the system to redraw them.
///
///   channel `spotter/widgets`   write{json, images{name: png}} → true when it was written
///                               link → the place a tapped widget asked for ("/workout"), once; `opened` is called when there is one
final class WidgetBridge {
  private let channel: FlutterMethodChannel
  private static weak var current: WidgetBridge?
  private static var link: String?

  /// A widget was tapped (spotterbeta://app/workout). The app may still be starting, so the place waits until it is asked for.
  static func open(_ contexts: Set<UIOpenURLContext>) {
    guard let url = contexts.first(where: { $0.url.scheme == "spotterbeta" })?.url else { return }
    link = url.path
    current?.channel.invokeMethod("opened", arguments: nil)
  }

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/widgets", binaryMessenger: messenger)
    WidgetBridge.current = self
    channel.setMethodCallHandler { call, result in
      if call.method == "link" {
        result(WidgetBridge.link)
        WidgetBridge.link = nil
        return
      }
      guard call.method == "write", let args = call.arguments as? [String: Any], let json = args["json"] as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let folder = SpotterWidgetData.folder else { result(false); return }
      do {
        for (name, png) in args["images"] as? [String: FlutterStandardTypedData] ?? [:] {
          try png.data.write(to: folder.appendingPathComponent(name), options: .atomic)
        }
        try Data(json.utf8).write(to: folder.appendingPathComponent(SpotterWidgetData.file), options: .atomic)
        WidgetCenter.shared.reloadAllTimelines()
        result(true)
      } catch {
        result(false)
      }
    }
  }
}
