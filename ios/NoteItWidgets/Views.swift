import SwiftUI
import WidgetKit

// MARK: - The sheet every widget is drawn on

/// The data of one day in the colours of one theme.
struct SheetData {
  let data: WidgetData
  let today: WidgetData.Day
  let week: [WidgetData.Stats]
  let colors: WidgetData.Palette

  func label(_ key: String) -> String { data.label(key) }
}

struct Sheet<Content: View>: View {
  let page: Page
  let link: String
  @ViewBuilder let content: (SheetData) -> Content
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    if let data = page.data, let today = data.day(on: page.date) {
      let colors = scheme == .dark ? data.dark : data.light
      content(SheetData(data: data, today: today, week: data.week(until: page.date), colors: colors))
        .environment(\.layoutDirection, data.rtl ? .rightToLeft : .leftToRight)
        .widgetURL(url(link))
        .paper(Color(colors.background))
    } else {
      // Nothing written yet, or too long ago to be true.
      Text("widget_start")
        .font(.footnote)
        .multilineTextAlignment(.center)
        .padding()
        .widgetURL(url("today"))
        .paper(Color(.systemBackground))
    }
  }
}

func url(_ link: String) -> URL { URL(string: "noteit://open/\(link)")! }

extension View {
  /// The background, in the way each system version wants it.
  @ViewBuilder func paper(_ color: Color) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(color, for: .widget)
    } else {
      frame(maxWidth: .infinity, maxHeight: .infinity).background(color)
    }
  }
}

extension Color {
  init(_ argb: UInt32) {
    self.init(
      .sRGB,
      red: Double(argb >> 16 & 0xFF) / 255,
      green: Double(argb >> 8 & 0xFF) / 255,
      blue: Double(argb & 0xFF) / 255,
      opacity: Double(argb >> 24) / 255
    )
  }
}

// MARK: - Parts

struct Ring: View {
  let progress: Double
  let colors: WidgetData.Palette
  let width: CGFloat

  var body: some View {
    ZStack {
      Circle().stroke(Color(colors.line), lineWidth: width)
      Circle()
        .trim(from: 0, to: progress)
        .stroke(Color(colors.accent), style: StrokeStyle(lineWidth: width, lineCap: .round))
        .rotationEffect(.degrees(-90))
        .widgetAccentable()
    }
    .padding(width / 2)
    // Clockwise in both languages, as clocks go.
    .environment(\.layoutDirection, .leftToRight)
  }
}

struct Heading: View {
  let sheet: SheetData
  var narrow = false
  var ring = true

  var body: some View {
    HStack(spacing: 10) {
      Text(verbatim: "\(sheet.today.day)")
        .font(.system(size: 34, weight: .bold, design: .rounded))
        .foregroundStyle(Color(sheet.colors.accent))
        .widgetAccentable()
      VStack(alignment: .leading, spacing: 1) {
        Text(verbatim: narrow ? sheet.today.short : sheet.today.weekday)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(Color(sheet.colors.ink))
        Text(verbatim: sheet.today.summary)
          .font(.caption)
          .foregroundStyle(Color(sheet.colors.soft))
      }
      .lineLimit(1)
      Spacer(minLength: 0)
      if ring && !narrow {
        Ring(progress: sheet.today.progress, colors: sheet.colors, width: 5).frame(width: 34, height: 34)
      }
    }
    .accessibilityElement(children: .combine)
  }
}

struct Row: View {
  static let height: CGFloat = 27
  let item: WidgetData.Item
  let sheet: SheetData
  /// Leaves the time out, so the name has room.
  var brief = false

  private var symbol: String {
    if item.done { return "checkmark.circle.fill" }
    switch item.kind {
    case "event": return "calendar"
    case "routine": return "repeat"
    default: return "circle"
    }
  }

  private var mark: UInt32 {
    if item.done { return sheet.colors.soft }
    switch item.priority {
    case 3: return sheet.colors.danger
    case 2: return sheet.colors.warning
    default: return sheet.colors.accent
    }
  }

  var body: some View {
    let time = item.when.isEmpty ? item.streak ?? "" : item.when
    Link(destination: url("task/\(item.id)")) {
      HStack(spacing: 8) {
        Image(systemName: symbol)
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(Color(mark))
          .frame(width: 17)
        Text(verbatim: item.title)
          .font(.footnote)
          .foregroundStyle(Color(item.done ? sheet.colors.soft : sheet.colors.ink))
          .privacySensitive()
        Spacer(minLength: 4)
        if !brief && !time.isEmpty {
          Text(verbatim: time)
            .font(.caption2)
            .foregroundStyle(Color(item.late ? sheet.colors.danger : sheet.colors.soft))
            .layoutPriority(1)
        }
      }
      .lineLimit(1)
      .frame(height: Self.height)
    }
  }
}

