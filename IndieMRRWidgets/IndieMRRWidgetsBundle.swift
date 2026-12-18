import SwiftUI
import WidgetKit

@main
struct IndieMRRWidgetsBundle: WidgetBundle {
    var body: some Widget {
        MRRWidget()
        TodayWidget()
        AppsWidget()
    }
}

private struct WidgetThemedContainer<Content: View>: View {
    let entry: IndieMRRTimelineEntry
    let content: (ThemePalette) -> Content

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    private var palette: ThemePalette {
        let resolved = ResolvedAppearance.resolve(
            mode: entry.snapshot.appearanceMode,
            systemColorScheme: systemColorScheme,
            reduceTransparency: reduceTransparency
        )
        return ThemePalette(
            resolved: resolved,
            increaseContrast: colorSchemeContrast == .increased
        )
    }

    var body: some View {
        let currentPalette = palette
        content(currentPalette)
            .environment(\.colorScheme, currentPalette.preferredColorScheme)
            .containerBackground(for: .widget) {
                WidgetContainerBackground(palette: currentPalette)
            }
    }
}

struct MRRWidget: Widget {
    let kind = "io.github.benjagc2002.indiemrr.widget.mrr"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: IndieMRRTimelineProvider()) { entry in
            WidgetThemedContainer(entry: entry) { palette in
                MRRWidgetView(snapshot: entry.snapshot, palette: palette, now: entry.date)
            }
        }
        .configurationDisplayName("MRR")
        .description("Total monthly recurring revenue, 30-day delta, and trend sparkline.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct TodayWidget: Widget {
    let kind = "io.github.benjagc2002.indiemrr.widget.today"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: IndieMRRTimelineProvider()) { entry in
            WidgetThemedContainer(entry: entry) { palette in
                TodayWidgetView(snapshot: entry.snapshot, palette: palette, now: entry.date)
            }
        }
        .configurationDisplayName("Today")
        .description("New customers, active trials, active subscriptions, and 28-day revenue.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct AppsWidget: Widget {
    let kind = "io.github.benjagc2002.indiemrr.widget.apps"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: IndieMRRTimelineProvider()) { entry in
            WidgetThemedContainer(entry: entry) { palette in
                AppsWidgetView(snapshot: entry.snapshot, palette: palette, now: entry.date)
            }
        }
        .configurationDisplayName("Apps")
        .description("Top 3 apps by MRR with trial and active subscription counts.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}
