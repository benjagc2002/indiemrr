import AppKit
import SwiftUI

/// Renders the demo popover and all 3 desktop widget views in every appearance mode to PNG files and quits.
/// Usage: `IndieMRR -demo YES -snapshot <dir>`.
@MainActor
enum SnapshotExporter {
    private static let smallWidgetSize = CGSize(width: 170, height: 170)
    private static let mediumWidgetSize = CGSize(width: 364, height: 170)

    static func runIfRequested() {
        guard let dir = snapshotDirectoryArgument() else { return }
        let output = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        let suite = UserDefaults(suiteName: "indiemrr.snapshot") ?? .standard
        let now = Date()

        // 1. Export Popover in all 4 appearance modes (light/dark system schemes for automatic).
        for mode in AppearanceMode.allCases {
            let schemes: [ColorScheme] = mode == .automatic ? [.light, .dark] : [mode == .light ? .light : .dark]
            for scheme in schemes {
                let store = MetricsStore(
                    defaults: suite,
                    isDemoMode: true,
                    startBackgroundTimers: false
                )
                store.appearanceMode = mode
                let view = PopoverView(store: store)
                    .environment(\.colorScheme, scheme)
                    .fixedSize()

                let fileName: String = if mode == .automatic {
                    "popover-automatic-\(scheme == .dark ? "dark" : "light").png"
                } else {
                    "popover-\(mode.rawValue).png"
                }

                renderOffscreen(
                    view: view,
                    fixedSize: nil,
                    scheme: scheme,
                    backdrop: NSColor(calibratedRed: 0.25, green: 0.28, blue: 0.44, alpha: 1),
                    to: output.appendingPathComponent(fileName)
                )
            }
        }

        // 2. Export all 3 widget views directly in all 4 appearance modes.
        for mode in AppearanceMode.allCases {
            let schemes: [ColorScheme] = mode == .automatic ? [.light, .dark] : [mode == .light ? .light : .dark]
            for scheme in schemes {
                let resolved = ResolvedAppearance.resolve(
                    mode: mode,
                    systemColorScheme: scheme,
                    reduceTransparency: false
                )
                let palette = ThemePalette(resolved: resolved, increaseContrast: false)
                let snapshot = DemoData.snapshot(appearanceMode: mode, referenceDate: now)

                let suffix: String = if mode == .automatic {
                    "automatic-\(scheme == .dark ? "dark" : "light")"
                } else {
                    mode.rawValue
                }

                renderWidget(
                    content: MRRWidgetView(snapshot: snapshot, palette: palette, now: now),
                    size: smallWidgetSize,
                    palette: palette,
                    scheme: scheme,
                    to: output.appendingPathComponent("widget-mrr-\(suffix).png")
                )

                renderWidget(
                    content: TodayWidgetView(snapshot: snapshot, palette: palette, now: now),
                    size: smallWidgetSize,
                    palette: palette,
                    scheme: scheme,
                    to: output.appendingPathComponent("widget-today-\(suffix).png")
                )

                renderWidget(
                    content: AppsWidgetView(snapshot: snapshot, palette: palette, now: now),
                    size: mediumWidgetSize,
                    palette: palette,
                    scheme: scheme,
                    to: output.appendingPathComponent("widget-apps-\(suffix).png")
                )
            }
        }

        // 3. Edge tab and hover bubble on a wallpaper-like backdrop (right edge, demo data).
        exportEdgeTab(snapshot: DemoData.snapshot(appearanceMode: .dark, referenceDate: now), to: output)

        // 4. Export empty & stale verification snapshots (dark) for visual QA.
        let darkPalette = ThemePalette(resolved: .dark, increaseContrast: false)
        renderWidget(
            content: MRRWidgetView(
                snapshot: .unconfigured(appearanceMode: .dark),
                palette: darkPalette,
                now: now
            ),
            size: smallWidgetSize,
            palette: darkPalette,
            scheme: .dark,
            to: output.appendingPathComponent("widget-mrr-empty-dark.png")
        )

        let demoBase = DemoData.snapshot(appearanceMode: .dark, referenceDate: now.addingTimeInterval(-3 * 3600))
        let staleSnapshot = WidgetSnapshot(
            schemaVersion: demoBase.schemaVersion,
            isConfigured: true,
            isDemoMode: false,
            appearanceMode: .dark,
            currencyCode: demoBase.currencyCode,
            currencySymbol: demoBase.currencySymbol,
            totalMRR: demoBase.totalMRR,
            totalRevenue28d: demoBase.totalRevenue28d,
            newCustomers: demoBase.newCustomers,
            activeTrials: demoBase.activeTrials,
            activeSubscriptions: demoBase.activeSubscriptions,
            activeUsers: demoBase.activeUsers,
            delta30dPercent: demoBase.delta30dPercent,
            delta30dAmount: demoBase.delta30dAmount,
            sparklineValues: demoBase.sparklineValues,
            projects: demoBase.projects,
            lastUpdated: now.addingTimeInterval(-3 * 3600),
            lastError: nil,
            goalAmount: demoBase.goalAmount
        )
        renderWidget(
            content: MRRWidgetView(snapshot: staleSnapshot, palette: darkPalette, now: now),
            size: smallWidgetSize,
            palette: darkPalette,
            scheme: .dark,
            to: output.appendingPathComponent("widget-mrr-stale-dark.png")
        )

        exit(0)
    }

