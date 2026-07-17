import SwiftUI

// MARK: - Deterministic pseudo-random helper (stable per shard, no state)

private func prand(_ seed: Int) -> CGFloat {
    let v = sin(Double(seed) * 12.9898 + 78.233) * 43758.5453
    return CGFloat(abs(v.truncatingRemainder(dividingBy: 1)))
}

private let rainbowColors: [Color] = [
    Color(red: 1.00, green: 0.37, blue: 0.43), Color(red: 1.00, green: 0.71, blue: 0.28),
    Color(red: 1.00, green: 0.91, blue: 0.23), Color(red: 0.43, green: 0.91, blue: 0.48),
    Color(red: 0.36, green: 0.79, blue: 1.00), Color(red: 0.69, green: 0.55, blue: 1.00),
    Color(red: 1.00, green: 0.48, blue: 0.85),
]

// MARK: - Clear burst: tile debris flung from every cleared cell

/// Draws shards flying out of each cleared cell with gravity and fade.
/// Rendered full-screen; `origin` is the board grid's top-left in screen space
/// so shards can sail past the board edge instead of clipping.
struct ClearBurstView: View {
    let cells: [GridPoint]
    let colors: [Color]
    let cellSize: CGFloat
    let pitch: CGFloat
    let origin: CGPoint

    @State private var start = Date()

    private static let life: Double = 0.8

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(start)
            Canvas { g, _ in
                guard t >= 0, t < Self.life else { return }
                let progress = CGFloat(t / Self.life)
                for (i, cell) in cells.enumerated() {
                    let ox = origin.x + CGFloat(cell.c) * pitch + cellSize / 2
                    let oy = origin.y + CGFloat(cell.r) * pitch + cellSize / 2
                    for j in 0..<3 {
                        let seed = i * 17 + j * 131
                        let angle = Double(prand(seed)) * 2 * .pi
                        let speed = cellSize * (2.5 + 3 * prand(seed + 1))
                        let x = ox + CGFloat(cos(angle)) * speed * progress
                        let y = oy + CGFloat(sin(angle)) * speed * progress + cellSize * 5 * progress * progress
                        let side = cellSize * (0.14 + 0.14 * prand(seed + 2))
                        var ctx = g
                        ctx.translateBy(x: x, y: y)
                        ctx.rotate(by: .degrees(Double(progress * 540 * (prand(seed + 3) - 0.5))))
                        ctx.opacity = Double(1 - progress)
                        ctx.fill(
                            Path(roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side),
                                 cornerRadius: side * 0.3),
                            with: .color(colors[(i + j) % max(colors.count, 1)])
                        )
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Combo banner

/// A big "Combo N" splash over the board that grows with the streak.
struct ComboBanner: View {
    let streak: Int
    @State private var appeared = false

    var body: some View {
        HStack(spacing: 10) {
            Text("Combo")
                .font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundStyle(
                    LinearGradient(colors: [.white, Color(red: 1, green: 0.88, blue: 0.55)],
                                   startPoint: .top, endPoint: .bottom)
                )
            Text("\(streak)")
                .font(.system(size: 64, weight: .black, design: .rounded))
                .foregroundStyle(
                    LinearGradient(colors: [Color(red: 1, green: 0.88, blue: 0.35), Color(red: 0.95, green: 0.6, blue: 0.1)],
                                   startPoint: .top, endPoint: .bottom)
                )
        }
        .shadow(color: .black.opacity(0.45), radius: 3, y: 3)
        .shadow(color: Color(red: 1, green: 0.75, blue: 0.2).opacity(0.8), radius: 18)
        .rotationEffect(.degrees(appeared ? -4 : 10))
        .scaleEffect(appeared ? 1 : 0.2)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.spring(duration: 0.4, bounce: 0.55)) { appeared = true }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Rainbow streak border

/// A rotating rainbow glow around the board while a clear streak is alive.
struct RainbowBorder: View {
    let cornerRadius: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            let angle = Angle(degrees: context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4) * 90)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    AngularGradient(colors: rainbowColors + [rainbowColors[0]], center: .center, angle: angle),
                    lineWidth: 5
                )
                .shadow(color: .white.opacity(0.35), radius: 8)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Board clear celebration

/// Full-screen payoff for emptying the board: white flash, confetti storm,
/// "BOARD CLEAR!" and the incoming theme's name.
struct BoardClearCelebration: View {
    let themeName: String
    let charm: String

    @State private var start = Date()
    @State private var appeared = false

    private static let life: Double = 2.1

    var body: some View {
        ZStack {
            // Radial flash
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSince(start)
                let fade = max(0, 1 - t / 0.7)
                RadialGradient(colors: [.white.opacity(0.75 * fade), .clear],
                               center: .center, startRadius: 0, endRadius: 420)
                    .ignoresSafeArea()
            }

            confetti

            VStack(spacing: 14) {
                Text("BOARD CLEAR!")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(colors: rainbowColors, startPoint: .leading, endPoint: .trailing)
                    )
                    .shadow(color: .black.opacity(0.5), radius: 4, y: 3)
                    .scaleEffect(appeared ? 1 : 0.3)
                    .rotationEffect(.degrees(appeared ? 0 : 6))

                HStack(spacing: 8) {
                    Text(charm)
                    Text("New theme: \(themeName)")
                        .font(.system(.headline, design: .rounded).weight(.heavy))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Capsule().fill(.black.opacity(0.55)))
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 18)
            }
        }
        .onAppear {
            withAnimation(.spring(duration: 0.5, bounce: 0.5)) { appeared = true }
        }
        .allowsHitTesting(false)
    }

