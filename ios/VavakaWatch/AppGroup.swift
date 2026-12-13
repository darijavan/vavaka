import Foundation

/// Storage the watch app shares with its complications (VavakaWatchWidgets).
enum AppGroup {
  static let id = "group.com.darijavan.vavaka"

  /// The group's defaults.
  static let defaults = UserDefaults(suiteName: id) ?? .standard

  /// Once, in the app (never the extension, whose own defaults are empty):
  /// takes over what earlier versions kept in the app's own defaults.
  static func moveFromAppDefaults() {
    let moved = "appGroup.moved"
    guard defaults !== UserDefaults.standard, !defaults.bool(forKey: moved) else { return }
    for key in ["counter.count", "counter.day", "phone.state", "phone.pendingEdits"] {
      if defaults.object(forKey: key) == nil, let value = UserDefaults.standard.object(forKey: key) {
        defaults.set(value, forKey: key)
      }
    }
    defaults.set(true, forKey: moved)
  }
}
