import Flutter
import WidgetKit

/// Hands what the widgets show over to them (`nauta/widgets`).
enum WidgetChannel {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nauta/widgets", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "publish":
        let json = call.arguments as? String ?? ""
        DispatchQueue.global(qos: .utility).async {
          do {
            try WidgetStore.save(json)
            WidgetCenter.shared.reloadAllTimelines()
            DispatchQueue.main.async { result(nil) }
          } catch {
            DispatchQueue.main.async {
              result(FlutterError(code: "widgets", message: "The widgets' file can't be written.", details: nil))
            }
          }
        }
      case "canPin":
        // iOS adds widgets from the home screen only.
        result(false)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
