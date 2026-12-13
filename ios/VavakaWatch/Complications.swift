import Foundation
import WidgetKit

/// What both complications show at one moment.
struct ComplicationEntry: TimelineEntry {
  let date: Date
  let count: Int
  let reminder: NextReminder?

  struct NextReminder {
    let time: String
    let title: String
    let firstLine: String?
    let prayerId: String?
  }

  /// An entry now, then one as each of the next reminders rings and at
  /// midnight, when the count starts again, over the next day.
  static func timeline(from now: Date, calendar: Calendar = .current,
                       defaults: UserDefaults = AppGroup.defaults,
                       prayer lookup: (String) -> (prayer: Prayer, category: String)?) -> [ComplicationEntry] {
    let state = PhoneSync.savedState(in: defaults)
    let count = CounterStore.count(in: defaults, on: now)
    let midnight = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: now)!)
    let end = calendar.date(byAdding: .day, value: 1, to: now)!
    var dates = [now, midnight]
    var after = now
    while let next = state.nextReminder(after: after, calendar: calendar), next.date < end {
      dates.append(next.date)
      after = next.date
    }
    return Set(dates).sorted().map { date in
      ComplicationEntry(
        date: date,
        count: date < midnight ? count : 0,
        reminder: state.nextReminder(after: date, calendar: calendar).map { next in
          // Titled by the reminder's label (W08: "Vavaka ny maraina"), else its
          // prayer's category; then the prayer's first line, past any instructions.
          let found = next.reminder.prayerId.flatMap(lookup)
          let prayer = found?.prayer
          let text = prayer.flatMap { p in p.paragraphs.indices.first { !p.instructions.contains($0) } }
          return .init(
            time: String(format: "%d:%02d", next.reminder.hour, next.reminder.minute),
            title: [next.reminder.label, found?.category ?? ""].first { !$0.isEmpty } ?? "Tsiahy",
            firstLine: text.map { prayer!.paragraphs[$0] },
            prayerId: prayer?.id)
        })
    }
  }
}
