import AppKit
import SwiftUI

struct PopoverView: View {
    @Bindable var store: MetricsStore

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.openWindow) private var openWindow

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
        let unlit = light ? Color.black.opacity(0.12) : Color.white.opacity(0.15)
        let track = light ? Color.black.opacity(0.10) : (palette.resolved == .glass ? Color.white.opacity(0.16) : NubPalette.ringTrack)
        let symbol = snapshot.currencySymbol

        VStack(alignment: .leading, spacing: 14) {
            // Hero: tile + goal ring, MRR in mono, ten-dot goal bar.
            VStack(spacing: 0) {
                MRRBadge(
                    fraction: snapshot.goalFraction,
                    ringSide: 84, tileSide: 60, ringWidth: 4, symbolSize: 28,
                    track: track, ringColor: dataGreen
                )
                .padding(.bottom, 8)

                Text(CurrencyFormatter.formatWholeCurrency(snapshot.totalMRR, symbol: symbol))
                    .font(.system(size: 40, weight: .semibold, design: .monospaced))
                    .tracking(-2)
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)

                Text("MRR")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(palette.tertiaryText)
                    .padding(.top, 1)

                DotBar(fraction: snapshot.goalFraction, color: dataGreen, unlit: unlit, dot: 5, spacing: 3)
                    .padding(.top, 9)

                HStack(spacing: 6) {
                    Text("Goal \(CurrencyFormatter.formatWholeCurrency(snapshot.effectiveGoal, symbol: symbol)) · \(GoalProgress.percent(value: snapshot.totalMRR, goal: snapshot.effectiveGoal))%")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.tertiaryText)
                    if let delta = snapshot.delta30dPercent {
                        Text("\(CurrencyFormatter.formatDeltaPercent(delta)) vs 30d")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(up ? dataGreen : dataRed)
                    }
                }
                .lineLimit(1)
                .padding(.top, 8)

                SparklineView(
                    values: snapshot.sparklineValues,
                    strokeColor: up ? dataGreen : dataRed,
                    emptyColor: palette.divider,
                    lineWidth: 1.6,
                    fillOpacity: 0
                )
                .frame(height: 34)
                .padding(.top, 10)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14)
            .padding(.top, 14)

            // Secondary metrics: mono numbers, small grey SF labels.
            let columns = [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)]
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                metricCell("person.2", "Active subs", CurrencyFormatter.formatCount(snapshot.activeSubscriptions), palette: palette)
                metricCell("hourglass", "Trials", CurrencyFormatter.formatCount(snapshot.activeTrials), palette: palette)
                metricCell("banknote", "Revenue 28d", CurrencyFormatter.formatCompactCurrency(snapshot.totalRevenue28d, symbol: symbol), palette: palette)
                metricCell("person.badge.plus", "New customers", CurrencyFormatter.formatCount(snapshot.newCustomers), palette: palette)
            }
            .padding(.horizontal, 18)

            Rectangle()
                .fill(palette.divider)
                .frame(height: 1)
                .padding(.horizontal, 14)

            // Per-app breakdown: each app's share of the total MRR as ten dots.
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Apps")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                    Spacer()
                    Text("Trials · Active · MRR")
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.tertiaryText)
                }

                if snapshot.projects.isEmpty {
                    Text("No projects returned by your RevenueCat key.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.secondaryText)
                        .padding(.vertical, 6)
                } else {
                    let total = max(snapshot.projects.map(\.mrr).reduce(0, +), 1)
                    ForEach(snapshot.projects.prefix(5)) { project in
                        projectRow(
                            project: project,
                            share: project.mrr > 0 ? project.mrr / total : 0,
                            symbol: symbol,
                            palette: palette,
                            lit: dataGreen,
                            unlit: unlit
                        )
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
    }

    private func metricCell(_ symbol: String, _ label: String, _ value: String, palette: ThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 18, weight: .semibold, design: .monospaced))
                .tracking(-0.6)
                .monospacedDigit()
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 9.5, weight: .medium))
                Text(label)
                    .font(.system(size: 10.5, weight: .medium))
            }
            .foregroundStyle(palette.tertiaryText)
            .lineLimit(1)
        }
    }

    @ViewBuilder
    private func projectRow(
        project: ProjectSnapshot,
        share: Double,
        symbol: String,
        palette: ThemePalette,
        lit: Color,
        unlit: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(project.name)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                Text("\(CurrencyFormatter.formatCount(project.activeTrials)) · \(CurrencyFormatter.formatCount(project.activeSubscriptions))")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)

                Text(CurrencyFormatter.formatCompactCurrency(project.mrr, symbol: symbol))
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .frame(minWidth: 50, alignment: .trailing)
            }

            DotBar(fraction: share, color: lit, unlit: unlit)
        }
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
                systemName: store.showEdgeTab ? "eye" : "eye.slash",
                tooltip: store.showEdgeTab ? "Hide edge tab" : "Show edge tab",
                palette: palette
            ) {
                store.showEdgeTab.toggle()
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
