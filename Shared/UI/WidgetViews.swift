import SwiftUI

struct WidgetContainerBackground: View {
    let palette: ThemePalette

    var body: some View {
        switch palette.resolved {
        case .light, .dark:
            palette.opaqueBackground
        case .glass:
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                Color.black.opacity(palette.glassTintOpacity)
            }
        }
    }
}

struct DeltaPillView: View {
    let percent: Double
    let palette: ThemePalette
    var compact: Bool = false

    private var tone: MetricTone {
        percent >= 0 ? .positive : .negative
    }

    var body: some View {
        let style = palette.pillStyle(for: tone)
        Text(CurrencyFormatter.formatDeltaPercent(percent))
            .font(.system(size: compact ? 10 : 11, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(style.text)
            .padding(.horizontal, compact ? 5.5 : 7)
            .padding(.vertical, compact ? 1.5 : 2.5)
            .background(
                Capsule(style: .continuous)
                    .fill(style.background)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(style.border, lineWidth: 0.75)
            )
            .lineLimit(1)
    }
}

struct StaleIndicatorBadge: View {
    let palette: ThemePalette
    var compact: Bool = true

    var body: some View {
        let style = palette.pillStyle(for: .warning)
        HStack(spacing: 3) {
            Image(systemName: "clock.badge.exclamationmark")
                .font(.system(size: compact ? 8.5 : 9.5, weight: .semibold))
            Text("Stale")
                .font(.system(size: compact ? 9 : 10, weight: .semibold))
        }
        .foregroundStyle(style.text)
        .padding(.horizontal, compact ? 5 : 6.5)
        .padding(.vertical, compact ? 1.5 : 2)
        .background(
            Capsule(style: .continuous)
                .fill(style.background)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(style.border, lineWidth: 0.75)
        )
        .lineLimit(1)
    }
}

struct UnconfiguredWidgetView: View {
    let title: String
    let palette: ThemePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 5) {
                Image(systemName: "key.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(palette.tertiaryText)

                Text("Open IndieMRR to add your RevenueCat key")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(3)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - Small "MRR" Widget View

struct MRRWidgetView: View {
    let snapshot: WidgetSnapshot
    let palette: ThemePalette
    var now: Date = Date()

    var body: some View {
        if !snapshot.isConfigured {
            UnconfiguredWidgetView(title: "MRR", palette: palette)
        } else {
            let isStale = snapshot.isStale(at: now)
            let sparklineTone: MetricTone = {
                if let delta = snapshot.delta30dPercent {
                    return delta >= 0 ? .positive : .negative
                }
                return .positive
            }()
            let sparklineColor = palette.pillStyle(for: sparklineTone).text

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text("MRR")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.4)
                        .foregroundStyle(palette.secondaryText)

                    Spacer(minLength: 4)

                    if isStale {
                        StaleIndicatorBadge(palette: palette)
                    } else if snapshot.delta30dPercent != nil {
                        Text("30d")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(palette.tertiaryText)
                    }
                }

                Spacer(minLength: 6)

                Text(CurrencyFormatter.formatCompactCurrency(snapshot.totalMRR, symbol: snapshot.currencySymbol))
                    .font(.system(size: 29, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                HStack(spacing: 5) {
                    if let delta = snapshot.delta30dPercent {
                        DeltaPillView(percent: delta, palette: palette, compact: true)
                    } else {
                        Text("Tracking 30d trend")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(palette.tertiaryText)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 5)

                Spacer(minLength: 8)

                SparklineView(
                    values: snapshot.sparklineValues,
                    strokeColor: sparklineColor,
                    emptyColor: palette.divider,
                    lineWidth: 2.0
                )
                .frame(height: 36)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Small "Today" Widget View

struct TodayWidgetView: View {
    let snapshot: WidgetSnapshot
    let palette: ThemePalette
    var now: Date = Date()

    var body: some View {
        if !snapshot.isConfigured {
            UnconfiguredWidgetView(title: "Today", palette: palette)
        } else {
            let isStale = snapshot.isStale(at: now)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text("Today")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)

                    Spacer(minLength: 4)

                    if isStale {
                        StaleIndicatorBadge(palette: palette)
                    } else {
                        Text("Overview")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(palette.tertiaryText)
                    }
                }

                Spacer(minLength: 8)

                VStack(spacing: 0) {
                    todayRow(
                        label: "New customers",
                        value: CurrencyFormatter.formatCount(snapshot.newCustomers),
                        palette: palette
                    )
                    rowDivider(palette: palette)
                    todayRow(
                        label: "Active trials",
                        value: CurrencyFormatter.formatCount(snapshot.activeTrials),
                        palette: palette
                    )
                    rowDivider(palette: palette)
                    todayRow(
                        label: "Active subs",
                        value: CurrencyFormatter.formatCount(snapshot.activeSubscriptions),
                        palette: palette
                    )
                    rowDivider(palette: palette)
                    todayRow(
                        label: "Revenue 28d",
                        value: CurrencyFormatter.formatCompactCurrency(
                            snapshot.totalRevenue28d,
                            symbol: snapshot.currencySymbol
                        ),
                        palette: palette,
                        emphasize: true
                    )
                }

                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func todayRow(
        label: String,
        value: String,
        palette: ThemePalette,
        emphasize: Bool = false
    ) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(palette.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 4)

            Text(value)
                .font(.system(size: 12.5, weight: emphasize ? .bold : .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(emphasize ? palette.pillStyle(for: .positive).text : palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.vertical, 5.5)
    }

    @ViewBuilder
    private func rowDivider(palette: ThemePalette) -> some View {
        Rectangle()
            .fill(palette.divider)
            .frame(height: 1)
    }
}

// MARK: - Medium "Apps" Widget View

struct AppsWidgetView: View {
    let snapshot: WidgetSnapshot
    let palette: ThemePalette
    var now: Date = Date()

    var body: some View {
        if !snapshot.isConfigured {
            UnconfiguredWidgetView(title: "Apps", palette: palette)
        } else {
            let isStale = snapshot.isStale(at: now)
            let top = snapshot.topProjects
            let maxMRR = max(top.map(\.mrr).max() ?? 1, 1)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text("Apps")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)

                    Spacer(minLength: 6)

                    if isStale {
                        StaleIndicatorBadge(palette: palette)
                    }

                    Text("\(CurrencyFormatter.formatCompactCurrency(snapshot.totalMRR, symbol: snapshot.currencySymbol)) MRR")
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 10)

                if top.isEmpty {
                    Spacer(minLength: 0)
                    Text("No RevenueCat projects found yet.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .center)
                    Spacer(minLength: 0)
                } else {
                    VStack(spacing: 10) {
                        ForEach(Array(top.enumerated()), id: \.element.id) { index, project in
                            appRow(
                                project: project,
                                ratio: project.mrr > 0 ? max(0.05, project.mrr / maxMRR) : 0,
                                barColor: palette.projectBarColor(at: index),
                                currencySymbol: snapshot.currencySymbol,
                                palette: palette
                            )
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func appRow(
        project: ProjectSnapshot,
        ratio: Double,
        barColor: Color,
        currencySymbol: String,
        palette: ThemePalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(project.name)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                Text("\(CurrencyFormatter.formatCount(project.activeTrials)) trials · \(CurrencyFormatter.formatCount(project.activeSubscriptions)) active")
                    .font(.system(size: 10.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)

                Text(CurrencyFormatter.formatCompactCurrency(project.mrr, symbol: currencySymbol))
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .frame(minWidth: 46, alignment: .trailing)
            }

            GeometryReader { proxy in
                let clamped = min(max(ratio, 0), 1)
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(palette.barTrackBackground)

                    if clamped > 0 {
                        Capsule(style: .continuous)
                            .fill(barColor)
                            .frame(width: max(6, proxy.size.width * CGFloat(clamped)))
                    }
                }
            }
            .frame(height: 6)
        }
    }
}
