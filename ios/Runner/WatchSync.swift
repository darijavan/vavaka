import Foundation
import WatchConnectivity

/// Sends the saved prayers, recent prayers and reminders to the watch app.
///
/// They are read from the keys the Flutter app writes with shared_preferences
/// (its legacy API stores them in `UserDefaults.standard` with a "flutter."
/// prefix), so Dart needs no channel. The latest state goes out as the
/// application context whenever those defaults change; the watch reads the
/// fields in `ios/VavakaWatch/PhoneSync.swift`.
final class WatchSync: NSObject, WCSessionDelegate {
  static let shared = WatchSync()

  private static let keys = [
    "bookmarks": "flutter.bookmarked_prayer_ids",
    "recents": "flutter.recent_prayer_ids",
    "reminders": "flutter.daily_reminders",
  ]

  /// The last context sent, to skip the many unrelated defaults changes.
  private var sent: NSDictionary?

  func start() {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
    NotificationCenter.default.addObserver(
      self, selector: #selector(push), name: UserDefaults.didChangeNotification, object: nil)
  }

  @objc private func push() {
    guard Thread.isMainThread else {
      DispatchQueue.main.async(execute: push)
      return
    }
    let session = WCSession.default
    guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else {
      return
    }
    var context: [String: Any] = [:]
    for (field, key) in Self.keys {
      if let value = UserDefaults.standard.stringArray(forKey: key) { context[field] = value }
    }
    guard sent?.isEqual(to: context) != true else { return }
    do {
      try session.updateApplicationContext(context)
      sent = context as NSDictionary
    } catch {
      // Sent again on the next change, or when the watch app is installed.
    }
  }

  func session(
    _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
  ) {
    push()
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    DispatchQueue.main.async {
      self.sent = nil
      self.push()
    }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  /// The user switched to another watch: activate again for the new one.
  func sessionDidDeactivate(_ session: WCSession) {
    DispatchQueue.main.async { self.sent = nil }
    session.activate()
  }
}
