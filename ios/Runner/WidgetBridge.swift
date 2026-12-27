import Flutter
import UIKit
import WidgetKit

/// Writes what the home and lock screen widgets show into the App Group and asks the system to redraw them.
///
///   channel `spotter/widgets`   write{json, images{name: png}} → true when it was written
final class WidgetBridge {
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/widgets", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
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
