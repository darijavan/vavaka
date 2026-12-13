import Foundation
import WatchConnectivity
import WidgetKit

/// A reminder as `lib/data/watch_sync.dart` sends it.
struct SyncedReminder: Codable, Equatable {
  static let everyDay = 0x7F

  let hour: Int
  let minute: Int
  let enabled: Bool
  let label: String
  let prayerId: String?
  /// One bit per weekday it rings on, Monday first.
  let days: Int

  /// Reads one reminder map; nil if a field is missing or out of range.
  init?(_ map: [String: Any]) {
    guard let hour = map["hour"] as? Int, (0...23).contains(hour),
          let minute = map["minute"] as? Int, (0...59).contains(minute),
          let enabled = map["enabled"] as? Bool,
          let weekdays = map["weekdays"] as? [Int], !weekdays.isEmpty,
          weekdays.allSatisfy((1...7).contains) else { return nil }
    self.init(hour: hour, minute: minute, enabled: enabled,
              label: map["label"] as? String ?? "", prayerId: map["prayerId"] as? String,
              days: weekdays.reduce(0) { $0 | 1 << ($1 - 1) })
  }

  init(hour: Int, minute: Int, enabled: Bool, label: String, prayerId: String?, days: Int) {
    self.hour = hour
    self.minute = minute
    self.enabled = enabled
    self.label = label
    self.prayerId = prayerId
    self.days = days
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
  /// The ids of the watch's edits the phone has saved.
  var applied: [String] = []

  init() {}

  /// Reads the application context `ios/Runner/WatchSync.swift` sends.
  init(context: [String: Any]) {
    bookmarks = context["bookmarks"] as? [String] ?? []
    recents = context["recents"] as? [String] ?? []
    reminders = (context["reminders"] as? [[String: Any]] ?? []).compactMap(SyncedReminder.init)
    applied = context["applied"] as? [String] ?? []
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
/// keeps the last copy so it shows at launch and without the phone. Prayers
/// saved or removed on the watch go back to the phone.
@MainActor
final class PhoneSync: NSObject, ObservableObject {
  @Published private(set) var state: PhoneState
  /// A prayer saved (true) or removed (false) on the watch.
  struct Edit: Codable, Equatable {
    let saved: Bool
    /// Unique, so the phone can say which edits it has saved.
    let id: String
  }

  /// The watch's latest edit per prayer, kept until the phone lists it as
  /// applied, so an older copy from the phone doesn't undo it.
  @Published private(set) var pending: [String: Edit]

  private let defaults: UserDefaults
  nonisolated private static let stateKey = "phone.state"
  private static let pendingKey = "phone.pendingEdits"

  init(defaults: UserDefaults = AppGroup.defaults) {
    self.defaults = defaults
    state = Self.savedState(in: defaults)
    pending = defaults.data(forKey: Self.pendingKey)
      .flatMap { try? JSONDecoder().decode([String: Edit].self, from: $0) } ?? [:]
  }

  /// The last state from the phone, as saved. For the complications, which
  /// only read it.
  nonisolated static func savedState(in defaults: UserDefaults) -> PhoneState {
    defaults.data(forKey: stateKey)
      .flatMap { try? JSONDecoder().decode(PhoneState.self, from: $0) } ?? PhoneState()
  }

  /// The saved prayer ids, with the watch's own changes.
  var bookmarks: [String] {
    var ids = Set(state.bookmarks)
    for (id, edit) in pending {
      if edit.saved { ids.insert(id) } else { ids.remove(id) }
    }
    return ids.sorted()
  }

  func isSaved(_ id: String) -> Bool { pending[id]?.saved ?? state.bookmarks.contains(id) }

  /// Saves or removes a prayer here at once, and on the phone when it next
  /// runs the app.
  func setSaved(_ id: String, _ saved: Bool) {
    pending[id] = Edit(saved: saved, id: UUID().uuidString)
    savePending()
    sendPending()
  }

  private func savePending() {
    defaults.set(try? JSONEncoder().encode(pending), forKey: Self.pendingKey)
  }

  /// Queues each pending edit for the phone, replacing an older queued one
  /// for the same prayer. Every launch sends them again until the phone
  /// lists them as applied; the phone skips one it has already applied.
  private func sendPending() {
    let session = WCSession.default
    guard started, session.activationState == .activated else { return }
    let queued = session.outstandingUserInfoTransfers
    for (id, edit) in pending {
      var alreadyQueued = false
      for transfer in queued where transfer.userInfo["id"] as? String == id {
        if transfer.userInfo["edit"] as? String == edit.id {
          alreadyQueued = true
        } else {
          transfer.cancel()
        }
      }
      if !alreadyQueued {
        session.transferUserInfo(["id": id, "saved": edit.saved, "edit": edit.id])
      }
    }
  }

  static let shared = PhoneSync()
  private var started = false

  func start() {
    guard !started, WCSession.isSupported() else { return }
    started = true
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  /// For a WatchConnectivity background task: waits, up to 10 seconds, until
  /// what the phone sent while the app was closed has been applied.
  func receivePending() async {
    start()
    for _ in 0..<50 {
      let session = WCSession.default
      if session.activationState == .activated, !session.hasContentPending { break }
      try? await Task.sleep(for: .milliseconds(200))
    }
    await Task.yield()  // Let a delivered context reach `apply`.
  }

  func apply(_ new: PhoneState) {
    let applied = Set(new.applied)
    if pending.values.contains(where: { applied.contains($0.id) }) {
      pending = pending.filter { !applied.contains($0.value.id) }
      savePending()
    }
    guard new != state else { return }
    state = new
    defaults.set(try? JSONEncoder().encode(new), forKey: Self.stateKey)
    WidgetCenter.shared.reloadAllTimelines()
  }
}

extension PhoneSync: WCSessionDelegate {
  nonisolated func session(
    _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
  ) {
    // Empty until the phone has sent something: keep the saved copy then.
    let context = session.receivedApplicationContext
    let new = context.isEmpty ? nil : PhoneState(context: context)
    Task { @MainActor in
      if let new { self.apply(new) }
      self.sendPending()
    }
  }

  nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
    let new = PhoneState(context: context)
    Task { @MainActor in self.apply(new) }
  }
}
