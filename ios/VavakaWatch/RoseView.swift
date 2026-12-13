import SwiftUI

/// Vavaka's dark color tokens (Figma "Vavaka / Color", color/dark/*).
enum VavakaColor {
  static let accent = Color(red: 0xE3 / 255, green: 0xB2 / 255, blue: 0x4A / 255)
  static let accentBright = Color(red: 0xF2 / 255, green: 0xCC / 255, blue: 0x72 / 255)
  static let surfaceRaised = Color(red: 0x2A / 255, green: 0x1F / 255, blue: 0x27 / 255)
  static let text = Color(red: 0xF3 / 255, green: 0xEB / 255, blue: 0xDC / 255)
  static let textSecondary = Color(red: 0xA9 / 255, green: 0x9B / 255, blue: 0x8A / 255)
}

/// The counter's rose: five layers of 19 petals, outermost first, one layer
/// per round. Each full layer keeps turning, alternately one way and the
/// other, around the still nine-pointed star. Drawn in a 160-point box and
/// scaled to fit (Figma page "Vavaka · Apple Watch", counter frames).
struct RoseView: View {
  let count: Int
  var animated = true
  /// The home screen's icon: empty petals outlined in the accent, like the
  /// other rows' icons, and no turning.
  var icon = false
  /// Each full layer's turn: when it started, and from which angle.
  @State private var turning: [Int: (start: Date, from: Double)] = [:]
  /// Where stopped layers rest, in degrees.
  @State private var rest: [Int: Double] = [:]

  private static let step = 2 * Double.pi / 19
  private static let layers: [(Double, Double)] = [(48, 78), (37, 64), (27, 51), (18, 39), (11, 28)]
  private static let layerOpacity = [0.6, 0.7, 0.8, 0.9, 1.0]
  /// Degrees per second once up to speed, reached over about `spinUp` seconds.
  private static let spinSpeed = 9.0
  private static let spinUp = 2.0

  var body: some View {
    GeometryReader { proxy in
      let size = min(proxy.size.width, proxy.size.height)
      let line = 1.5 * size / 160
      let current = count / CounterStore.round
      // 30 fps is plenty at this speed, and kinder to the battery.
      TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animated || turning.isEmpty)) { timeline in
        ZStack {
          ForEach(0..<Self.layers.count, id: \.self) { layer in
            petals(layer: layer, current: current, line: line)
              .rotationEffect(.degrees(angle(layer: layer, at: timeline.date)))
          }
          if count >= CounterStore.goal {
            Star()
              .fill(VavakaColor.accentBright)
              .transition(animated ? .modifier(active: StarIn(progress: 0), identity: StarIn(progress: 1)) : .identity)
          }
        }
      }
      .frame(width: size, height: size)
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
    .aspectRatio(1, contentMode: .fit)
    .accessibilityHidden(true)
    .onAppear { updateTurning() }
    .onChange(of: count / CounterStore.round) { updateTurning() }
    .onChange(of: animated) { updateTurning() }
  }

  private func petals(layer: Int, current: Int, line: Double) -> some View {
    ZStack {
      ForEach(layer * CounterStore.round..<(layer + 1) * CounterStore.round, id: \.self) { index in
        let filled = index < count
        let shape = Petal(layer: layer, index: index % CounterStore.round)
        // The empty slots of the round in progress.
        if layer == current && !filled {
          if icon {
            shape.stroke(VavakaColor.accent, lineWidth: max(line, 1))
          } else {
            shape.fill(VavakaColor.surfaceRaised)
            shape.stroke(.black, lineWidth: line)
          }
        }
        ZStack {
          shape.fill(layer < current ? VavakaColor.accent.opacity(Self.layerOpacity[layer]) : VavakaColor.accentBright)
          shape.stroke(.black, lineWidth: line)
        }
        .scaleEffect(filled ? 1 : 0.35)
        .rotationEffect(.degrees(filled ? 0 : -14))
        .opacity(filled ? 1 : 0)
        .animation(animated ? .spring(response: 0.45, dampingFraction: 0.55) : nil, value: filled)
      }
    }
  }

  /// Full layers start turning when they fill (or when the counter opens).
  /// A layer undone with the crown settles on the nearest petal position, so
  /// it barely moves; in Always-On or Reduce Motion layers stop where they are.
  private func updateTurning() {
    let now = Date.now
    let full = count / CounterStore.round
    let turns = animated && !icon ? full : 0
    for layer in 0..<Self.layers.count {
      if layer < turns, turning[layer] == nil {
        turning[layer] = (now, rest[layer] ?? 0)
      } else if layer >= turns, turning[layer] != nil {
        let angle = angle(layer: layer, at: now)
        let step = 360.0 / Double(CounterStore.round)
        rest[layer] = layer < full ? angle : (angle / step).rounded() * step
        turning[layer] = nil
      }
    }
  }

  /// Turns from where it rests, speeding up smoothly; even layers clockwise,
  /// odd ones back.
  private func angle(layer: Int, at date: Date) -> Double {
    guard let (start, from) = turning[layer] else { return rest[layer] ?? 0 }
    let t = max(0, date.timeIntervalSince(start))
    let degrees = Self.spinSpeed * (t - Self.spinUp * (1 - exp(-t / Self.spinUp)))
    return from + (layer % 2 == 0 ? degrees : -degrees)
  }

  fileprivate static func point(_ r: Double, _ a: Double, in rect: CGRect) -> CGPoint {
    let s = min(rect.width, rect.height) / 160
    return CGPoint(x: rect.midX + r * cos(a) * s, y: rect.midY + r * sin(a) * s)
  }

  struct Petal: Shape {
    let layer: Int
    let index: Int

    func path(in rect: CGRect) -> Path {
      let (r0, r1) = RoseView.layers[layer]
      let th = -Double.pi / 2 + Double(index) * RoseView.step + Double(layer % 2) * RoseView.step / 2
      let d = r1 - r0, a = RoseView.step * 0.62
      let p = { (r: Double, ang: Double) in RoseView.point(r, ang, in: rect) }
      var path = Path()
      path.move(to: p(r0, th))
      path.addCurve(to: p(r1, th), control1: p(r0 + 0.45 * d, th - a), control2: p(r1 - 0.02 * d, th - a * 0.55))
      path.addCurve(to: p(r0, th), control1: p(r1 - 0.02 * d, th + a * 0.55), control2: p(r0 + 0.45 * d, th + a))
      path.closeSubpath()
      return path
    }
  }

  /// The star turns in as it grows.
  struct StarIn: ViewModifier {
    let progress: Double
    func body(content: Content) -> some View {
      content.scaleEffect(progress).rotationEffect(.degrees(-80 * (1 - progress))).opacity(progress)
    }
  }

  /// The nine-pointed star that appears at 95.
  struct Star: Shape {
    func path(in rect: CGRect) -> Path {
      var path = Path()
      for k in 0..<18 {
        let point = RoseView.point(k % 2 == 0 ? 10 : 5, -Double.pi / 2 + Double(k) * Double.pi / 9, in: rect)
        k == 0 ? path.move(to: point) : path.addLine(to: point)
      }
      path.closeSubpath()
      return path
    }
  }
}
