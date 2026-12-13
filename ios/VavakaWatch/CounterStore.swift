import Foundation
import WidgetKit

/// What a count reached, for the haptic and animation that mark it.
enum CounterEvent: Equatable {
  case count, round, finish
}

/// Today's Alláh-u-Abhá count: 95 repetitions in five rounds of 19. The count
/// is kept for the day it was made and starts again at 0 the next day.
@MainActor
final class CounterStore: ObservableObject {
  static let goal = 95
  static let round = 19

  @Published private(set) var count = 0

  private let defaults: UserDefaults
  private let now: () -> Date
  private static let countKey = "counter.count"
  private static let dayKey = "counter.day"

  init(defaults: UserDefaults = AppGroup.defaults, now: @escaping () -> Date = Date.init) {
    self.defaults = defaults
    self.now = now
    refreshDay()
  }

  var rounds: Int { count / Self.round }
  var isComplete: Bool { count >= Self.goal }

  /// Adds one, unless the count is complete.
  @discardableResult
  func increment() -> CounterEvent? {
    refreshDay()
    guard count < Self.goal else { return nil }
    save(count + 1)
    if count == Self.goal { return .finish }
    return count % Self.round == 0 ? .round : .count
  }

  /// Takes back the last count. Returns false when there is nothing to undo.
  @discardableResult
  func undo() -> Bool {
    refreshDay()
    guard count > 0 else { return false }
    save(count - 1)
    return true
  }

  /// Starts a new day's count once the saved one is from another day.
  func refreshDay() {
    if defaults.string(forKey: Self.dayKey) == Self.day(of: now()) {
      count = Self.count(in: defaults, on: now())
    } else {
      save(0)
    }
  }

  /// The count saved for `date`'s day: 0 if the saved one is from another day.
  /// For the complications, which only read it.
  nonisolated static func count(in defaults: UserDefaults, on date: Date) -> Int {
    guard defaults.string(forKey: dayKey) == day(of: date) else { return 0 }
    return min(max(defaults.integer(forKey: countKey), 0), goal)
  }

  private func save(_ value: Int) {
    count = value
    defaults.set(value, forKey: Self.countKey)
    defaults.set(Self.day(of: now()), forKey: Self.dayKey)
    WidgetCenter.shared.reloadAllTimelines()
  }

  nonisolated private static func day(of date: Date) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return "\(c.year!)-\(c.month!)-\(c.day!)"
  }
}
