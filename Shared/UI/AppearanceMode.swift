import SwiftUI

enum ResolvedAppearance: Equatable, Sendable {
    case light
    case dark
    case glass

    static func resolve(
        mode: AppearanceMode,
        systemColorScheme: ColorScheme,
        reduceTransparency: Bool
    ) -> ResolvedAppearance {
        switch mode {
        case .automatic:
            return systemColorScheme == .dark ? .dark : .light
        case .light:
            return .light
        case .dark:
            return .dark
        case .glass:
            return reduceTransparency ? .dark : .glass
        }
    }
}

enum MetricTone: Sendable {
    case positive
    case negative
    case warning
    case accent
}

struct PillStyle: Sendable {
    let text: Color
    let background: Color
    let border: Color
}

struct ThemePalette: Sendable {
    let resolved: ResolvedAppearance
    let increaseContrast: Bool

    var preferredColorScheme: ColorScheme {
        switch resolved {
        case .light: .light
        case .dark, .glass: .dark
        }
    }

    var opaqueBackground: Color {
        switch resolved {
        case .light:
            Color(red: 0xF6 / 255.0, green: 0xF6 / 255.0, blue: 0xF7 / 255.0)
        case .dark:
            HardwareStyle.black
        case .glass:
            Color.clear
        }
    }

    /// Black tint laid over the blur so Glass still reads as a near-black hardware surface.
    var glassTintOpacity: Double {
        increaseContrast ? 0.74 : 0.60
    }

    /// Neon on black (Dark/Glass), deeper hues on the light surface.
    func ringColor(_ kind: RingKind) -> Color {
        resolved == .light ? kind.neonOnLight : kind.neon
    }

    var ringTrack: Color {
        switch resolved {
        case .light: Color.black.opacity(0.09)
        case .dark: HardwareStyle.ringTrack
        case .glass: Color.white.opacity(0.16)
        }
    }

    /// Glyph color inside rings.
    var ringGlyph: Color {
        resolved == .light ? Color(red: 0x14 / 255.0, green: 0x14 / 255.0, blue: 0x16 / 255.0) : .white
    }

    var primaryText: Color {
        switch resolved {
        case .light:
            Color(red: 0x14 / 255.0, green: 0x14 / 255.0, blue: 0x16 / 255.0)
        case .dark:
            Color.white
        case .glass:
            Color.white
        }
    }

    var secondaryText: Color {
        switch resolved {
        case .light:
            Color(red: 0x5A / 255.0, green: 0x5A / 255.0, blue: 0x62 / 255.0)
        case .dark:
            Color.white.opacity(0.72)
        case .glass:
            Color.white.opacity(increaseContrast ? 0.90 : 0.78)
        }
    }

    var tertiaryText: Color {
        switch resolved {
        case .light:
            Color(red: 0x76 / 255.0, green: 0x76 / 255.0, blue: 0x80 / 255.0)
        case .dark:
            Color.white.opacity(0.52)
        case .glass:
            Color.white.opacity(increaseContrast ? 0.80 : 0.62)
        }
    }

