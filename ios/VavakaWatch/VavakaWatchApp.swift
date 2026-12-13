import SwiftUI
import UserNotifications
import WidgetKit

@main
struct VavakaWatchApp: App {
  @StateObject private var counter = CounterStore()
  @ObservedObject private var phone = PhoneSync.shared
  @ObservedObject private var opener = ReminderOpener.shared
  private let prayers = PrayerIndex((try? PrayerLibrary.load()) ?? [])
  @Environment(\.scenePhase) private var scenePhase
  @State private var path = NavigationPath()

  init() {
    AppGroup.moveFromAppDefaults()  // Before anything reads the group.
    PhoneSync.shared.start()
    UNUserNotificationCenter.current().delegate = ReminderOpener.shared
  }

  private enum Screen: Hashable { case counter, saved, recent }
  private var saved: [PrayerIndex.Entry] { prayers.saved(phone.bookmarks) }
  private var recent: [PrayerIndex.Entry] { prayers.entries(phone.state.recents) }

  var body: some Scene {
    WindowGroup {
      // Figma page "Vavaka · Apple Watch", W01 · Home.
      NavigationStack(path: $path) {
        List {
          // By value, like every screen here, so they share `path`.
          NavigationLink(value: Screen.counter) {
            HStack(spacing: 10) {
              RoseView(count: counter.count, animated: false, icon: true)
                .frame(width: 40, height: 40)
              VStack(alignment: .leading, spacing: 2) {
                Text("Alláh-u-Abhá")
                  .font(.headline)
                Text("\(counter.count) / \(CounterStore.goal) anio")
                  .font(.caption)
                  .foregroundStyle(VavakaColor.textSecondary)
              }
            }
            .padding(.vertical, 6)
          }
          NavigationLink(value: Screen.saved) {
            MenuRow(icon: "star", title: "Tiana", value: "\(saved.count)")
          }
          NavigationLink(value: Screen.recent) {
            MenuRow(icon: "clock", title: "Vao haingana", value: "\(recent.count)")
          }
          TimelineView(.everyMinute) { context in
            let next = phone.state.nextReminder(after: context.date)
            let row = MenuRow(icon: "bell", title: "Tsiahy",
                              value: next.map { String(format: "%d:%02d", $0.reminder.hour, $0.reminder.minute) }
                                ?? "Tsy misy")
            // Opens the next reminder's prayer, like its complication; a
            // reminder without one has nothing to open.
            if let entry = next?.reminder.prayerId.flatMap({ prayers.entries([$0]).first }) {
              NavigationLink(value: entry) { row }
                .accessibilityHint(entry.prayer.title)
            } else {
              row
            }
          }
        }
        .navigationTitle("Vavaka")
        .navigationDestination(for: Screen.self) { screen in
          switch screen {
          case .counter:
            CounterView(store: counter)
          case .saved:
            PrayerListView(title: "Tiana", entries: saved, emptyIcon: "star",
                           emptyText: "Tahirizo vavaka dia hiseho eto izy.")
          case .recent:
            PrayerListView(title: "Vao haingana", entries: recent, emptyIcon: "clock",
                           emptyText: "Vakio vavaka amin'ny iPhone dia hiseho eto izy.")
          }
        }
        // For the rows of PrayerListView, the Tsiahy row, and reminders opened below.
        .navigationDestination(for: PrayerIndex.Entry.self) { ReaderView(entry: $0) }
      }
      .tint(VavakaColor.accent)
      // W07: a reminder from the phone, tapped on the watch, opens its prayer
      // over the home screen, whatever was open.
      .onReceive(opener.$prayerId.compactMap { $0 }) { id in
        if let entry = prayers.entries([id]).first { path = NavigationPath([entry]) }
        opener.prayerId = nil
      }
      // W08: a complication opens the counter, or its reminder's prayer.
      .onOpenURL { url in
        guard url.scheme == "vavaka-watch" else { return }
        if url.host == "counter" {
          path = NavigationPath([Screen.counter])
        } else if url.host == "prayer", let entry = prayers.entries([url.lastPathComponent]).first {
          path = NavigationPath([entry])
        }
      }
      .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
        counter.refreshDay()
      }
      // The complications' times are worked out in the old zone.
      .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
        WidgetCenter.shared.reloadAllTimelines()
      }
    }
    // Wakes the app for what the phone sent while it was closed.
    .backgroundTask(.watchConnectivity) {
      await PhoneSync.shared.receivePending()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { counter.refreshDay() }
      // Once on leaving rather than at every count.
      if phase == .inactive { WidgetCenter.shared.reloadTimelines(ofKind: "counter") }
    }
  }
}

/// Watch/MenuRow: an icon, a title and a value on the right; at accessibility
/// text sizes the value moves under the title so neither is cut off.
private struct MenuRow: View {
  let icon: String
  let title: String
  let value: String
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: icon)
        .foregroundStyle(VavakaColor.accent)
        .frame(width: 22)
        .accessibilityHidden(true)
      let layout = typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
        : AnyLayout(HStackLayout(spacing: 8))
      layout {
        Text(title)
          .font(.headline)
        if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
        Text(value)
          .font(.footnote)
          .foregroundStyle(VavakaColor.textSecondary)
      }
    }
    .accessibilityElement(children: .combine)
  }
}

/// Opens the prayer of a reminder notification tapped on the watch. The
/// iPhone's reminders reach the watch when the phone is locked; the prayer id
/// is the `payload` that `lib/data/notification_scheduler.dart` sets. A prayer
/// this watch doesn't have just opens the app.
@MainActor
final class ReminderOpener: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
  static let shared = ReminderOpener()
  @Published var prayerId: String?

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
  ) async {
    // The notification itself, or its "Sokafy" button.
    guard [UNNotificationDefaultActionIdentifier, "open"].contains(response.actionIdentifier),
          let id = response.notification.request.content.userInfo["payload"] as? String
    else { return }
    await MainActor.run { prayerId = id }
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions {
    [.banner, .sound]
  }
}
