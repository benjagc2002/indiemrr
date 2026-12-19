import SwiftUI

/// One ring's worth of data derived from a snapshot.
struct RingMetric: Identifiable, Equatable {
    let kind: RingKind
    let progress: Double
    let valueText: String

    var id: String { kind.title }

    /// The three ring metrics in display order: MRR (goal progress), per-day revenue, trials.
    static func metrics(for snapshot: WidgetSnapshot) -> [RingMetric] {
        let symbol = snapshot.currencySymbol
        guard snapshot.isConfigured else {
            return RingKind.allCases.map { RingMetric(kind: $0, progress: 0, valueText: "—") }
        }
        return [
            RingMetric(
                kind: .mrr,
                progress: snapshot.goalFraction,
                valueText: CurrencyFormatter.formatCompactCurrency(snapshot.totalMRR, symbol: symbol)
            ),
            RingMetric(
                kind: .today,
                progress: snapshot.dailyRevenueFraction,
                valueText: CurrencyFormatter.formatCompactCurrency(snapshot.dailyRevenue, symbol: symbol) + "/d"
            ),
            RingMetric(
                kind: .trials,
                progress: snapshot.trialShareFraction,
                valueText: CurrencyFormatter.formatCount(snapshot.activeTrials)
            )
        ]
    }
}

/// A ring with its value (and optionally its title) underneath, themed by `ThemePalette`.
struct LabeledRing: View {
    let metric: RingMetric
    let palette: ThemePalette
    var diameter: CGFloat = 54
    var lineWidth: CGFloat = 4
    var valueSize: CGFloat = 15
    var showTitle: Bool = true

    var body: some View {
        VStack(spacing: 3) {
            NeonRing(
                progress: metric.progress,
                color: palette.ringColor(metric.kind),
                track: palette.ringTrack,
                symbolName: metric.kind.symbolName,
                symbolColor: palette.ringGlyph,
                diameter: diameter,
                lineWidth: lineWidth,
                glow: palette.resolved != .light
            )

            Text(metric.valueText)
                .font(.system(size: valueSize, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            if showTitle {
                Text(metric.kind.title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)
            }
        }
    }
}