    var divider: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.08)
        case .dark:
            Color.white.opacity(0.08)
        case .glass:
            Color.white.opacity(0.14)
        }
    }

    var rowHoverBackground: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.045)
        case .dark:
            Color.white.opacity(0.06)
        case .glass:
            Color.white.opacity(0.11)
        }
    }

    var bannerBackground: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.04)
        case .dark:
            Color.white.opacity(0.06)
        case .glass:
            Color.black.opacity(0.24)
        }
    }

    var cardBackground: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.035)
        case .dark:
            Color.white.opacity(0.07)
        case .glass:
            Color.white.opacity(0.10)
        }
    }

    var barTrackBackground: Color {
        switch resolved {
        case .light:
            Color.black.opacity(0.07)
        case .dark:
            HardwareStyle.barTrack
        case .glass:
            Color.white.opacity(0.18)
        }
    }

    func pillStyle(for tone: MetricTone) -> PillStyle {
        switch resolved {
        case .light:
            switch tone {
            case .positive:
                return PillStyle(
                    text: Color(red: 0.09, green: 0.48, blue: 0.21),
                    background: Color(red: 0.16, green: 0.68, blue: 0.32).opacity(0.14),
                    border: Color(red: 0.16, green: 0.68, blue: 0.32).opacity(0.24)
                )
            case .accent:
                return PillStyle(
                    text: Color(red: 0.04, green: 0.36, blue: 0.82),
                    background: Color(red: 0.08, green: 0.46, blue: 0.96).opacity(0.13),
                    border: Color(red: 0.08, green: 0.46, blue: 0.96).opacity(0.22)
                )
            case .warning:
                return PillStyle(
                    text: Color(red: 0.58, green: 0.36, blue: 0.00),
                    background: Color(red: 0.95, green: 0.69, blue: 0.05).opacity(0.18),
                    border: Color(red: 0.84, green: 0.56, blue: 0.00).opacity(0.26)
                )
            case .negative:
                return PillStyle(
                    text: Color(red: 0.74, green: 0.11, blue: 0.14),
                    background: Color(red: 0.90, green: 0.18, blue: 0.20).opacity(0.13),
                    border: Color(red: 0.90, green: 0.18, blue: 0.20).opacity(0.24)
                )
            }

        case .dark:
            switch tone {
            case .positive:
                return PillStyle(
                    text: RingKind.mrr.neon,
                    background: RingKind.mrr.neon.opacity(0.16),
                    border: RingKind.mrr.neon.opacity(0.32)
                )
            case .accent:
                return PillStyle(
                    text: Color(red: 0.48, green: 0.76, blue: 1.00),
                    background: Color(red: 0.20, green: 0.55, blue: 1.00).opacity(0.20),
                    border: Color(red: 0.36, green: 0.68, blue: 1.00).opacity(0.28)
                )
            case .warning:
                return PillStyle(
                    text: RingKind.trials.neon,
                    background: RingKind.trials.neon.opacity(0.16),
                    border: RingKind.trials.neon.opacity(0.32)
                )
            case .negative:
                return PillStyle(
                    text: Color(red: 1.00, green: 0.52, blue: 0.52),
                    background: Color(red: 0.96, green: 0.26, blue: 0.26).opacity(0.20),
                    border: Color(red: 1.00, green: 0.40, blue: 0.40).opacity(0.30)
                )
            }

        case .glass:
            switch tone {
            case .positive:
                return PillStyle(
                    text: RingKind.mrr.neon,
                    background: RingKind.mrr.neon.opacity(0.18),
                    border: RingKind.mrr.neon.opacity(0.38)
                )
            case .accent:
                return PillStyle(
                    text: Color(red: 0.66, green: 0.86, blue: 1.00),
                    background: Color(red: 0.14, green: 0.48, blue: 0.96).opacity(0.34),
                    border: Color(red: 0.52, green: 0.78, blue: 1.00).opacity(0.42)
                )
            case .warning:
                return PillStyle(
                    text: Color(red: 1.00, green: 0.90, blue: 0.48),
                    background: Color(red: 0.88, green: 0.62, blue: 0.04).opacity(0.34),
                    border: Color(red: 1.00, green: 0.84, blue: 0.32).opacity(0.42)
                )
            case .negative:
                return PillStyle(
                    text: Color(red: 1.00, green: 0.66, blue: 0.66),
                    background: Color(red: 0.88, green: 0.18, blue: 0.20).opacity(0.36),
                    border: Color(red: 1.00, green: 0.50, blue: 0.50).opacity(0.44)
                )
            }
        }
    }

    func projectBarColor(at index: Int) -> Color {
        switch resolved {
        case .light:
            switch index % 3 {
            case 0: RingKind.mrr.neonOnLight
            case 1: RingKind.today.neonOnLight
            default: RingKind.trials.neonOnLight
            }
        case .dark, .glass:
            switch index % 3 {
            case 0: RingKind.mrr.neon
            case 1: RingKind.today.neon
            default: RingKind.trials.neon
            }
        }
    }
}