    private var confetti: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(start)
            Canvas { g, size in
                guard t >= 0, t < Self.life else { return }
                let progress = CGFloat(t / Self.life)
                let center = CGPoint(x: size.width / 2, y: size.height * 0.42)
                for i in 0..<56 {
                    let angle = Double(i) / 56 * 2 * .pi + Double(prand(i)) * 0.5
                    let speed = size.width * (0.5 + 0.7 * prand(i + 99))
                    let x = center.x + CGFloat(cos(angle)) * speed * progress
                    let y = center.y + CGFloat(sin(angle)) * speed * progress * 0.8
                        + size.height * 0.55 * progress * progress
                    let w = 7 + 6 * prand(i + 7)
                    var ctx = g
                    ctx.translateBy(x: x, y: y)
                    ctx.rotate(by: .degrees(Double(progress * 720 * (prand(i + 3) - 0.5))))
                    ctx.opacity = Double(min(1, 2.5 * (1 - progress)))
                    ctx.fill(
                        Path(roundedRect: CGRect(x: -w / 2, y: -w * 0.35, width: w, height: w * 0.7),
                             cornerRadius: 2),
                        with: .color(rainbowColors[i % rainbowColors.count])
                    )
                }
            }
            .ignoresSafeArea()
        }
    }
}

// MARK: - Tournament timer

/// A circular countdown that turns into a shaking, flashing red panic dial
/// for the final ten seconds.
struct TimerRing: View {
    let remaining: Int
    let total: Int
    let ink: Color

    private var low: Bool { remaining <= 10 }
    private var fraction: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(remaining) / CGFloat(total)
    }

    private static let panicRed = Color(red: 1, green: 0.31, blue: 0.37)

    var body: some View {
        let ringColor = low ? Self.panicRed : Color(red: 0.43, green: 0.91, blue: 0.85)
        let dial = low ? 92.0 : 74.0

        TimelineView(.animation(paused: !low)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let pulse = low ? 0.5 + 0.5 * sin(t * 9) : 0
            let jitter = low ? sin(t * 31) * 2.5 : 0

            ZStack {
                Circle()
                    .stroke(ink.opacity(0.15), lineWidth: low ? 8 : 6)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(ringColor, style: .init(lineWidth: low ? 8 : 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: ringColor.opacity(0.4 + 0.6 * pulse), radius: 4 + 8 * pulse)

                Text(String(format: "%d:%02d", remaining / 60, remaining % 60))
                    .font(.system(size: low ? 26 : 20, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(low ? Self.panicRed : ink)
                    .shadow(color: Self.panicRed.opacity(0.8 * pulse), radius: 8 * pulse)
                    .scaleEffect(1 + 0.1 * pulse)
                    .rotationEffect(.degrees(jitter))
            }
            .frame(width: dial, height: dial)
            .scaleEffect(low ? 1 + 0.04 * pulse : 1)
        }
        .animation(.spring(duration: 0.4, bounce: 0.4), value: low)
    }
}

/// A red heartbeat glow around the whole screen during the final seconds.
struct PanicVignette: View {
    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let pulse = 0.5 + 0.5 * sin(t * 9)
            Rectangle()
                .strokeBorder(Color(red: 1, green: 0.25, blue: 0.32).opacity(0.25 + 0.45 * pulse), lineWidth: 22)
                .blur(radius: 26)
                .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }
}
