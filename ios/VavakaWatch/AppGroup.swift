import Foundation

/// Storage the watch app shares with its complications (VavakaWatchWidgets).
enum AppGroup {
  static let id = "group.com.darijavan.vavaka"

  /// The group's defaults. The first time, it takes over what earlier
  /// versions kept in the app's own defaults.
  static let defaults: UserDefaults = {
    guard let group = UserDefaults(suiteName: id) else { return .standard }
    let moved = "appGroup.moved"
    if !group.bool(forKey: moved) {
      for key in ["counter.count", "counter.day", "phone.state", "phone.pendingEdits"] {
        if group.object(forKey: key) == nil, let value = UserDefaults.standard.object(forKey: key) {
          group.set(value, forKey: key)
        }
      }
      group.set(true, forKey: moved)
    }
    return group
  }()
}
