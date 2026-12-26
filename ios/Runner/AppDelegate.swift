import Flutter
import UIKit
import UserNotifications
import alarm
import os

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Foreground presentation of local notifications (reminders, alarms).
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    // Lets the alarm plugin re-check scheduled alarms from background fetch.
    SwiftAlarmPlugin.registerBackgroundTasks()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NoteItDevice") {
      DeviceInfoChannel.register(messenger: registrar.messenger())
      LaunchActions.register(messenger: registrar.messenger())
    }
  }
}

/// Exposes physical memory and the app's currently available memory budget
/// (os_proc_available_memory) so AI models are only loaded when they fit.
enum DeviceInfoChannel {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "noteit/device", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "memoryInfo":
        result(memoryInfo())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  static func memoryInfo() -> [String: Any] {
    let info = ProcessInfo.processInfo
    var model = "iPhone"
    var systemInfo = utsname()
    uname(&systemInfo)
    model = withUnsafePointer(to: &systemInfo.machine) {
      $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(validatingCString: $0) ?? model }
    }
    return [
      "platform": "ios",
      "totalBytes": Int64(info.physicalMemory),
      "availableBytes": Int64(os_proc_available_memory()),
      "lowPowerMode": info.isLowPowerModeEnabled,
      "thermalState": info.thermalState.rawValue,
      "is64Bit": true,
      "cores": info.activeProcessorCount,
      "model": model,
    ]
  }
}
