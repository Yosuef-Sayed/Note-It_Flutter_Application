import Flutter
import LocalAuthentication
import UIKit
import UserNotifications
import alarm
import flutter_local_notifications
import flutter_timezone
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
    Self.keepModelsOutOfBackups()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// AI models can be downloaded again. Backing gigabytes of them up to iCloud
  /// would fill people's storage, and Apple rejects apps that do.
  private static func keepModelsOutOfBackups() {
    let files = FileManager.default
    guard let support = files.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
    for name in ["models", "warm"] {
      var dir = support.appendingPathComponent(name, isDirectory: true)
      try? files.createDirectory(at: dir, withIntermediateDirectories: true)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try? dir.setResourceValues(values)
    }
  }

  /// iOS stops the app moments after a button on a notification is pressed.
  /// This asks for the seconds it takes to start and save the change.
  private static func stayAwake() {
    let app = UIApplication.shared
    var task = UIBackgroundTaskIdentifier.invalid
    func end() {
      guard task != .invalid else { return }
      app.endBackgroundTask(task)
      task = .invalid
    }
    task = app.beginBackgroundTask { end() }
    DispatchQueue.main.asyncAfter(deadline: .now() + 15) { end() }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // A button on a notification runs in an engine of its own. It gets only
    // what it needs: the others belong to the app that is on screen.
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      AppDelegate.stayAwake()
      FlutterLocalNotificationsPlugin.register(with: registry.registrar(forPlugin: "FlutterLocalNotificationsPlugin")!)
      FlutterTimezonePlugin.register(with: registry.registrar(forPlugin: "FlutterTimezonePlugin")!)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NautaDevice") {
      DeviceInfoChannel.register(messenger: registrar.messenger())
      LaunchActions.register(messenger: registrar.messenger())
      PrivacyShield.register(messenger: registrar.messenger())
      WidgetChannel.register(messenger: registrar.messenger())
    }
  }
}

/// Covers the app while private notes are open and it isn't in front, so the
/// app switcher has nothing to show.
final class PrivacyShield {
  private static let shared = PrivacyShield()
  private var privateOpen = false, appLocks = false
  private var on: Bool { privateOpen || appLocks }
  private var cover: UIView?

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nauta/system", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "deviceLock":
        result(DeviceLock.info())
      case "askDeviceLock":
        let arguments = call.arguments as? [String: Any] ?? [:]
        DeviceLock.ask(
          reason: arguments["title"] as? String ?? "",
          biometrics: arguments["biometrics"] as? Bool ?? true,
          answer: result)
      case "openLockSettings":
        // Settings has no public link to the passcode page; the app's own page
        // is where Face ID is allowed.
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return result(false) }
        UIApplication.shared.open(url) { result($0) }
      case "shieldScreen":
        shared.privateOpen = call.arguments as? Bool ?? false
        result(nil)
      case "shieldPreview":
        shared.appLocks = call.arguments as? Bool ?? false
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    let center = NotificationCenter.default
    center.addObserver(shared, selector: #selector(hide), name: UIApplication.willResignActiveNotification, object: nil)
    center.addObserver(shared, selector: #selector(show), name: UIApplication.didBecomeActiveNotification, object: nil)
  }

  @objc private func hide() {
    guard on, cover == nil else { return }
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard let window = scenes.flatMap({ $0.windows }).first(where: { $0.isKeyWindow }) else { return }
    let view = UIVisualEffectView(effect: UIBlurEffect(style: .systemThickMaterial))
    view.frame = window.bounds
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    window.addSubview(view)
    cover = view
  }

  @objc private func show() {
    cover?.removeFromSuperview()
    cover = nil
  }
}

/// The device's own lock: what it offers, and asking for it. The system shows
/// the prompt and checks the person; the app only hears whether it was them.
enum DeviceLock {
  static func info() -> [String: Any] {
    let context = LAContext()
    var error: NSError?
    let secure = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    let ready = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    let biometric: String
    if ready {
      biometric = "ready"
    } else {
      switch (error as? LAError)?.code {
      case .biometryNotEnrolled, .passcodeNotSet: biometric = "notSetUp"
      case .biometryLockout: biometric = "busy"
      // The sensor is there, but the person didn't allow it for this app.
      case .biometryNotAvailable where context.biometryType != .none: biometric = "denied"
      default: biometric = "missing"
      }
    }
    return [
      "secure": secure,
      "biometric": biometric,
      "fingerprint": context.biometryType == .touchID,
      "face": context.biometryType == .faceID,
      "keys": secure,
    ]
  }

  /// The passcode always works too, so a face that isn't recognised never
  /// locks anybody out.
  static func ask(reason: String, biometrics: Bool, answer: @escaping FlutterResult) {
    let context = LAContext()
    var error: NSError?
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
      return answer((error as? LAError)?.code == .passcodeNotSet ? "none" : "failed")
    }
    let done: (Bool, Error?) -> Void = { ok, error in
      DispatchQueue.main.async { answer(ok ? "ok" : word(for: error)) }
    }
    if biometrics {
      context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason, reply: done)
    } else if let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlocked, .devicePasscode, nil) {
      context.evaluateAccessControl(access, operation: .useItem, localizedReason: reason, reply: done)
    } else {
      answer("failed")
    }
  }

  private static func word(for error: Error?) -> String {
    switch (error as? LAError)?.code {
    case .userCancel, .appCancel, .systemCancel, .userFallback: return "cancelled"
    case .biometryLockout: return "lockedOut"
    case .passcodeNotSet: return "none"
    default: return "failed"
    }
  }
}

/// Exposes physical memory and the app's currently available memory budget
/// (os_proc_available_memory) so AI models are only loaded when they fit.
enum DeviceInfoChannel {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nauta/device", binaryMessenger: messenger)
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
