import SwiftUI

@main
struct VavakaWatchApp: App {
  @StateObject private var counter = CounterStore()
  @Environment(\.scenePhase) private var scenePhase

  var body: some Scene {
    WindowGroup {
      // Saved and recent prayers join this list in a later change (Figma
      // page "Vavaka · Apple Watch", W01 · Home).
      NavigationStack {
        List {
          NavigationLink {
            CounterView(store: counter)
          } label: {
            HStack(spacing: 10) {
              RoseView(count: counter.count, animated: false)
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
        }
        .navigationTitle("Vavaka")
      }
      .tint(VavakaColor.accent)
      .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
        counter.refreshDay()
      }
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { counter.refreshDay() }
    }
  }
}
