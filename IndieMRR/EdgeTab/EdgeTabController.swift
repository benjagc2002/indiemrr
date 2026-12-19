import AppKit
import Observation
import SwiftUI

/// Borderless panel that never becomes key/main and never activates the app.
final class NonActivatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(frame: NSRect) {
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        becomesKeyOnlyIfNeeded = true
    }
}

/// Hosting view that reports hover and click without needing the window to be key or the app active.
final class EdgeTabHostingView<Content: View>: NSHostingView<Content> {
    var onHover: ((Bool) -> Void)?
    var onClick: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self {
            removeTrackingArea(area)
        }
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) { onHover?(true) }
    override func mouseExited(with event: NSEvent) { onHover?(false) }
    override func mouseDown(with event: NSEvent) { onClick?() }
}

private struct EdgeTabHost: View {
    let store: MetricsStore

    var body: some View {
        EdgeTabView(snapshot: store.snapshot, side: store.edgeSide)
    }
}

private struct EdgeBubbleHost: View {
    let store: MetricsStore
    let tailY: CGFloat

    var body: some View {
        EdgeBubbleView(snapshot: store.snapshot, side: store.edgeSide, tailY: tailY)
    }
}

/// Owns the edge tab panel and its hover bubble panel. Neither panel can become key and neither
/// ever calls `NSApp.activate`, so the tab never steals focus from the app you are working in.
@MainActor
final class EdgeTabController {
    static let shared = EdgeTabController()

    private var store: MetricsStore?
    private var tabPanel: NonActivatingPanel?
    private var bubblePanel: NonActivatingPanel?
    private var hideWork: DispatchWorkItem?
    private var observers: [NSObjectProtocol] = []
    private var isBubbleVisible = false

    private init() {}

    func start(store: MetricsStore) {
        guard self.store == nil else { return }
        self.store = store
        observe()
        observers.append(
            NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.apply() }
            }
        )
        apply()
    }

    // MARK: - State

    private func observe() {
        guard let store else { return }
        withObservationTracking {
            _ = store.showEdgeTab
            _ = store.edgeSide
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.apply()
                self?.observe()
            }
        }
    }

    private func apply() {
        guard let store else { return }
        guard store.showEdgeTab, let screen = NSScreen.main ?? NSScreen.screens.first else {
            hideBubble(immediately: true)
            tabPanel?.orderOut(nil)
            return
        }
        let frame = EdgeTabLayout.tabFrame(
            screenFrame: screen.frame,
            visibleFrame: screen.visibleFrame,
            side: store.edgeSide
        )
        let panel = tabPanel ?? makeTabPanel(store: store, frame: frame)
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
        if isBubbleVisible { showBubble() }
    }

    private func makeTabPanel(store: MetricsStore, frame: NSRect) -> NonActivatingPanel {
        let panel = NonActivatingPanel(frame: frame)
        let host = EdgeTabHostingView(rootView: EdgeTabHost(store: store))
        host.onHover = { [weak self] inside in self?.hoverChanged(inside) }
        host.onClick = { [weak self] in self?.openPopover() }
        host.frame = NSRect(origin: .zero, size: frame.size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        tabPanel = panel
        return panel
    }

    // MARK: - Hover bubble

    private func hoverChanged(_ inside: Bool) {
        hideWork?.cancel()
        if inside {
            showBubble()
        } else {
            let work = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated { self?.hideBubble(immediately: false) }
            }
            hideWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
        }
    }

    private func showBubble() {
        guard let store, let tab = tabPanel,
              let screen = tab.screen ?? NSScreen.main ?? NSScreen.screens.first else { return }

        let bubbleSize = CGSize(width: EdgeTabLayout.bubbleWidth, height: EdgeTabLayout.bubbleHeight)
        let frame = EdgeTabLayout.bubbleFrame(
            tabFrame: tab.frame,
            bubbleSize: bubbleSize,
            side: store.edgeSide,
            visibleFrame: screen.visibleFrame
        )
        let tailY = EdgeTabLayout.tailOffsetFromTop(bubbleFrame: frame, tabFrame: tab.frame)

        let panel = bubblePanel ?? {
            let p = NonActivatingPanel(frame: frame)
            p.ignoresMouseEvents = true
            bubblePanel = p
            return p
        }()
        let host = NSHostingView(rootView: EdgeBubbleHost(store: store, tailY: tailY))
        host.frame = NSRect(origin: .zero, size: frame.size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.setFrame(frame, display: true)

        if !isBubbleVisible {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                panel.animator().alphaValue = 1
            }
        } else {
            panel.orderFrontRegardless()
        }
        isBubbleVisible = true
    }

    private func hideBubble(immediately: Bool) {
        hideWork?.cancel()
        guard isBubbleVisible, let panel = bubblePanel else { return }
        isBubbleVisible = false
        if immediately {
            panel.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.10
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                if self?.isBubbleVisible == false { panel.orderOut(nil) }
            }
        })
    }

    // MARK: - Click

    /// Opens the menu-bar popover by clicking its status item. Best effort: if the status item
    /// can't be found nothing happens (the tab never activates the app on its own).
    private func openPopover() {
        hideBubble(immediately: true)
        for window in NSApp.windows where String(describing: type(of: window)).contains("StatusBar") {
            if let button = Self.findStatusButton(in: window.contentView) {
                button.performClick(nil)
                return
            }
        }
    }

    private static func findStatusButton(in view: NSView?) -> NSButton? {
        guard let view else { return nil }
        if let button = view as? NSButton { return button }
        for sub in view.subviews {
            if let found = findStatusButton(in: sub) { return found }
        }
        return nil
    }
}
