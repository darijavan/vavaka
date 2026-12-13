import SwiftUI
import WidgetKit

/// The watch face complications (Figma page "Vavaka · Apple Watch", W08). They
/// read what the watch app saves in the App Group.
@main
struct VavakaWatchWidgets: WidgetBundle {
  var body: some Widget {
    CounterWidget()
    ReminderWidget()
  }
}

struct ComplicationProvider: TimelineProvider {
  func placeholder(in context: Context) -> ComplicationEntry {
    ComplicationEntry(date: .now, count: 42, reminder: .init(
      time: "6:30", title: "Vavaka ny maraina",
      firstLine: "Nifoha aho anio maraina, nohon'ny Fahasoavanao", prayerId: nil))
  }

  func getSnapshot(in context: Context, completion: @escaping (ComplicationEntry) -> Void) {
    completion(context.isPreview ? placeholder(in: context) : ComplicationEntry.timeline(from: .now, prayer: Prayers.shared.prayer).first!)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
    completion(Timeline(entries: ComplicationEntry.timeline(from: .now, prayer: Prayers.shared.prayer), policy: .atEnd))
  }
}

/// The prayer texts, read from the watch app this extension ships in.
final class Prayers: Sendable {
  static let shared = Prayers()
  private let byId: [String: (prayer: Prayer, category: String)]

  private init() {
    // VavakaWatch.app/PlugIns/VavakaWatchWidgets.appex
    let app = Bundle(url: Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent())
    let categories = app.flatMap { try? PrayerLibrary.load(from: $0) } ?? []
    byId = Dictionary(categories.flatMap { category in
      category.prayers.map { ($0.id, (prayer: $0, category: category.name)) }
    }) { first, _ in first }
  }

  func prayer(_ id: String) -> (prayer: Prayer, category: String)? { byId[id] }
}

/// Today's count on the rose; opens the counter. Inline, with the next reminder.
struct CounterWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "counter", provider: ComplicationProvider()) { entry in
      CounterComplication(entry: entry)
        .widgetURL(URL(string: "vavaka-watch://counter"))
        .containerBackground(.clear, for: .widget)
    }
    .configurationDisplayName("Alláh-u-Abhá")
    .description("\(CounterStore.goal) isan'andro")
    .supportedFamilies([.accessoryCircular, .accessoryInline])
  }
}

struct CounterComplication: View {
  let entry: ComplicationEntry
  @Environment(\.widgetFamily) private var family
  @Environment(\.widgetRenderingMode) private var renderingMode

  var body: some View {
    if family == .accessoryInline {
      let reminder = entry.reminder.map { " · Tsiahy \($0.time)" } ?? ""
      Text("✦ \(entry.count)/\(CounterStore.goal)\(reminder)")
    } else {
      ZStack {
        RoseView(count: entry.count, animated: false, icon: true)
          .widgetAccentable()
        // On a tinted face every layer takes the tint, so a black disc would
        // hide the count; the system backdrop stays behind it there.
        if renderingMode == .fullColor {
          Circle().fill(.black).padding(13)
        } else {
          AccessoryWidgetBackground().clipShape(Circle()).padding(13)
        }
        Text("\(entry.count)")
          .font(.system(size: 13, weight: .semibold, design: .rounded))
          .minimumScaleFactor(0.6)
      }
      .accessibilityElement()
      .accessibilityLabel("Alláh-u-Abhá \(entry.count) / \(CounterStore.goal)")
    }
  }
}

/// The next reminder and its prayer; opens that prayer.
struct ReminderWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "reminder", provider: ComplicationProvider()) { entry in
      ReminderComplication(entry: entry)
        .widgetURL(URL(string: entry.reminder?.prayerId.map { "vavaka-watch://prayer/\($0)" } ?? "vavaka-watch://"))
        .containerBackground(.clear, for: .widget)
    }
    .configurationDisplayName("Tsiahy")
    .description("Ny tsiahy manaraka")
    .supportedFamilies([.accessoryRectangular])
  }
}

struct ReminderComplication: View {
  let entry: ComplicationEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Label {
        Text(entry.reminder.map { "TSIAHY · \($0.time)" } ?? "TSIAHY")
      } icon: {
        Image(systemName: "bell")
      }
      .font(.caption2.weight(.semibold))
      .foregroundStyle(VavakaColor.accent)
      .widgetAccentable()
      Text(entry.reminder?.title ?? "Tsy misy")
        .font(.headline)
        .lineLimit(1)
      if let line = entry.reminder?.firstLine {
        Text(line)
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
