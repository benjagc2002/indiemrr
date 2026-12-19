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

        // 3. EdgeKit shapes (corner, notch, drawer; open/collapsed) on a stand-in screen, demo data.
        exportEdgeKit(snapshot: DemoData.snapshot(appearanceMode: .dark, referenceDate: now), to: output)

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

    /// EdgeKit shapes on a stand-in screen: corner (bottom-left, plus mirrored/top corners), notch and drawer,
    /// open and collapsed, with data, with the last refresh failed, with no history and with no key.
    private static func exportEdgeKit(snapshot: WidgetSnapshot, to output: URL) {
        let dir = output.appendingPathComponent("edgekit", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let frame = CGRect(x: 0, y: 0, width: 900, height: 560)
        let plain = EdgeScreen(frame: frame, visibleFrame: CGRect(x: 0, y: 70, width: 900, height: 466))
        let notched = EdgeScreen(frame: frame, visibleFrame: CGRect(x: 0, y: 70, width: 900, height: 458),
                                 notch: EdgeNotch(width: 200, height: 32))

        func builder(_ snap: WidgetSnapshot, error: String? = nil) -> EdgeContentBuilder {
            let summary = EdgeSummary(snapshot: snap, errorMessage: error)
            return { kind, size in AnyView(IndieMRREdgeContent(summary: summary, kind: kind, size: size)) }
        }
        func shot(_ name: String, _ screen: EdgeScreen, _ placement: EdgePlacement, open: Bool,
                  size: EdgeSize = .medium, attention: Bool = false, content: @escaping EdgeContentBuilder) {
            let scene = EdgePreviewScene(screen: screen, placement: placement, size: size, open: open,
                                         accent: NubPalette.green, needsAttention: attention,
                                         attention: NubPalette.red, content: content)
            renderOffscreen(view: scene.environment(\.colorScheme, .dark).fixedSize(), fixedSize: nil,
                            scheme: .dark, backdrop: .clear,
                            to: dir.appendingPathComponent("\(name).png"))
        }

        let data = builder(snapshot)
        shot("corner-bottomLeft-open", plain, .bottomLeft, open: true, content: data)
        // `-edgeAnimation YES`: the hover loop as numbered frames for the README GIF.
        if UserDefaults.standard.bool(forKey: "edgeAnimation") {
            let anim = dir.appendingPathComponent("anim", isDirectory: true)
            try? FileManager.default.createDirectory(at: anim, withIntermediateDirectories: true)
            for (i, f) in EdgeDemoAnimation.frames().enumerated() {
                let url = anim.appendingPathComponent(String(format: "frame-%03d.png", i))
                let scene = EdgePreviewScene(screen: plain, placement: .bottomLeft, open: false,
                                             accent: NubPalette.green, attention: NubPalette.red, content: data,
                                             amount: f.amount, pointerTravel: f.travel, pointerRest: CGPoint(x: 380, y: 300))
                renderOffscreen(view: scene.environment(\.colorScheme, .dark).fixedSize(), fixedSize: nil,
                                scheme: .dark, backdrop: .clear, to: url)
            }
        }
        shot("corner-bottomLeft-collapsed", plain, .bottomLeft, open: false, content: data)
        shot("corner-bottomRight-open", plain, .bottomRight, open: true, content: data)
        shot("corner-topLeft-open", plain, .topLeft, open: true, content: data)
        shot("corner-topRight-open", plain, .topRight, open: true, content: data)
        shot("corner-bottomLeft-large-open", plain, .bottomLeft, open: true, size: .large, content: data)
        shot("corner-bottomLeft-small-open", plain, .bottomLeft, open: true, size: .small, content: data)
        shot("notch-open", notched, .notch, open: true, content: data)
        shot("notch-none-open", plain, .notch, open: true, content: data)
        shot("drawer-left-open", plain, .left(position: 0.4), open: true, content: data)
        shot("drawer-bottom-open", plain, .bottom(position: 0.5), open: true, content: data)

        let failed = builder(snapshot, error: "offline")
        shot("corner-bottomLeft-failed-open", plain, .bottomLeft, open: true, content: failed)
        shot("corner-bottomLeft-failed-collapsed", plain, .bottomLeft, open: false, attention: true, content: failed)

        let down = DemoData.snapshot(appearanceMode: .dark)
        let falling = WidgetSnapshot(
            schemaVersion: down.schemaVersion, isConfigured: true, isDemoMode: true, appearanceMode: .dark,
            currencyCode: down.currencyCode, currencySymbol: down.currencySymbol, totalMRR: 912,
            totalRevenue28d: down.totalRevenue28d, newCustomers: down.newCustomers, activeTrials: down.activeTrials,
            activeSubscriptions: down.activeSubscriptions, activeUsers: down.activeUsers,
            delta30dPercent: -8.4, delta30dAmount: -84, sparklineValues: down.sparklineValues.reversed(),
            projects: down.projects, lastUpdated: down.lastUpdated, lastError: nil, goalAmount: down.goalAmount)
        shot("corner-bottomLeft-down-open", plain, .bottomLeft, open: true, content: builder(falling))

        let young = WidgetSnapshot(
            schemaVersion: down.schemaVersion, isConfigured: true, isDemoMode: true, appearanceMode: .dark,
            currencyCode: down.currencyCode, currencySymbol: down.currencySymbol, totalMRR: 96,
            totalRevenue28d: 40, newCustomers: 2, activeTrials: 1, activeSubscriptions: 3, activeUsers: 10,
            delta30dPercent: nil, delta30dAmount: nil, sparklineValues: [96],
            projects: [], lastUpdated: down.lastUpdated, lastError: nil, goalAmount: down.goalAmount)
        let empty = builder(.unconfigured(appearanceMode: .dark))
        shot("corner-bottomLeft-building-open", plain, .bottomLeft, open: true, content: builder(young))
        shot("corner-bottomLeft-empty-open", plain, .bottomLeft, open: true, content: empty)
        shot("notch-empty-open", notched, .notch, open: true, content: empty)
        shot("notch-building-open", notched, .notch, open: true, content: builder(young))
        shot("drawer-left-empty-open", plain, .left(position: 0.4), open: true, content: empty)
        shot("drawer-left-building-open", plain, .left(position: 0.4), open: true, content: builder(young))

        // Settings section, EN and ES.
        for code in ["en", "es"] {
            if let path = Bundle.main.path(forResource: code, ofType: "lproj"), let b = Bundle(path: path) {
                EdgeL10n.bundle = b
            }
            let view = EdgeSettingsSnapshot(configuration: EdgeConfiguration(placement: .bottomLeft))
                .environment(\.colorScheme, .dark).fixedSize()
            renderOffscreen(view: view, fixedSize: nil, scheme: .dark, backdrop: NSColor(white: 0.16, alpha: 1),
                            to: dir.appendingPathComponent("settings-\(code).png"))
        }
        EdgeL10n.bundle = .main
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

private struct EdgeSettingsSnapshot: View {
    @State var configuration: EdgeConfiguration

    init(configuration: EdgeConfiguration) {
        _configuration = State(initialValue: configuration)
    }

    var body: some View {
        Form {
            EdgeSettingsSection(configuration: $configuration, warnings: [], displayNames: ["Built-in Display"],
                                accent: NubPalette.green)
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 560)
    }
}
