import SwiftUI
import WidgetKit

@main
struct NoteItWidgets: WidgetBundle {
  var body: some Widget {
    TodayWidget()
    UpcomingWidget()
    CaptureWidget()
    ProgressWidget()
    DayWidget()
  }
}

// MARK: - Timeline

struct Page: TimelineEntry {
  let date: Date
  let data: WidgetData?
}

/// One page per day: the widgets turn over at midnight by themselves.
struct Pages: TimelineProvider {
  func placeholder(in context: Context) -> Page { Page(date: .now, data: Sample.data) }

  func getSnapshot(in context: Context, completion: @escaping (Page) -> Void) {
    // The gallery shows sample tasks until there is something to show.
    completion(Page(date: .now, data: WidgetStore.load() ?? (context.isPreview ? Sample.data : nil)))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Page>) -> Void) {
    let data = WidgetStore.load()
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    var pages = [Page(date: .now, data: data)]
    for i in 1..<max(data?.days.count ?? 1, 1) {
      guard let day = calendar.date(byAdding: .day, value: i, to: today) else { break }
      pages.append(Page(date: day, data: data))
    }
    completion(Timeline(entries: pages, policy: .atEnd))
  }
}

// MARK: - Widgets

struct TodayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "today", provider: Pages()) { page in
      Sheet(page: page, link: "today") { TodayView(sheet: $0) }
    }
    .configurationDisplayName("widget_today")
    .description("widget_today_desc")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    .contentMarginsDisabled()
  }
}

struct UpcomingWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "upcoming", provider: Pages()) { page in
      Sheet(page: page, link: "calendar") { UpcomingView(sheet: $0) }
    }
    .configurationDisplayName("widget_upcoming")
    .description("widget_upcoming_desc")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    .contentMarginsDisabled()
  }
}

struct CaptureWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "capture", provider: Pages()) { page in
      // The small size has room for one tap only: the recorder.
      Sheet(page: page, link: "capture") { CaptureView(sheet: $0) }
    }
    .configurationDisplayName("widget_capture")
    .description("widget_capture_desc")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    .contentMarginsDisabled()
  }
}

struct ProgressWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "progress", provider: Pages()) { page in
      Sheet(page: page, link: "today") { ProgressRingView(sheet: $0) }
    }
    .configurationDisplayName("widget_progress")
    .description("widget_progress_desc")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    .contentMarginsDisabled()
  }
}

/// Part of Genius: the whole day in one place.
struct DayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "day", provider: Pages()) { page in
      Sheet(page: page, link: page.data?.pro == false ? "plans" : "today") { DayView(sheet: $0) }
    }
    .configurationDisplayName("widget_day")
    .description("widget_day_desc")
    .supportedFamilies([.systemLarge])
    .contentMarginsDisabled()
  }
}
