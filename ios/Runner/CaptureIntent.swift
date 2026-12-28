import AppIntents
import Flutter
import Foundation

/// "Start Voice Capture" - available in the Shortcuts app, Siri, Spotlight
/// and assignable to the Action Button on supported iPhones. iOS requires
/// the app to be in the foreground to start microphone capture, so the
/// intent opens Nauta and hands it the action; recording starts there.
@available(iOS 16.0, *)
struct StartCaptureIntent: AppIntent {
  static var title: LocalizedStringResource = "Start Voice Capture"
  static var description = IntentDescription("Opens نوتة and starts recording a voice capture.")
  static var openAppWhenRun: Bool = true

  @MainActor
  func perform() async throws -> some IntentResult {
    LaunchActions.queue("capture")
    return .result()
  }
}

@available(iOS 16.0, *)
struct NautaShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: StartCaptureIntent(),
      phrases: [
        "Capture with \(.applicationName)",
        "Start a voice note in \(.applicationName)",
      ],
      shortTitle: "Voice Capture",
      systemImageName: "mic.fill"
    )
  }
}

/// Bridges OS entry points to Flutter over the `nauta/launch` channel
/// (same contract as Android: `consumeLaunchAction` / `launchAction`).
enum LaunchActions {
  private static let key = "nauta.pendingLaunchAction"
  private static var channel: FlutterMethodChannel?
  /// Set once Dart has asked for the first action; before that nobody listens.
  private static var listening = false

  static func queue(_ action: String) {
    if let channel, listening {
      channel.invokeMethod("launchAction", arguments: action)
    } else {
      UserDefaults.standard.set(action, forKey: key)
    }
  }

  static func consume() -> String? {
    let v = UserDefaults.standard.string(forKey: key)
    UserDefaults.standard.removeObject(forKey: key)
    return v
  }

  static func register(messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "nauta/launch", binaryMessenger: messenger)
    c.setMethodCallHandler { call, result in
      if call.method == "consumeLaunchAction" {
        listening = true
        result(consume())
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    channel = c
  }
}
