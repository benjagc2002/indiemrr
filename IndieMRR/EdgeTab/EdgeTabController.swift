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
        animationBehavior = .none
    }
}

/// Hosting view that is transparent to the pointer outside the nub silhouette and reports clicks
/// without the window being key or the app active.
final class NubHostingView: NSHostingView<NubView> {
    weak var controller: EdgeTabController?

    required init(rootView: NubView) { super.init(rootView: rootView) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let p = CGPoint(x: local.x, y: isFlipped ? local.y : bounds.height - local.y)
        guard let controller else { return nil }
        return EdgeNubMetrics.pointerHits(p, open: controller.model.hovering, side: controller.side) ? self : nil
    }

    override func mouseDown(with event: NSEvent) { controller?.openPopover() }
}

/// Owns the nub panel. The panel can't become key and nothing here calls `NSApp.activate`,
/// so the nub never steals focus from the app you are working in.
@MainActor
final class EdgeTabController {
    static let shared = EdgeTabController()

    let model = NubModel()
    private var store: MetricsStore?
    private var panel: NonActivatingPanel?
    private var host: NubHostingView?
    private var closeTimer: Timer?
    private var monitors: [Any] = []
    private var observers: [NSObjectProtocol] = []
    /// pid → bundle id of every running app we have seen (kept live from launch/terminate notifications).
    private var running: [pid_t: String?] = [:]

    private init() {}

    var side: EdgeSide { store?.edgeSide ?? .right }

    func start(store: MetricsStore) {
        guard self.store == nil else { return }
        self.store = store
        for app in NSWorkspace.shared.runningApplications { running[app.processIdentifier] = app.bundleIdentifier }
        refreshMotionPolicy()

        let ws = NSWorkspace.shared.notificationCenter
        observers.append(ws.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let pid = app?.processIdentifier, id = app?.bundleIdentifier
            MainActor.assumeIsolated {
                if let pid { self?.running[pid] = id }
                self?.apply()
            }
        })
        observers.append(ws.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated {
                if let pid { self?.running[pid] = nil }
                self?.apply()
            }
        })
        observers.append(ws.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshMotionPolicy() }
        })
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.apply() }
        })

        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        if let g = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            Task { @MainActor in self?.pointerMoved() }
        }) { monitors.append(g) }
        if let l = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] e in
            MainActor.assumeIsolated { self?.pointerMoved() }
            return e
        }) { monitors.append(l) }

        observe()
        apply()
    }

    // MARK: - State

    private func observe() {
        guard let store else { return }
        withObservationTracking {
            _ = store.showEdgeTab
            _ = store.edgeSide
            _ = store.edgeTabPosition
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.apply()
                self?.observe()
            }
        }
    }

    private func refreshMotionPolicy() {
        model.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private var dialRunning: Bool {
        DialPresence.isRunning(bundleIDs: Array(running.values))
    }

    private func apply() {
        guard let store else { return }
        guard DialPresence.nubVisible(userEnabled: store.showEdgeTab, dialRunning: dialRunning),
              let screen = NSScreen.screens.first else {
            closeTimer?.invalidate(); closeTimer = nil
            model.hovering = false
            panel?.orderOut(nil)
            return
        }
        let frame = EdgeNubMetrics.panelFrame(screenFrame: screen.frame, side: store.edgeSide,
                                              verticalPosition: store.edgeTabPosition)
        let panel = self.panel ?? makePanel(store: store, frame: frame)
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
    }

    private func makePanel(store: MetricsStore, frame: NSRect) -> NonActivatingPanel {
        let panel = NonActivatingPanel(frame: frame)
        let host = NubHostingView(rootView: NubView(store: store, model: model))
        host.controller = self
        host.frame = NSRect(origin: .zero, size: frame.size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.ignoresMouseEvents = true   // toggled on while the pointer is over the silhouette
        self.panel = panel
        self.host = host
        return panel
    }

    // MARK: - Pointer

    private func pointerOnNub(_ screenPoint: NSPoint) -> Bool {
        guard let panel else { return false }
        let local = CGPoint(x: screenPoint.x - panel.frame.minX, y: panel.frame.maxY - screenPoint.y)
        return EdgeNubMetrics.pointerHits(local, open: model.hovering, side: side)
    }

    private func pointerMoved() {
        guard let panel, panel.isVisible else { return }
        let loc = NSEvent.mouseLocation
        let onNub = pointerOnNub(loc)
        panel.ignoresMouseEvents = !(onNub || model.hovering)
        if onNub {
            closeTimer?.invalidate(); closeTimer = nil
            if !model.hovering { model.hovering = true }
        } else if model.hovering, closeTimer == nil {
            // Linger a moment so a pointer that slips off the rim doesn't slam it shut.
            closeTimer = Timer.scheduledTimer(withTimeInterval: EdgeNubMetrics.closeDelay, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.closeTimer = nil
                    if !self.pointerOnNub(NSEvent.mouseLocation) {
                        self.model.hovering = false
                        self.panel?.ignoresMouseEvents = true
                    }
                }
            }
        }
    }

    // MARK: - Click

    /// Opens the menu-bar popover by clicking its status item. Best effort: if the status item
    /// can't be found nothing happens (the nub never activates the app on its own).
    func openPopover() {
        model.hovering = false
        panel?.ignoresMouseEvents = true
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
