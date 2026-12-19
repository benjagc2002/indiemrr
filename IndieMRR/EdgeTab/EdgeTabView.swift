import SwiftUI

/// Always-dark "hardware" palette used by the edge tab and the hover bubble, independent of the
/// popover's appearance mode.
private let hardwarePalette = ThemePalette(resolved: .dark, increaseContrast: false)

/// The tab artwork: black silhouette fused with the screen edge and three stacked neon rings.
struct EdgeTabView: View {
    let snapshot: WidgetSnapshot
    var side: EdgeSide = .right

    var body: some View {
        let size = EdgeTabLayout.tabSize
        let inset = size.width * EdgeTabShape.bodyInsetFraction

        ZStack {
            EdgeTabShape(side: side)
                .fill(HardwareStyle.black)

            VStack(spacing: 9) {
                ForEach(RingMetric.metrics(for: snapshot)) { metric in
                    LabeledRing(
                        metric: metric,
                        palette: hardwarePalette,
                        diameter: 46,
                        lineWidth: 4,
                        valueSize: 14,
                        showTitle: false
                    )
                }
            }
            .frame(width: size.width - inset)
            .frame(maxWidth: .infinity, alignment: side == .right ? .trailing : .leading)
        }
        .frame(width: size.width, height: size.height)
    }
}

/// The hover bubble: MRR, 30-day delta, huge number, sparkline, goal bar and top apps.
struct EdgeBubbleView: View {
    let snapshot: WidgetSnapshot
    var side: EdgeSide = .right
    var tailY: CGFloat = 80
    var height: CGFloat = EdgeTabLayout.bubbleHeight

    var body: some View {
        let palette = hardwarePalette
        let tail = EdgeTabLayout.tailWidth
        let green = RingKind.mrr.neon
        let percent = GoalProgress.percent(value: snapshot.totalMRR, goal: snapshot.effectiveGoal)

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("MRR")
                    .font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 6)
                if let delta = snapshot.delta30dPercent {
                    Text("\(CurrencyFormatter.formatDeltaPercent(delta)) vs 30d")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(delta >= 0 ? green : Color(hex: 0xFF453A))
                        .lineLimit(1)
                }
            }

            Text(snapshot.isConfigured
                 ? CurrencyFormatter.formatWholeCurrency(snapshot.totalMRR, symbol: snapshot.currencySymbol)
                 : "—")
                .font(.system(size: 44, weight: .bold))
                .tracking(-0.8)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.top, 1)

            SparklineView(
                values: snapshot.sparklineValues,
                strokeColor: green,
                emptyColor: palette.divider,
                lineWidth: 2.2,
                fillOpacity: 0.45
            )
            .frame(height: 46)
            .padding(.top, 4)

            HStack {
                Text("Goal \(CurrencyFormatter.formatWholeCurrency(snapshot.effectiveGoal, symbol: snapshot.currencySymbol))")
                Spacer(minLength: 4)
                Text("\(percent)%")
                    .monospacedDigit()
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(HardwareStyle.mutedText)
            .padding(.top, 10)

            GoalBar(fraction: snapshot.goalFraction, color: green)
                .frame(height: 6)
                .padding(.top, 5)

            topAppsView(palette: palette)
                .padding(.top, 10)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .padding(side == .right ? .trailing : .leading, tail)
        .frame(width: EdgeTabLayout.bubbleWidth, height: height, alignment: .topLeading)
        .background(
            BubbleShape(side: side, tailY: tailY)
                .fill(HardwareStyle.black)
        )
    }

    @ViewBuilder
    private func topAppsView(palette: ThemePalette) -> some View {
        let top = snapshot.topProjects
        if top.isEmpty {
            Text("No apps yet")
                .font(.system(size: 11))
                .foregroundStyle(HardwareStyle.mutedText)
        } else {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Array(top.enumerated()), id: \.element.id) { index, project in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(palette.projectBarColor(at: index))
                            .frame(width: 6, height: 6)
                        Text(project.name)
                            .font(.system(size: 11.5, weight: .medium))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(CurrencyFormatter.formatCompactCurrency(project.mrr, symbol: snapshot.currencySymbol))
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                    }
                }
            }
        }
    }
}

struct GoalBar: View {
    let fraction: Double
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(HardwareStyle.barTrack)
                if fraction > 0 {
                    Capsule(style: .continuous)
                        .fill(LinearGradient(
                            colors: [color.opacity(0.78), color],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: max(6, proxy.size.width * CGFloat(min(fraction, 1))))
                }
            }
        }
    }
}