struct Week: View {
  let sheet: SheetData
  var height: CGFloat = 40

  var body: some View {
    let most = max(sheet.week.map(\.done).max() ?? 0, 1)
    HStack(alignment: .bottom, spacing: 0) {
      ForEach(sheet.week, id: \.date) { day in
        let isToday = day.date == sheet.today.date
        VStack(spacing: 4) {
          Capsule()
            .fill(Color(sheet.colors.accent).opacity(isToday ? 1 : 0.45))
            // An empty day is a dot.
            .frame(width: 9, height: 9 + (height - 9) * CGFloat(day.done) / CGFloat(most))
          Text(verbatim: day.letter)
            .font(.system(size: 10, weight: isToday ? .bold : .regular))
            .foregroundStyle(Color(isToday ? sheet.colors.ink : sheet.colors.soft))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(day.letter) \(day.done)"))
      }
    }
    .frame(height: height + 18, alignment: .bottom)
  }
}

struct Message: View {
  let text: String
  let sheet: SheetData

  var body: some View {
    Text(verbatim: text)
      .font(.footnote)
      .foregroundStyle(Color(sheet.colors.soft))
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

/// As many rows as there is room for.
struct Rows: View {
  let items: [WidgetData.Item]
  let sheet: SheetData
  var brief = false
  let message: String

  var body: some View {
    if items.isEmpty {
      Message(text: message, sheet: sheet)
    } else {
      GeometryReader { space in
        VStack(spacing: 0) {
          ForEach(items.prefix(max(Int(space.size.height / Row.height), 1))) {
            Row(item: $0, sheet: sheet, brief: brief)
          }
        }
      }
    }
  }
}

// MARK: - Views

struct TodayView: View {
  let sheet: SheetData
  @Environment(\.widgetFamily) private var family

  var body: some View {
    let small = family == .systemSmall
    VStack(alignment: .leading, spacing: 6) {
      Heading(sheet: sheet, narrow: small)
      Rows(items: sheet.today.items, sheet: sheet, brief: small, message: sheet.label("free_body"))
    }
    .padding(14)
  }
}

struct UpcomingView: View {
  let sheet: SheetData
  @Environment(\.widgetFamily) private var family

  var body: some View {
    if family == .accessoryRectangular {
      lockScreen
    } else {
      VStack(alignment: .leading, spacing: 6) {
        VStack(alignment: .leading, spacing: 1) {
          Text(verbatim: sheet.label("upcoming"))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color(sheet.colors.ink))
          Text(verbatim: family == .systemSmall ? sheet.today.weekday : sheet.today.title)
            .font(.caption)
            .foregroundStyle(Color(sheet.colors.soft))
        }
        .lineLimit(1)
        Rows(
          items: sheet.today.next, sheet: sheet, brief: family == .systemSmall,
          message: sheet.label("nothing_next_body"))
      }
      .padding(14)
    }
  }

  /// What comes first: something still open today, or the next days.
  private var lockScreen: some View {
    let item = sheet.today.items.first { !$0.done && !$0.when.isEmpty } ?? sheet.today.next.first
    return VStack(alignment: .leading, spacing: 1) {
      Text(verbatim: sheet.label("upcoming")).font(.caption2).foregroundStyle(.secondary)
      if let item {
        Text(verbatim: item.title).font(.headline).privacySensitive().widgetAccentable()
        Text(verbatim: item.when).font(.caption)
      } else {
        Text(verbatim: sheet.label("nothing_next_body")).font(.caption)
      }
    }
    .lineLimit(item == nil ? 2 : 1)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct CaptureView: View {
  let sheet: SheetData
  @Environment(\.widgetFamily) private var family

  var body: some View {
    switch family {
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        Image(systemName: "mic.fill").font(.title2).widgetAccentable()
      }
      .accessibilityLabel(Text(verbatim: sheet.label("voice")))
    case .systemSmall:
      button("voice", icon: "mic.fill", size: 68)
    default:
      HStack(spacing: 0) {
        ForEach(
          [("voice", "mic.fill", "capture"), ("note", "square.and.pencil", "note"),
           ("task", "checkmark", "task"), ("scan", "text.viewfinder", "scan")], id: \.0
        ) { name, icon, link in
          Link(destination: url(link)) { button(name, icon: icon, size: 54) }
            .frame(maxWidth: .infinity)
        }
      }
      .padding(.horizontal, 10)
    }
  }

  private func button(_ name: String, icon: String, size: CGFloat) -> some View {
    let main = name == "voice"
    return VStack(spacing: 7) {
      Image(systemName: icon)
        .font(.system(size: size * 0.38, weight: .semibold))
        .foregroundStyle(Color(main ? sheet.colors.onAccent : sheet.colors.accent))
        .frame(width: size, height: size)
        .background(
          Color(sheet.colors.accent).opacity(main ? 1 : 0.16),
          in: RoundedRectangle(cornerRadius: size * 0.36, style: .continuous))
      Text(verbatim: sheet.label(name))
        .font(.caption)
        .foregroundStyle(Color(sheet.colors.ink))
        .lineLimit(1)
    }
  }
}

struct ProgressRingView: View {
  let sheet: SheetData
  @Environment(\.widgetFamily) private var family

  var body: some View {
    let done = "\(sheet.today.total - sheet.today.open)/\(sheet.today.total)"
    switch family {
    case .accessoryCircular:
      Gauge(value: sheet.today.progress) {
        Text(verbatim: sheet.label("today"))
      } currentValueLabel: {
        Text(verbatim: done)
      }
      .gaugeStyle(.accessoryCircularCapacity)
    case .systemSmall:
      ring(done).padding(14)
    default:
      HStack(spacing: 18) {
        ring(done).aspectRatio(1, contentMode: .fit)
        VStack(alignment: .leading, spacing: 8) {
          Text(verbatim: sheet.label("week"))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color(sheet.colors.ink))
          Week(sheet: sheet)
          if sheet.today.focus > 0 {
            Text(verbatim: "\(sheet.label("focus")): \(sheet.today.focus) \(sheet.label("minutes"))")
              .font(.caption)
              .foregroundStyle(Color(sheet.colors.soft))
          }
        }
        .lineLimit(1)
      }
      .padding(14)
    }
  }

  private func ring(_ done: String) -> some View {
    ZStack {
      Ring(progress: sheet.today.progress, colors: sheet.colors, width: 11)
      VStack(spacing: 0) {
        Text(verbatim: done)
          .font(.system(size: 26, weight: .bold, design: .rounded))
          .foregroundStyle(Color(sheet.colors.ink))
        Text(verbatim: sheet.label("today"))
          .font(.caption2)
          .foregroundStyle(Color(sheet.colors.soft))
      }
      .minimumScaleFactor(0.7)
      .lineLimit(1)
      .padding(20)
    }
    .accessibilityElement(children: .combine)
  }
}

struct DayView: View {
  let sheet: SheetData

