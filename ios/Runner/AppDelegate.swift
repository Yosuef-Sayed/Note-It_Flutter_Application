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

  private static func sysctl(_ name: String) -> Int {
    var value: Int32 = 0
    var size = MemoryLayout<Int32>.size
    return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : 0
  }

  /// Performance cores (perflevel0); 0 when the system doesn't say.
  static func fastCores() -> Int { sysctl("hw.perflevel0.logicalcpu") }

  /// Matrix multiply came with the A15, dot product with the A13.
  static func cpuClass() -> String {
    if sysctl("hw.optional.arm.FEAT_I8MM") == 1 { return "fast" }
    return sysctl("hw.optional.arm.FEAT_DotProd") == 1 ? "modern" : "basic"
  }

  static func freeStorage() -> Int64 {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    return values?.volumeAvailableCapacityForImportantUsage ?? 0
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
      "fastCores": fastCores(),
      "cpuClass": cpuClass(),
      "freeStorageBytes": freeStorage(),
      "model": model,
    ]
  }
}
