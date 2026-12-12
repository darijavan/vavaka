import XCTest
@testable import VavakaWatch

final class PhoneSyncTests: XCTestCase {
  private var calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Indian/Antananarivo")!
    return calendar
  }()

  /// Wednesday 2026-12-16 at the given time, Antananarivo.
  private func wednesday(_ hour: Int, _ minute: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: hour, minute: minute))!
  }

  func testDecodesTheJsonAndOlderFormats() {
    XCTAssertEqual(
      SyncedReminder.decode(#"{"hour":6,"minute":30,"enabled":true,"label":"Maraina","prayerId":"maraina-01","prayerTitle":"Nifoha","days":[1,3]}"#),
      SyncedReminder(hour: 6, minute: 30, enabled: true, label: "Maraina", prayerId: "maraina-01", days: 0b101))
    XCTAssertEqual(
      SyncedReminder.decode(#"{"hour":20,"minute":0,"enabled":false}"#),
      SyncedReminder(hour: 20, minute: 0, enabled: false, label: "", prayerId: nil, days: 0x7F))
    XCTAssertEqual(
      SyncedReminder.decode("07:15:1:a: b"),
      SyncedReminder(hour: 7, minute: 15, enabled: true, label: "a: b", prayerId: nil, days: 0x7F))
    XCTAssertNil(SyncedReminder.decode(#"{"hour":24,"minute":0,"enabled":true}"#))
    XCTAssertNil(SyncedReminder.decode(#"{"hour":6,"minute":0,"enabled":true,"days":[]}"#))
    XCTAssertNil(SyncedReminder.decode(#"{"hour":6,"minute":0,"enabled":true,"days":[8]}"#))
    XCTAssertNil(SyncedReminder.decode(#"{"hour":6,"minute":0,"enabled":true,"days":["1"]}"#))
    XCTAssertNil(SyncedReminder.decode(#"{"hour":6,"minute":0,"enabled":true,"label":3}"#))
    XCTAssertNil(SyncedReminder.decode("{broken"))
    XCTAssertNil(SyncedReminder.decode("6:30"))
  }

  func testReadsTheContextAndSkipsBadReminders() {
    let state = PhoneState(context: [
      "bookmarks": ["b"], "recents": ["r2", "r1"],
      "reminders": ["06:00:1", "nonsense"],
    ])
    XCTAssertEqual(state.bookmarks, ["b"])
    XCTAssertEqual(state.recents, ["r2", "r1"])
    XCTAssertEqual(state.reminders.count, 1)
    XCTAssertEqual(PhoneState(context: [:]), PhoneState())
  }

  func testNextReminderSkipsDisabledPastAndOtherDays() {
    var state = PhoneState()
    state.reminders = [
      SyncedReminder(hour: 6, minute: 0, enabled: true, label: "", prayerId: nil, days: 0x7F),
      SyncedReminder(hour: 7, minute: 0, enabled: false, label: "", prayerId: nil, days: 0x7F),
      // Friday only (Monday is bit 0).
      SyncedReminder(hour: 5, minute: 0, enabled: true, label: "", prayerId: nil, days: 1 << 4),
      SyncedReminder(hour: 20, minute: 0, enabled: true, label: "", prayerId: nil, days: 0x7F),
    ]

    let morning = state.nextReminder(after: wednesday(5, 30), calendar: calendar)
    XCTAssertEqual(morning?.date, wednesday(6, 0))

    let noon = state.nextReminder(after: wednesday(12, 0), calendar: calendar)
    XCTAssertEqual(noon?.date, wednesday(20, 0))

    // After 20:00 on Wednesday: 6:00 Thursday comes before 5:00 Friday.
    let night = state.nextReminder(after: wednesday(21, 0), calendar: calendar)
    XCTAssertEqual(night?.date, calendar.date(byAdding: .hour, value: 9, to: wednesday(21, 0)))

    // Exactly at a reminder's time, the next one counts.
    XCTAssertEqual(state.nextReminder(after: wednesday(6, 0), calendar: calendar)?.date, wednesday(20, 0))

    XCTAssertNil(PhoneState().nextReminder(after: wednesday(6, 0), calendar: calendar))
  }

  func testAReminderPastTodayRingsNextWeek() {
    var state = PhoneState()
    // Wednesday only, already past today: rings again next Wednesday.
    state.reminders = [SyncedReminder(hour: 5, minute: 0, enabled: true, label: "", prayerId: nil, days: 1 << 2)]
    XCTAssertEqual(state.nextReminder(after: wednesday(6, 0), calendar: calendar)?.date,
                   calendar.date(byAdding: .day, value: 7, to: wednesday(5, 0)))
  }

  @MainActor
  func testKeepsTheLastStateAcrossLaunches() {
    let suite = UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    let state = PhoneState(context: ["bookmarks": ["maraina-01"], "reminders": ["06:00:1"]])
    PhoneSync(defaults: defaults).apply(state)
    XCTAssertEqual(PhoneSync(defaults: defaults).state, state)
  }

  func testSavedFollowsDatasetOrderAndSkipsUnknownIds() throws {
    let categories = try PrayerLibrary.load()
    let prayers = PrayerIndex(categories)
    let first = Array(categories.flatMap(\.prayers).prefix(2).map(\.id))
    XCTAssertEqual(first.count, 2)
    XCTAssertEqual(prayers.saved([first[1], "missing", first[0]]).map(\.prayer.id), first)
    XCTAssertEqual(prayers.entries([first[1], "missing", first[0]]).map(\.prayer.id), [first[1], first[0]])
  }
}
