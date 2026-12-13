import Flutter
import Foundation
import WatchConnectivity
import os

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
  private var retryScheduled = false
  private let log = Logger(subsystem: "com.darijavan.vavaka", category: "watch-sync")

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
      log.error("Could not send to the watch: \(error.localizedDescription, privacy: .public)")
      retry()
    }
  }

  /// Tries again in a minute, unless a change or the watch sends it sooner.
  private func retry() {
    guard !retryScheduled else { return }
    retryScheduled = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 60) {
      self.retryScheduled = false
      self.push()
    }
  }

  func session(
    _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?
  ) {
    if let error {
      log.error("Watch session did not activate: \(error.localizedDescription, privacy: .public)")
      DispatchQueue.main.asyncAfter(deadline: .now() + 60) { session.activate() }
      return
    }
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
