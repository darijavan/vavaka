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

  func testReadsReminderMaps() {
    XCTAssertEqual(
      SyncedReminder(["hour": 6, "minute": 30, "enabled": true, "label": "Maraina",
                      "prayerId": "maraina-01", "weekdays": [1, 3]]),
      SyncedReminder(hour: 6, minute: 30, enabled: true, label: "Maraina", prayerId: "maraina-01", days: 0b101))
    XCTAssertEqual(
      SyncedReminder(["hour": 20, "minute": 0, "enabled": false, "label": "",
                      "weekdays": [1, 2, 3, 4, 5, 6, 7]]),
      SyncedReminder(hour: 20, minute: 0, enabled: false, label: "", prayerId: nil, days: 0x7F))
    let valid: [String: Any] = ["hour": 6, "minute": 0, "enabled": true, "weekdays": [1]]
    XCTAssertNotNil(SyncedReminder(valid))
    for (key, bad) in [("hour", 24), ("minute", -1), ("weekdays", []), ("weekdays", [8])] as [(String, Any)] {
      XCTAssertNil(SyncedReminder(valid.merging([key: bad]) { $1 }), "\(key): \(bad)")
    }
    XCTAssertNil(SyncedReminder(valid.filter { $0.key != "enabled" }))
  }

  func testReadsTheContextAndSkipsBadReminders() {
    let state = PhoneState(context: [
      "bookmarks": ["b"], "recents": ["r2", "r1"],
      "reminders": [["hour": 6, "minute": 0, "enabled": true, "weekdays": [1]], ["hour": "6"]],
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

    let state = PhoneState(context: ["bookmarks": ["maraina-01"], "reminders": [["hour": 6, "minute": 0, "enabled": true, "weekdays": [1]]]])
    PhoneSync(defaults: defaults).apply(state)
    XCTAssertEqual(PhoneSync(defaults: defaults).state, state)
  }

  @MainActor
  func testWatchEditsHoldUntilThePhoneAppliesThem() {
    let suite = UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    let sync = PhoneSync(defaults: defaults)
    sync.apply(PhoneState(context: ["bookmarks": ["a", "b"]]))
    sync.setSaved("c", true)
    sync.setSaved("a", false)
    XCTAssertEqual(sync.bookmarks, ["b", "c"])
    XCTAssertTrue(sync.isSaved("c"))
    XCTAssertFalse(sync.isSaved("a"))

    // A copy from the phone that hasn't applied them doesn't undo them, even
    // when its lists happen to agree; they survive a relaunch.
    sync.apply(PhoneState(context: ["bookmarks": ["b", "c"], "recents": ["x"]]))
    let relaunched = PhoneSync(defaults: defaults)
    XCTAssertEqual(relaunched.bookmarks, ["b", "c"])
    XCTAssertEqual(relaunched.pending.count, 2)

    // The phone saved "c", then the user removed it there: the phone wins.
    let cEdit = relaunched.pending["c"]!.id
    relaunched.apply(PhoneState(context: ["bookmarks": ["a", "b"], "applied": [cEdit]]))
    XCTAssertEqual(Array(relaunched.pending.keys), ["a"])
    XCTAssertEqual(relaunched.bookmarks, ["b"])
    XCTAssertEqual(PhoneSync(defaults: defaults).pending.count, 1)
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
