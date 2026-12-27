import Foundation

/// What the app wrote for the widgets (see `widget_data.dart`): the next days,
/// worked out and worded, so a widget is right without the app running.
///
/// Part of both the app, which saves it, and the widgets, which read it.
struct WidgetData: Decodable {
  struct Palette: Decodable {
    let background, ink, soft, line, accent, onAccent, warning, danger: UInt32
  }

  struct Item: Decodable, Identifiable {
    let id, title, when, kind: String
    let streak: String?
    let priority: Int
    let done, late: Bool
  }

  struct Stats: Decodable {
    /// yyyy-MM-dd, which also sorts by date.
    let date: String
    let letter: String
    let done, focus: Int
  }

  struct Day: Decodable {
    fileprivate(set) var date: String
    let letter, weekday, short, title, summary: String
    let day, open, total, done, focus: Int
    let items, next: [Item]

    var stats: Stats { Stats(date: date, letter: letter, done: done, focus: focus) }
    var progress: Double { total == 0 ? 0 : Double(total - open) / Double(total) }
  }

  let version: Int
  let rtl, pro: Bool
  let light, dark: Palette
  let labels: [String: String]
  let past: [Stats]
  private(set) var days: [Day]

  func label(_ key: String) -> String { labels[key] ?? "" }

  /// Nil when the app hasn't been opened for two weeks.
  func day(on date: Date) -> Day? {
    let key = Self.key(date)
    return days.first { $0.date == key }
  }

  /// Shows the first day as today's. For the samples in the widget gallery.
  mutating func moveToToday() {
    guard !days.isEmpty else { return }
    days[0].date = Self.key(.now)
  }

  /// The seven days up to [date], oldest first.
  func week(until date: Date) -> [Stats] {
    let key = Self.key(date)
    return Array((past + days.map(\.stats)).filter { $0.date <= key }.suffix(7))
  }

  /// Always in the Gregorian calendar, whatever the phone uses.
  static func key(_ date: Date) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", locale: Locale(identifier: "en_US_POSIX"), c.year!, c.month!, c.day!)
  }
}

enum WidgetStore {
  static let group = "group.com.codejoint.noteit"
  private static let version = 1

  private static var file: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
      .appendingPathComponent("widgets.json")
  }

  /// Readable after the first unlock, so widgets can refresh while the phone
  /// is locked; never before.
  static func save(_ json: String) throws {
    guard let file else { throw CocoaError(.fileNoSuchFile) }
    try Data(json.utf8).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }

  static func load() -> WidgetData? {
    guard let file, let data = try? Data(contentsOf: file) else { return nil }
    return decode(data)
  }

  static func decode(_ data: Data) -> WidgetData? {
    guard let value = try? JSONDecoder().decode(WidgetData.self, from: data), value.version == version else {
      return nil
    }
    return value
  }
}
