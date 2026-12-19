import SwiftUI

/// What IndieMRR shows inside the open edge shape, laid out per shape kind. Always on a dark surface.
struct IndieMRREdgeContent: View {
    let summary: EdgeSummary
    let kind: EdgeShapeKind
    let size: CGSize

    var body: some View {
        switch kind {
        case .notch:
            EdgeNotchLayout(summary: summary, size: size)
        case .corner(let corner):
            EdgeCornerLayout(summary: summary, corner: corner, size: size)
        case .drawer:
            if size.height < 170 {
                EdgeNotchLayout(summary: summary, size: size)
            } else {
                EdgeDrawerLayout(summary: summary, size: size)
            }
        }
    }
}

private enum EdgeInk {
    static let primary = Color.white
    static let secondary = Color.white.opacity(0.66)
    static let tertiary = Color.white.opacity(0.46)
    static let hairline = Color.white.opacity(0.10)
}

private func t(_ key: String) -> String { NSLocalizedString(key, comment: "") }

private extension EdgeSummary {
    var dataColor: Color { deltaIsUp ? NubPalette.green : NubPalette.red }
}

// MARK: - Pieces

private struct EdgeLabel: View {
    var body: some View {
        Text(t("indiemrr.edge.title").uppercased())
            .font(.system(size: 9, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(EdgeInk.secondary)
    }
}

private struct EdgeValue: View {
    let summary: EdgeSummary
    var size: CGFloat = 30

    var body: some View {
        MonoAmount.text(summary.valueText, size: size, weight: .semibold, tracking: -1)
            .foregroundStyle(EdgeInk.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
    }
}

/// "▲ 12% · 51% of goal"; the failure notice replaces it when the last refresh failed.
private struct EdgeSubline: View {
    let summary: EdgeSummary

    var body: some View {
        Group {
            if summary.needsAttention {
                Text(t("indiemrr.edge.failed")).foregroundStyle(NubPalette.red)
            } else if let delta = summary.deltaText {
                (Text(delta).foregroundStyle(summary.dataColor)
                    + Text(" · " + String(format: t("indiemrr.edge.goalShort"), summary.goalPercent))
                    .foregroundStyle(EdgeInk.secondary))
            } else {
                Text(String(format: t("indiemrr.edge.goalShort"), summary.goalPercent))
                    .foregroundStyle(EdgeInk.secondary)
            }
        }
        .font(.system(size: 10, weight: .semibold, design: .monospaced))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// Small area curve on the MRR scale; a dashed baseline while there is no history to draw.
struct EdgeCurve: View {
    let summary: EdgeSummary
    var caption = true

    var body: some View {
        GeometryReader { proxy in
            if summary.phase == .ready {
                plot(size: proxy.size)
            } else {
                baseline(size: proxy.size)
            }
        }
    }

    @ViewBuilder
    private func plot(size: CGSize) -> some View {
        let color = summary.dataColor
        let scale = MRRCurveScale(values: summary.values, goal: summary.goal)
        let top: CGFloat = 4, bottom: CGFloat = 1
        let plotHeight = max(1, size.height - top - bottom)
        let yFor: (Double) -> CGFloat = { top + plotHeight * (1 - CGFloat(scale.fraction($0))) }
        let plotWidth = max(1, size.width - 6)
        let step = plotWidth / CGFloat(max(summary.values.count - 1, 1))
        let points = summary.values.enumerated().map { CGPoint(x: CGFloat($0.offset) * step, y: yFor($0.element)) }
        let last = points[points.count - 1]

        MRRCurveView.areaPath(points, width: plotWidth, bottom: size.height)
            .fill(LinearGradient(colors: [color.opacity(0.45), color.opacity(0)], startPoint: .top, endPoint: .bottom))
        if scale.showsGoalLine {
            let gy = yFor(summary.goal)
            Path { p in
                p.move(to: CGPoint(x: 0, y: gy))
                p.addLine(to: CGPoint(x: size.width, y: gy))
            }
            .stroke(EdgeInk.tertiary, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }
        MRRCurveView.smoothPath(points)
            .stroke(color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
        ZStack {
            Circle().fill(color.opacity(0.25)).frame(width: 11, height: 11)
            Circle().fill(color).frame(width: 5, height: 5)
        }
        .position(x: last.x, y: last.y)
    }

    @ViewBuilder
    private func baseline(size: CGSize) -> some View {
        let y = size.height * 0.5
        Path { p in
            p.move(to: CGPoint(x: 0, y: y))
            p.addLine(to: CGPoint(x: size.width, y: y))
        }
        .stroke(EdgeInk.tertiary, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [3, 5]))
        if caption, summary.phase == .buildingHistory, size.height >= 30 {
            Text(t("indiemrr.edge.building"))
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(EdgeInk.tertiary)
                .lineLimit(1)
                .position(x: size.width / 2, y: y + 11)
        }
    }
}

/// Shown instead of numbers until a RevenueCat key exists.
private struct EdgeSetup: View {
    var compact = false
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: 3) {
            HStack(spacing: 6) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(NubPalette.green)
                Text(t("indiemrr.edge.setupTitle"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(EdgeInk.primary)
                    .lineLimit(1)
            }
            Text(t(compact ? "indiemrr.edge.setupShort" : "indiemrr.edge.setupBody"))
                .font(.system(size: 10))
                .foregroundStyle(EdgeInk.secondary)
                .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Layouts

private struct EdgeCornerLayout: View {
    let summary: EdgeSummary
    let corner: EdgeCorner
    let size: CGSize

    private var onRight: Bool { corner == .topRight || corner == .bottomRight }
    private var onBottom: Bool { corner == .bottomLeft || corner == .bottomRight }

    var body: some View {
        let h: HorizontalAlignment = onRight ? .trailing : .leading
        VStack(alignment: h, spacing: 4) {
            if onBottom { curve }
            readout(h)
            if !onBottom { curve }
        }
        .frame(width: size.width, height: size.height, alignment: Alignment(horizontal: h, vertical: onBottom ? .bottom : .top))
    }

    @ViewBuilder
    private var curve: some View {
        EdgeCurve(summary: summary)
            .frame(maxWidth: .infinity, minHeight: 20, maxHeight: .infinity)
    }

    @ViewBuilder
    private func readout(_ h: HorizontalAlignment) -> some View {
        if summary.phase == .notConnected {
            EdgeSetup(alignment: h)
        } else {
            VStack(alignment: h, spacing: 0) {
                EdgeLabel()
                EdgeValue(summary: summary, size: 30)
                EdgeSubline(summary: summary)
            }
        }
    }
}

private struct EdgeNotchLayout: View {
    let summary: EdgeSummary
    let size: CGSize

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            if summary.phase == .notConnected {
                EdgeSetup(compact: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    EdgeLabel()
                    EdgeValue(summary: summary, size: 30)
                    EdgeSubline(summary: summary)
                }
                .fixedSize(horizontal: true, vertical: false)
            }
            EdgeCurve(summary: summary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 6)
        }
        .frame(width: size.width, height: size.height, alignment: .center)
    }
}

private struct EdgeDrawerLayout: View {
    let summary: EdgeSummary
    let size: CGSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if summary.phase == .notConnected {
                EdgeSetup()
                EdgeCurve(summary: summary).frame(maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    EdgeLabel()
                    EdgeValue(summary: summary, size: 32)
                    EdgeSubline(summary: summary)
                }
                EdgeCurve(summary: summary)
                    .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
                Rectangle().fill(EdgeInk.hairline).frame(height: 1)
                HStack(spacing: 0) {
                    metric(t("indiemrr.edge.activeSubs"), summary.activeSubs)
                    metric(t("indiemrr.edge.trials"), summary.trials)
                    metric(t("indiemrr.edge.revenue28"), summary.revenue28d)
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            MonoAmount.text(value, size: 14, weight: .semibold, tracking: -0.3)
                .foregroundStyle(EdgeInk.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label.uppercased())
                .font(.system(size: 7.5, weight: .semibold))
                .tracking(0.4)
                .foregroundStyle(EdgeInk.tertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }
}