  private typealias Part = (title: String, items: [WidgetData.Item])
  private static let section: CGFloat = 23

  var body: some View {
    if sheet.data.pro {
      VStack(alignment: .leading, spacing: 8) {
        Heading(sheet: sheet)
        Week(sheet: sheet, height: 34)
        if parts.isEmpty {
          Message(text: sheet.label("free_body"), sheet: sheet)
        } else {
          GeometryReader { space in list(fitting: space.size.height) }
        }
      }
      .padding(14)
    } else {
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: sheet.label("my_day")).font(.headline).foregroundStyle(Color(sheet.colors.ink))
        Text(verbatim: sheet.label("pro_title")).font(.caption).foregroundStyle(Color(sheet.colors.accent))
        Message(text: sheet.label("pro_body"), sheet: sheet)
      }
      .padding(16)
    }
  }

  private var parts: [Part] {
    let items = sheet.today.items
    let all: [Part] = [
      (sheet.label("today"), items.filter { $0.kind != "routine" }),
      (sheet.label("habits"), items.filter { $0.kind == "routine" }),
      (sheet.label("upcoming"), sheet.today.next),
    ]
    return all.filter { !$0.items.isEmpty }
  }

  /// One row each in turn, until the space or the items run out.
  private func counts(_ parts: [Part], room: CGFloat) -> [Int] {
    var counts = parts.map { _ in 0 }
    var room = room
    var added = true
    while added {
      added = false
      for i in parts.indices {
        let cost = Row.height + (counts[i] == 0 ? Self.section : 0)
        if counts[i] < parts[i].items.count && cost <= room {
          counts[i] += 1
          room -= cost
          added = true
        }
      }
    }
    return counts
  }

  private func list(fitting height: CGFloat) -> some View {
    let parts = parts
    let counts = counts(parts, room: height)
    return VStack(alignment: .leading, spacing: 0) {
      ForEach(parts.indices, id: \.self) { i in
        if counts[i] > 0 {
          Text(verbatim: parts[i].title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color(sheet.colors.accent))
            .frame(height: Self.section, alignment: .bottom)
          ForEach(parts[i].items.prefix(counts[i])) { Row(item: $0, sheet: sheet) }
        }
      }
    }
  }
}
