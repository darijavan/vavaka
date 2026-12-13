import XCTest
@testable import VavakaWatch

final class ComplicationTests: XCTestCase {
  // The counter's days follow the watch's calendar.
  private let calendar = Calendar.current

  private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
  }

  @MainActor
  func testTimelineFollowsRemindersAndMidnight() throws {
    let suite = UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    let category = try XCTUnwrap(PrayerLibrary.load().first)
    let prayer = try XCTUnwrap(category.prayers.first)
    PhoneSync(defaults: defaults).apply(PhoneState(context: ["reminders": [
      ["hour": 6, "minute": 30, "enabled": true, "label": "Maraina", "prayerId": prayer.id,
       "weekdays": [1, 2, 3, 4, 5, 6, 7]],
      ["hour": 20, "minute": 5, "enabled": true, "label": "Hariva", "weekdays": [1, 2, 3, 4, 5, 6, 7]],
    ]]))
    // 42 counted on Wednesday the 16th, at 12:00 now.
    let store = CounterStore(defaults: defaults, now: { self.at(16, 9) })
    for _ in 0..<42 { store.increment() }

    let entries = ComplicationEntry.timeline(from: at(16, 12), calendar: calendar, defaults: defaults) {
      $0 == prayer.id ? (prayer, category.name) : nil
    }
    XCTAssertEqual(entries.map(\.date), [at(16, 12), at(16, 20, 5), at(17, 0), at(17, 6, 30)])
    XCTAssertEqual(entries.map(\.count), [42, 42, 0, 0], "the count starts again at midnight")
    XCTAssertEqual(entries.map { $0.reminder?.time }, ["20:05", "6:30", "6:30", "20:05"])
    // The label first; the prayer's category only for an unlabelled reminder.
    XCTAssertEqual(entries[0].reminder?.title, "Hariva")
    XCTAssertNil(entries[0].reminder?.prayerId)
    XCTAssertEqual(entries[1].reminder?.title, "Maraina")
    XCTAssertEqual(entries[1].reminder?.firstLine, prayer.paragraphs.first)
    XCTAssertEqual(entries[1].reminder?.prayerId, prayer.id)

    PhoneSync(defaults: defaults).apply(PhoneState(context: ["reminders": [
      ["hour": 6, "minute": 30, "enabled": true, "label": "", "prayerId": prayer.id, "weekdays": [1]],
    ]]))
    let unlabelled = ComplicationEntry.timeline(from: at(16, 12), calendar: calendar, defaults: defaults) {
      $0 == prayer.id ? (prayer, category.name) : nil
    }
    XCTAssertEqual(unlabelled.first?.reminder?.title, category.name)
  }

  func testTimelineWithoutReminders() {
    let suite = UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let entries = ComplicationEntry.timeline(from: at(16, 12), calendar: calendar, defaults: defaults) { _ in nil }
    XCTAssertEqual(entries.map(\.date), [at(16, 12), at(17, 0)])
    XCTAssertEqual(entries.map(\.count), [0, 0])
    XCTAssertNil(entries[0].reminder)
  }
}
