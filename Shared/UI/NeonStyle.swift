import SwiftUI

extension Color {
    /// `Color(hex: 0x2BE37A)` — sRGB, opaque.
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1
        )
    }
}

/// The three metrics that get a neon ring.
enum RingKind: CaseIterable, Sendable {
    case mrr
    case today
    case trials

    var title: String {
        switch self {
        case .mrr: "MRR"
        case .today: "Per day"
        case .trials: "Trials"
        }
    }

    var symbolName: String {
        switch self {
        case .mrr: "dollarsign"
        case .today: "sun.max.fill"
        case .trials: "hourglass"
        }
    }

    /// Neon colors for black surfaces.
    var neon: Color {
        switch self {
        case .mrr: Color(hex: 0x2BE37A)
        case .today: Color(hex: 0xBF8CFF)
        case .trials: Color(hex: 0xFFD60A)
        }
    }

    /// Deeper variants that keep contrast on the light background.
    var neonOnLight: Color {
        switch self {
        case .mrr: Color(hex: 0x12A858)
        case .today: Color(hex: 0x8E4FE0)
        case .trials: Color(hex: 0xC99700)
        }
    }
}

/// Pure black "hardware" surface shared by the edge tab, the hover bubble and dark surfaces.
enum HardwareStyle {
    static let black = Color(hex: 0x000000)
    static let ringTrack = Color(hex: 0x222222)
    static let barTrack = Color(hex: 0x2A2A2A)
    static let mutedText = Color.white.opacity(0.55)
}

/// A progress ring with a round-capped neon arc, a soft glow and a small glyph in the middle.
struct NeonRing: View {
    let progress: Double
    let color: Color
    let track: Color
    var symbolName: String?
    var symbolColor: Color = .white
    var diameter: CGFloat = 46
    var lineWidth: CGFloat = 4
    var glow: Bool = true

    private var clamped: Double {
        let p = progress.isFinite ? min(max(progress, 0), 1) : 0
        // Keep a sliver visible so a tiny-but-nonzero value still reads as "started".
        return p > 0 ? max(p, 0.03) : 0
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, lineWidth: lineWidth)

            if clamped > 0 {
                Circle()
                    .trim(from: 0, to: clamped)
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: glow ? color.opacity(0.55) : .clear, radius: lineWidth * 1.1)
            }

            if let symbolName {
                Image(systemName: symbolName)
                    .font(.system(size: diameter * 0.26, weight: .bold))
                    .foregroundStyle(symbolColor)
            }
        }
        .padding(lineWidth / 2)
        .frame(width: diameter, height: diameter)
    }
}
