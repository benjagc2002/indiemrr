import AppKit
import Observation
import SwiftUI

/// IndieMRR's side of EdgeKit: its colours, its content per shape, and what a click does.
@MainActor
final class IndieMRREdge {
    static let shared = IndieMRREdge()

    private(set) var store: MetricsStore?
    let controller: EdgeController
    private var started = false

    private init() {
        EdgeConfiguration.seedIndieMRRDefaults(in: .standard)
        // The builder runs inside SwiftUI's body, so it reads the store lazily and is tracked by it.
        controller = EdgeController(
            keyPrefix: EdgeConfiguration.indieMRRPrefix,
            legacyEnabledKey: EdgeConfiguration.indieMRRLegacyEnabledKey,
            accent: NubPalette.green,
            attention: NubPalette.red,
            content: { kind, size in
                guard let store = IndieMRREdge.shared.store else { return AnyView(EmptyView()) }
                let summary = EdgeSummary(snapshot: store.snapshot, errorMessage: store.errorMessage)
                return AnyView(IndieMRREdgeContent(summary: summary, kind: kind, size: size))
            },
            onClick: { IndieMRREdge.openPopover() }
        )
    }

    func start(store: MetricsStore) {
        guard !started else { return }
        // Unit tests host nothing, but stay safe: never put a panel on screen under XCTest.
        guard NSClassFromString("XCTestCase") == nil else { return }
        started = true
        self.store = store
        controller.start()
        sync()
        track()
    }

    private func track() {
        guard let store else { return }
        withObservationTracking {
            _ = store.snapshot
            _ = store.errorMessage
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.sync()
                self?.track()
            }
        }
    }

    private func sync() {
        guard let store else { return }
        let summary = EdgeSummary(snapshot: store.snapshot, errorMessage: store.errorMessage)
        controller.needsAttention = summary.needsAttention
        controller.accessibilityLabel = NSLocalizedString("indiemrr.edge.a11y.label", comment: "")
        controller.accessibilityValue = summary.voiceOverValue { NSLocalizedString($0, comment: "") }
    }

    // MARK: Click → the menu-bar popover

    /// Opens the menu-bar popover by clicking the app's own status item. Never activates the app itself.
    static func openPopover() {
        statusButton()?.performClick(nil)
    }

    private static func statusButton() -> NSStatusBarButton? {
        for window in NSApp.windows where String(describing: type(of: window)).contains("StatusBar") {
            if let button = find(in: window.contentView) { return button }
        }
        return nil
    }

    private static func find(in view: NSView?) -> NSStatusBarButton? {
        guard let view else { return nil }
        if let b = view as? NSStatusBarButton { return b }
        for sub in view.subviews { if let b = find(in: sub) { return b } }
        return nil
    }
}
