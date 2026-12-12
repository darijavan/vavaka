import Flutter
import Foundation
import WatchConnectivity

/// Sends the saved prayers, recent prayers and reminders to the watch app.
///
/// `lib/data/watch_sync.dart` calls "update" on the `vavaka/watch` channel
/// whenever one changes; the latest copy goes out as the application context,
/// which the watch reads in `ios/VavakaWatch/PhoneSync.swift`.
final class WatchSync: NSObject, WCSessionDelegate {
  static let shared = WatchSync()

  /// The last state from the app, and the last one sent to the watch.
  private var latest: [String: Any]?
  private var sent: NSDictionary?

  func start(messenger: FlutterBinaryMessenger) {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
    FlutterMethodChannel(name: "vavaka/watch", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        guard call.method == "update", let context = call.arguments as? [String: Any] else {
          result(FlutterMethodNotImplemented)
          return
        }
        self?.latest = context
        self?.push()
        result(nil)
      }
  }

  private func push() {
    guard Thread.isMainThread else {
      DispatchQueue.main.async(execute: push)
      return
    }
    let session = WCSession.default
    guard let latest, session.activationState == .activated, session.isPaired,
          session.isWatchAppInstalled, sent?.isEqual(to: latest) != true else { return }
    do {
      try session.updateApplicationContext(latest)
      sent = latest as NSDictionary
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
