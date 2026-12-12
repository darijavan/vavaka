import SwiftUI
import WatchKit

/// The Alláh-u-Abhá counter: tap anywhere to count; turn the Digital Crown
/// back to undo. Motion and haptics follow the prototype linked from the
/// Figma page "Vavaka · Apple Watch".
struct CounterView: View {
  @ObservedObject var store: CounterStore
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
  @State private var crown = 0.0
  @State private var taps = 0
  @State private var glow = false

  var body: some View {
    let animated = !reduceMotion && !isLuminanceReduced
    VStack(spacing: 2) {
      ZStack {
        if store.isComplete {
          Circle()
            .fill(VavakaColor.accent)
            .padding(14)
            .opacity(glow ? 0.42 : 0.18)
            .animation(animated ? .easeInOut(duration: 2).repeatForever() : nil, value: glow)
            .onAppear { glow = true }
            .onDisappear { glow = false }
        }
        RoseView(count: store.count, animated: animated)
          .keyframeAnimator(initialValue: 1.0, trigger: store.rounds) { content, scale in
            content.scaleEffect(scale)
          } keyframes: { _ in
            KeyframeTrack {
              CubicKeyframe(animated ? 1.07 : 1, duration: 0.28)
              CubicKeyframe(1, duration: 0.42)
            }
          }
        if animated {
          Circle()
            .stroke(VavakaColor.accentBright, lineWidth: 2)
            .keyframeAnimator(initialValue: Ripple(), trigger: taps) { content, ripple in
              content.scaleEffect(ripple.scale).opacity(ripple.opacity)
            } keyframes: { _ in
              KeyframeTrack(\.scale) {
                MoveKeyframe(0.2)
                CubicKeyframe(1.05, duration: 0.6)
              }
              KeyframeTrack(\.opacity) {
                MoveKeyframe(taps == 0 ? 0 : 0.55)
                CubicKeyframe(0, duration: 0.6)
              }
            }
        }
        if store.count == 0 {
          Text("Kitiho hanisa")
            .font(.footnote)
            .foregroundStyle(VavakaColor.textSecondary)
        }
      }
      .opacity(isLuminanceReduced ? 0.45 : 1)
      HStack(alignment: .firstTextBaseline, spacing: 4) {
        Text("\(store.count)")
          .font(.system(size: 30, weight: .semibold, design: .serif))
          .foregroundStyle(store.isComplete ? VavakaColor.accentBright : VavakaColor.text)
          .contentTransition(.numericText(value: Double(store.count)))
        Text("/ \(CounterStore.goal)")
          .font(.body)
          .foregroundStyle(VavakaColor.textSecondary)
      }
      .opacity(isLuminanceReduced ? 0.7 : 1)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .contentShape(Rectangle())
    .onTapGesture(perform: count)
    .navigationTitle("Alláh-u-Abhá")
    .focusable()
    .digitalCrownRotation($crown, from: -1_000_000, through: 1_000_000, by: 1, sensitivity: .low,
                          isContinuous: true, isHapticFeedbackEnabled: false)
    .onChange(of: crown) { old, new in
      // Each detent turned back undoes one count; turning forward does nothing.
      if new.rounded(.down) < old.rounded(.down) { undo() }
    }
    .onAppear { store.refreshDay() }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Alláh-u-Abhá")
    .accessibilityValue("\(store.count) / \(CounterStore.goal)")
    .accessibilityAddTraits(.allowsDirectInteraction)
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment: count()
      case .decrement: undo()
      @unknown default: break
      }
    }
  }

  private func count() {
    guard let event = withAnimation(.snappy, { store.increment() }) else { return }
    taps += 1
    switch event {
    case .count: WKInterfaceDevice.current().play(.click)
    case .round: WKInterfaceDevice.current().play(.directionUp)
    case .finish: WKInterfaceDevice.current().play(.success)
    }
  }

  private func undo() {
    if withAnimation(.snappy, { store.undo() }) {
      WKInterfaceDevice.current().play(.directionDown)
    }
  }
}

private struct Ripple {
  var scale = 0.2
  var opacity = 0.0
}
