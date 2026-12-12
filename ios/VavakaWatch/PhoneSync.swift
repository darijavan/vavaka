import Foundation
import WatchConnectivity

/// A reminder as the Flutter app stores it: mirrors `Reminder.decode` in
/// `lib/data/reminders.dart`.
struct SyncedReminder: Codable, Equatable {
  static let everyDay = 0x7F

  let hour: Int
  let minute: Int
  let enabled: Bool
  let label: String
  let prayerId: String?
  /// One bit per weekday it rings on, Monday first.
  let days: Int

  /// Parses the JSON the app writes, or the older `HH:MM:1` with an optional
  /// label after the third colon.
  static func decode(_ value: String) -> SyncedReminder? {
    if value.hasPrefix("{") {
      guard let data = value.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let hour = json["hour"] as? Int, let minute = json["minute"] as? Int,
            let enabled = json["enabled"] as? Bool,
            (0...23).contains(hour), (0...59).contains(minute) else { return nil }
      // Like the Dart parser, a field of the wrong type rejects the reminder.
      guard json["label"].map({ $0 is String }) ?? true,
            json["prayerId"].map({ $0 is String }) ?? true else { return nil }
      var days = everyDay
      if let value = json["days"] {
        guard let weekdays = value as? [Int], !weekdays.isEmpty,
              weekdays.allSatisfy((1...7).contains) else { return nil }
        days = weekdays.reduce(0) { $0 | 1 << ($1 - 1) }
      }
      return SyncedReminder(hour: hour, minute: minute, enabled: enabled,
                            label: json["label"] as? String ?? "",
                            prayerId: json["prayerId"] as? String, days: days)
    }
    let parts = value.split(separator: ":", omittingEmptySubsequences: false)
    guard parts.count >= 3, let hour = Int(parts[0]), let minute = Int(parts[1]),
          (0...23).contains(hour), (0...59).contains(minute) else { return nil }
    return SyncedReminder(hour: hour, minute: minute, enabled: parts[2] == "1",
                          label: parts.dropFirst(3).joined(separator: ":"),
                          prayerId: nil, days: everyDay)
  }

  /// Whether it rings on `weekday`, a `Calendar` weekday (Sunday is 1).
  func ringsOn(weekday: Int) -> Bool {
    let mondayFirst = (weekday + 5) % 7  // Monday 0 … Sunday 6
    return days & (1 << mondayFirst) != 0
  }
}

/// What the iPhone app last sent.
struct PhoneState: Codable, Equatable {
  var bookmarks: [String] = []
  /// Most recently opened first.
  var recents: [String] = []
  var reminders: [SyncedReminder] = []

  init() {}

  /// Reads the application context `ios/Runner/WatchSync.swift` sends.
  init(context: [String: Any]) {
    bookmarks = context["bookmarks"] as? [String] ?? []
    recents = context["recents"] as? [String] ?? []
    reminders = (context["reminders"] as? [String] ?? []).compactMap(SyncedReminder.decode)
  }

  /// The enabled reminder that rings next after `now`, and when.
  func nextReminder(after now: Date, calendar: Calendar = .current) -> (reminder: SyncedReminder, date: Date)? {
    let today = calendar.startOfDay(for: now)
    var next: (reminder: SyncedReminder, date: Date)?
    for reminder in reminders where reminder.enabled {
      for offset in 0...7 {
        guard let day = calendar.date(byAdding: .day, value: offset, to: today),
              reminder.ringsOn(weekday: calendar.component(.weekday, from: day)),
              let date = calendar.date(bySettingHour: reminder.hour, minute: reminder.minute,
                                       second: 0, of: day),
              date > now else { continue }
        if next.map({ date < $0.date }) ?? true { next = (reminder, date) }
        break
      }
    }
    return next
  }
}

/// Receives the iPhone app's saved prayers, recent prayers and reminders, and
/// keeps the last copy so it shows at launch and without the phone.
@MainActor
final class PhoneSync: NSObject, ObservableObject {
  @Published private(set) var state: PhoneState

  private let defaults: UserDefaults
  private static let stateKey = "phone.state"

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    state = defaults.data(forKey: Self.stateKey)
      .flatMap { try? JSONDecoder().decode(PhoneState.self, from: $0) } ?? PhoneState()
  }

  func start() {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  func apply(_ new: PhoneState) {
    guard new != state else { return }
    state = new
    defaults.set(try? JSONEncoder().encode(new), forKey: Self.stateKey)
  }
}

extension PhoneSync: WCSessionDelegate {
  nonisolated func session(
    _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
  ) {
    // Empty until the phone has sent something: keep the saved copy then.
    guard !session.receivedApplicationContext.isEmpty else { return }
    let new = PhoneState(context: session.receivedApplicationContext)
    Task { @MainActor in self.apply(new) }
  }

  nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
    let new = PhoneState(context: context)
    Task { @MainActor in self.apply(new) }
  }
}
