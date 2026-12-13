import Flutter
import Foundation
import WatchConnectivity
import os

/// Sends the saved prayers, recent prayers and reminders to the watch app.
///
/// `lib/data/watch_sync.dart` calls "update" on the `vavaka/watch` channel
/// whenever one changes; the latest copy goes out as the application context,
/// which the watch reads in `ios/VavakaWatch/PhoneSync.swift`. Prayers saved
/// or removed on the watch come back as user info and go to Dart as
/// "setBookmark"; the context then lists the edits applied, so the watch can
/// stop sending them.
final class WatchSync: NSObject, WCSessionDelegate {
  static let shared = WatchSync()

  /// The last state from the app, and the last one sent to the watch.
  private var latest: [String: Any]?
  private var sent: NSDictionary?
  private var retryScheduled = false
  private var channel: FlutterMethodChannel?
  /// Edits from the watch, held until Dart has sent its lists (so they have
  /// loaded). ponytail: in memory only; the watch sends them again at its
  /// next launch until the phone lists them as applied.
  private var edits: [[String: Any]] = []
  private var dartReady = false
  /// The ids of the watch's latest edits saved here, newest last.
  private var applied = UserDefaults.standard.stringArray(forKey: appliedKey) ?? []
  private static let appliedKey = "watch.appliedEdits"
  private let log = Logger(subsystem: "com.darijavan.vavaka", category: "watch-sync")

  func start(messenger: FlutterBinaryMessenger) {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
    let channel = FlutterMethodChannel(name: "vavaka/watch", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "update", let context = call.arguments as? [String: Any] else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.latest = context
      self?.dartReady = true
      self?.push()
      self?.deliverEdits()
      result(nil)
    }
    self.channel = channel
  }

  private func deliverEdits() {
    guard dartReady, let channel else { return }
    for edit in edits {
      channel.invokeMethod("setBookmark", arguments: edit) { [weak self] result in
        guard let self else { return }
        if let error = result as? FlutterError {
          log.error("Could not save a change from the watch: \(error.code, privacy: .public)")
          edits.append(edit)  // Again with Dart's next update.
        } else if (result as AnyObject) === FlutterMethodNotImplemented {
          edits.append(edit)  // Dart's handler is being replaced.
        } else if let editId = edit["edit"] as? String {
          markApplied(editId)
        }
      }
    }
    edits.removeAll()
  }

  private func markApplied(_ editId: String) {
    applied = Array((applied + [editId]).suffix(200))
    UserDefaults.standard.set(applied, forKey: Self.appliedKey)
    push()
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    guard let id = userInfo["id"] as? String, let saved = userInfo["saved"] as? Bool,
          let editId = userInfo["edit"] as? String else {
      log.error("Ignored a change from the watch: \(userInfo.keys.sorted(), privacy: .public)")
      return
    }
    log.notice("From the watch: \(id, privacy: .public) saved \(saved)")
    DispatchQueue.main.async {
      // Already saved: the watch sends edits again until it hears so. Applying
      // one again could undo a later change made on the phone.
      if self.applied.contains(editId) {
        self.push()
        return
      }
      self.edits.append(["id": id, "saved": saved, "edit": editId])
      self.deliverEdits()
    }
  }

  private func push() {
    guard Thread.isMainThread else {
      DispatchQueue.main.async(execute: push)
      return
    }
    let session = WCSession.default
    guard let latest else { return }
    let context = latest.merging(["applied": applied]) { $1 }
    guard session.activationState == .activated, session.isPaired,
          session.isWatchAppInstalled, sent?.isEqual(to: context) != true else { return }
    do {
      try session.updateApplicationContext(context)
      sent = context as NSDictionary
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
