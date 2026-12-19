import SwiftUI

/// Identity colours of the MRR face.
enum NubPalette {
    static let green = Color(hex: 0x2BE37A)
    static let green2 = Color(hex: 0x12B866)
    static let red = Color(hex: 0xFF453A)
    static let tileTop = Color(hex: 0x232326)
    static let tileBottom = Color(hex: 0x050506)
    static let ringTrack = Color(hex: 0x202023)
}

/// Round black tile with a `dollarsign` inside a circular goal ring (starts at 12 o'clock). No glow.
struct MRRBadge: View {
    var fraction: Double
    var ringSide: CGFloat = EdgeNubMetrics.ringSide
    var tileSide: CGFloat = EdgeNubMetrics.tileSide
    var ringWidth: CGFloat = EdgeNubMetrics.ringWidth
    var symbolSize: CGFloat = 17
    var track: Color = NubPalette.ringTrack
    var ringColor: Color = NubPalette.green

    var body: some View {
        ZStack {
            GoalRing(fraction: fraction, color: ringColor, track: track, width: ringWidth)
                .frame(width: ringSide, height: ringSide)
            Circle()
                .fill(LinearGradient(colors: [NubPalette.tileTop, NubPalette.tileBottom],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                .frame(width: tileSide, height: tileSide)
            Image(systemName: "dollarsign")
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(LinearGradient(colors: [NubPalette.green, NubPalette.green2],
                                                startPoint: .top, endPoint: .bottom))
        }
    }
}

struct GoalRing: View {
    var fraction: Double
    var color: Color
    var track: Color
    var width: CGFloat

    var body: some View {
        let f = min(0.999, max(0, fraction.isFinite ? fraction : 0))
        let shape = Circle().inset(by: width / 2)
        ZStack {
            shape.stroke(track, lineWidth: width)
            shape.trim(from: 0, to: f)
                .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(min(1, f * 60))
        }
    }
}

/// Ten dots; the lit ones in the data colour.
struct DotBar: View {
    var fraction: Double?
    var color: Color = NubPalette.green
    var unlit: Color = Color.white.opacity(0.15)
    var dot: CGFloat = 4
    var spacing: CGFloat = 2

    var body: some View {
        let lit = EdgeNubMetrics.litDots(fraction: fraction)
        HStack(spacing: spacing) {
            ForEach(0..<EdgeNubMetrics.dots, id: \.self) { i in
                Circle()
                    .fill(i < lit ? color : unlit)
                    .frame(width: dot, height: dot)
            }
        }
        .animation(.easeOut(duration: 0.3), value: lit)
    }
}

/// Main number; rolls up from zeros when it becomes focused.
struct RollingValue: View {
    var text: String
    var focused: Bool
    var animated: Bool
    @State private var shown: String

    init(text: String, focused: Bool, animated: Bool) {
        self.text = text; self.focused = focused; self.animated = animated
        _shown = State(initialValue: text)
    }

    var body: some View {
        Text(shown)
            .monospacedDigit()
            .contentTransition(.numericText())
            .onChange(of: focused) { _, now in
                guard now, animated else { shown = text; return }
                var t = Transaction(); t.disablesAnimations = true
                withTransaction(t) { shown = Self.zeroed(text) }
                DispatchQueue.main.async {
                    withAnimation(.easeOut(duration: 0.55)) { shown = text }
                }
            }
            .onChange(of: text) { _, new in
                if animated { withAnimation(.easeOut(duration: 0.4)) { shown = new } } else { shown = new }
            }
    }

    static func zeroed(_ text: String) -> String {
        String(text.map { $0.isNumber && $0.isASCII ? "0" : $0 })
    }
}
