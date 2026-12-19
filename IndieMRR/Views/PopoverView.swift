import AppKit
import SwiftUI

struct PopoverView: View {
    @Bindable var store: MetricsStore

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.openWindow) private var openWindow

    private var edge: EdgeController { IndieMRREdge.shared.controller }

    private var palette: ThemePalette {
        let resolved = ResolvedAppearance.resolve(
            mode: store.appearanceMode,
            systemColorScheme: systemColorScheme,
            reduceTransparency: reduceTransparency
        )
        return ThemePalette(
            resolved: resolved,
            increaseContrast: colorSchemeContrast == .increased
        )
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let currentPalette = palette
            let now = context.date

            VStack(spacing: 0) {
                headerView(palette: currentPalette, now: now)

                Rectangle()
                    .fill(currentPalette.divider)
                    .frame(height: 1)

                contentView(palette: currentPalette, now: now)

                Rectangle()
                    .fill(currentPalette.divider)
                    .frame(height: 1)

                footerView(palette: currentPalette, now: now)
            }
            .frame(width: 356)
            .background(popoverBackground(currentPalette))
            .environment(\.colorScheme, currentPalette.preferredColorScheme)
        }
        .onAppear {
            store.refreshIfNeededOnPopoverOpen()
        }
    }

    @ViewBuilder
    private func popoverBackground(_ palette: ThemePalette) -> some View {
        if palette.resolved == .light {
            Color.white
        } else {
            PanelBackgroundView(palette: palette)
        }
    }

    @ViewBuilder
    private func headerView(palette: ThemePalette, now: Date) -> some View {
        HStack(spacing: 8) {
            Text("IndieMRR")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.primaryText)

            if store.isDemoMode {
                Text("DEMO")
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(palette.secondaryText)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(palette.bannerBackground)
                    )
            }

            Spacer()

            if store.snapshot.isStale(at: now) {
                StaleIndicatorBadge(palette: palette, compact: false)
            } else if store.snapshot.isConfigured, !store.snapshot.projects.isEmpty {
                let count = store.snapshot.projects.count
                Text("\(count) \(count == 1 ? "app" : "apps")")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func contentView(palette: ThemePalette, now: Date) -> some View {
        VStack(spacing: 0) {
            if let error = store.errorMessage {
                errorBannerView(message: error, palette: palette)
            }

            if !store.snapshot.isConfigured {
                emptyStateView(palette: palette)
            } else if store.isLoading && store.snapshot.lastUpdated == nil {
                VStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Fetching RevenueCat overview…")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            } else {
                metricsBodyView(palette: palette)
            }
        }
    }

    @ViewBuilder
    private func metricsBodyView(palette: ThemePalette) -> some View {
        let snapshot = store.snapshot
        let light = palette.resolved == .light
        let up = (snapshot.delta30dPercent ?? 0) >= 0
        let dataGreen = light ? RingKind.mrr.neonOnLight : NubPalette.green
        let dataRed = light ? Color(hex: 0xD92D20) : NubPalette.red
        let symbol = snapshot.currencySymbol

        VStack(alignment: .leading, spacing: 0) {
            // Hero: the MRR curve, edge to edge, with the number laid over it.
            ZStack(alignment: .topLeading) {
                MRRCurveView(
                    values: snapshot.sparklineValues,
                    goal: snapshot.effectiveGoal,
                    symbol: symbol,
                    lineColor: up ? dataGreen : dataRed,
                    guideColor: palette.tertiaryText.opacity(0.55),
                    labelColor: palette.tertiaryText
                )

                VStack(alignment: .leading, spacing: 1) {
                    Text("MRR")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(palette.tertiaryText)

                    MonoAmount.text(
                        CurrencyFormatter.formatWholeCurrency(snapshot.totalMRR, symbol: symbol),
                        size: 32, weight: .semibold, tracking: -1
                    )
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)

                    if let delta = snapshot.delta30dPercent {
                        Text("\(CurrencyFormatter.formatDeltaPercent(delta)) vs 30d")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(up ? dataGreen : dataRed)
                    }
                }
                .padding(.leading, 14)
                .padding(.top, 12)

                if !MRRCurveScale(values: snapshot.sparklineValues, goal: snapshot.effectiveGoal).showsGoalLine {
                    let pct = GoalProgress.percent(value: snapshot.totalMRR, goal: snapshot.effectiveGoal)
                    Text("goal \(CurrencyFormatter.formatWholeCurrency(snapshot.effectiveGoal, symbol: symbol)) · \(pct)%")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.secondaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule(style: .continuous).fill(palette.rowHoverBackground))
                        .frame(maxWidth: .infinity, alignment: .topTrailing)
                        .padding(.trailing, 14)
                        .padding(.top, 12)
                }
            }
            .frame(height: 150)
            .clipped()

            // Secondary metrics: one row, mono numbers, small uppercase labels.
            HStack(spacing: 0) {
                metricCell("Active subs", CurrencyFormatter.formatCount(snapshot.activeSubscriptions), palette: palette)
                metricDivider(palette)
                metricCell("Trials", CurrencyFormatter.formatCount(snapshot.activeTrials), palette: palette)
                metricDivider(palette)
                metricCell("Revenue 28d", CurrencyFormatter.formatCompactCurrency(snapshot.totalRevenue28d, symbol: symbol), palette: palette)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)

            Rectangle()
                .fill(palette.divider)
                .frame(height: 1)

            // Per-app breakdown: hairline-separated rows, no cards.
            VStack(alignment: .leading, spacing: 0) {
                Text("APPS")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(palette.tertiaryText)
                    .padding(.top, 11)
                    .padding(.bottom, 4)

                if snapshot.projects.isEmpty {
                    Text("No projects returned by your RevenueCat key.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.secondaryText)
                        .padding(.vertical, 8)
                } else {
                    let rows = Array(snapshot.projects.prefix(5))
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, project in
                        if index > 0 {
                            Rectangle()
                                .fill(light ? Color.black.opacity(0.06) : Color.white.opacity(0.06))
                                .frame(height: 1)
                        }
                        projectRow(project: project, symbol: symbol, palette: palette)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
        }
    }

    private func metricDivider(_ palette: ThemePalette) -> some View {
        Rectangle()
            .fill(palette.divider)
            .frame(width: 1, height: 28)
    }

    private func metricCell(_ label: String, _ value: String, palette: ThemePalette) -> some View {
        VStack(spacing: 3) {
            MonoAmount.text(value, size: 16, weight: .semibold, tracking: -0.4)
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(palette.tertiaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func projectRow(project: ProjectSnapshot, symbol: String, palette: ThemePalette) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(project.name)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text("\(CurrencyFormatter.formatCount(project.activeTrials)) trials · \(CurrencyFormatter.formatCount(project.activeSubscriptions)) active")
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            MonoAmount.text(
                CurrencyFormatter.formatCompactCurrency(project.mrr, symbol: symbol),
                size: 13, weight: .semibold, tracking: -0.3
            )
            .foregroundStyle(palette.primaryText)
            .lineLimit(1)
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func emptyStateView(palette: ThemePalette) -> some View {
        VStack(spacing: 9) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(palette.secondaryText)

            Text("Connect RevenueCat")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.primaryText)

            Text("Open Settings to add a read-only RevenueCat API v2 secret key (charts_metrics:overview:read).")
                .font(.system(size: 11.5))
                .foregroundStyle(palette.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button("Open Settings…") {
                openSettingsWindow()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func errorBannerView(message: String, palette: ThemePalette) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(palette.pillStyle(for: .negative).text)
                .padding(.top, 1)

            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Button {
                store.errorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(palette.tertiaryText)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(palette.bannerBackground)
    }

    @ViewBuilder
    private func footerView(palette: ThemePalette, now: Date) -> some View {
        HStack(spacing: 6) {
            if store.isLoading {
                ProgressView()
                    .controlSize(.mini)
                Text("Refreshing…")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
            } else if let updated = store.snapshot.lastUpdated {
                Text("Updated \(CurrencyFormatter.relativeAge(from: updated, to: now))")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
                    .monospacedDigit()
            } else {
                Text("Keychain only · RevenueCat v2")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
            }

            Spacer()

            FooterIconButton(
                systemName: "arrow.clockwise",
                tooltip: "Refresh now",
                palette: palette,
                isDisabled: store.isLoading || !store.snapshot.isConfigured
            ) {
                Task { await store.refresh(force: true) }
            }

            FooterIconButton(
                systemName: edge.configuration.enabled ? "eye" : "eye.slash",
                tooltip: edge.configuration.enabled ? "Hide from the screen edge" : "Show at the screen edge",
                palette: palette
            ) {
                edge.configuration.enabled.toggle()
            }

            FooterIconButton(
                systemName: "gearshape",
                tooltip: "Settings",
                palette: palette
            ) {
                openSettingsWindow()
            }

            FooterIconButton(
                systemName: "power",
                tooltip: "Quit IndieMRR",
                palette: palette
            ) {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func openSettingsWindow() {
        openWindow(id: "settings")
        NSApp.activate()
    }
}

private struct FooterIconButton: View {
    let systemName: String
    let tooltip: String
    let palette: ThemePalette
    var isDisabled: Bool = false
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(
                    isDisabled
                        ? palette.tertiaryText.opacity(0.45)
                        : (isHovered ? palette.primaryText : palette.secondaryText)
                )
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isHovered && !isDisabled ? palette.rowHoverBackground : .clear)
                )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { hovering in
            isHovered = hovering
        }
        .help(tooltip)
        .accessibilityLabel(tooltip)
    }
}