    /// Writes `edge-tab.png` (tab alone) and `edge-bubble.png` (hover bubble attached to the tab).
    private static func exportEdgeTab(snapshot: WidgetSnapshot, to output: URL) {
        let side = EdgeSide.right
        let tabSize = EdgeTabLayout.tabSize
        let bubbleHeight = EdgeTabLayout.bubbleHeight
        let tailY = bubbleHeight / 2 // bubble is centered on the tab, so the tail tip hits its midpoint

        func wallpaper(_ size: CGSize) -> some View {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.36, green: 0.24, blue: 0.77),
                        Color(red: 0.11, green: 0.09, blue: 0.25),
                        Color(red: 0.04, green: 0.03, blue: 0.09)
                    ],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
                RadialGradient(
                    colors: [Color(red: 0.47, green: 1.0, blue: 0.67).opacity(0.45), .clear],
                    center: .bottomLeading,
                    startRadius: 0,
                    endRadius: size.width * 0.9
                )
                RadialGradient(
                    colors: [Color(red: 0.59, green: 0.43, blue: 1.0).opacity(0.7), .clear],
                    center: .topTrailing,
                    startRadius: 0,
                    endRadius: size.width * 0.8
                )
            }
        }

        // Tab alone, pinned to the right edge of a 220 × 440 slice of "screen".
        let tabScene = CGSize(width: 220, height: 440)
        let tabView = ZStack(alignment: .trailing) {
            wallpaper(tabScene)
            EdgeTabView(snapshot: snapshot, side: side)
        }
        .frame(width: tabScene.width, height: tabScene.height)
        renderOffscreen(
            view: tabView,
            fixedSize: tabScene,
            scheme: .dark,
            backdrop: .black,
            to: output.appendingPathComponent("edge-tab.png")
        )

        // Bubble to the left of the tab, tail pointing at the tab's center.
        let bubbleScene = CGSize(
            width: EdgeTabLayout.bubbleWidth + EdgeTabLayout.bubbleGap + tabSize.width + 40,
            height: 440
        )
        let bubbleView = ZStack(alignment: .trailing) {
            wallpaper(bubbleScene)
            HStack(spacing: EdgeTabLayout.bubbleGap) {
                EdgeBubbleView(snapshot: snapshot, side: side, tailY: tailY, height: bubbleHeight)
                EdgeTabView(snapshot: snapshot, side: side)
            }
        }
        .frame(width: bubbleScene.width, height: bubbleScene.height)
        renderOffscreen(
            view: bubbleView,
            fixedSize: bubbleScene,
            scheme: .dark,
            backdrop: .black,
            to: output.appendingPathComponent("edge-bubble.png")
        )
    }

    private static func snapshotDirectoryArgument() -> String? {
        if let dir = UserDefaults.standard.string(forKey: "snapshot"), !dir.isEmpty {
            return dir
        }
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-snapshot"), idx + 1 < args.count {
            return args[idx + 1]
        }
        return nil
    }

    private static func renderWidget<Content: View>(
        content: Content,
        size: CGSize,
        palette: ThemePalette,
        scheme: ColorScheme,
        to destination: URL
    ) {
        let widgetView = ZStack {
            if palette.resolved == .glass {
                // Wallpaper-like backdrop behind the translucent material so Glass reads naturally in offscreen PNGs.
                LinearGradient(
                    colors: [
                        Color(red: 0.16, green: 0.25, blue: 0.44),
                        Color(red: 0.28, green: 0.20, blue: 0.46),
                        Color(red: 0.14, green: 0.30, blue: 0.36)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                WidgetContainerBackground(palette: palette)
            } else {
                palette.opaqueBackground
            }

            content
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    palette.resolved == .light
                        ? Color.black.opacity(0.08)
                        : Color.white.opacity(palette.resolved == .glass ? 0.20 : 0.10),
                    lineWidth: 1
                )
        )
        .environment(\.colorScheme, palette.preferredColorScheme)

        renderOffscreen(
            view: widgetView,
            fixedSize: size,
            scheme: scheme,
            backdrop: .clear,
            to: destination
        )
    }

    private static func renderOffscreen<V: View>(
        view: V,
        fixedSize: CGSize?,
        scheme: ColorScheme,
        backdrop: NSColor,
        to destination: URL
    ) {
        let host = NSHostingView(rootView: view)
        host.frame.size = fixedSize ?? host.fittingSize

        let window = NSWindow(
            contentRect: NSRect(x: -10_000, y: -10_000, width: host.frame.width, height: host.frame.height),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.isOpaque = backdrop != .clear
        window.backgroundColor = backdrop
        window.contentView = host
        window.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))

        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
            window.orderOut(nil)
            return
        }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: destination)
        window.orderOut(nil)
    }
}
