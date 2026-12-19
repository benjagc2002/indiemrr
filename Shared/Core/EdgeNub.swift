import CoreGraphics
import Foundation

/// Fixed metrics of the edge nub, in points, at 100 % scale. Authored for the right edge;
/// the left edge mirrors window-local x.
enum EdgeNubMetrics {
    static let collapsed = BulgeGeometry.collapsed
    static let open = BulgeGeometry.standard
    /// Readout stack: measured in from the screen edge, dropped below the centre line.
    static let readoutInset: CGFloat = 35
    static let readoutDrop: CGFloat = 20
    static let ringSide: CGFloat = 50
    static let ringWidth: CGFloat = 3
    static let tileSide: CGFloat = 36
    static let dots = 10
    /// Once open, the silhouette grown by this much still counts as "on the nub".
    static let openSlack: CGFloat = 1.08
    /// While collapsed, a strip this deep along the screen edge, this tall, opens the nub.
    static let hotZoneDepth: CGFloat = 6
    static let hotZoneHalfHeight: CGFloat = 70
    /// How long the nub lingers open after the pointer leaves.
    static let closeDelay: TimeInterval = 0.45
    /// Default vertical position: fraction of the free height from the top (0.7 = 70 % down).
    static let defaultVerticalPosition: Double = 0.7
    static let screenMargin: CGFloat = 8

    static var windowSize: CGSize {
        CGSize(width: (open.radius + 12).rounded(.up), height: (2 * open.filletOffsetY).rounded(.up) + 6)
    }

    /// The point on the screen edge, vertically centred, in window (y-down) coordinates.
    static func edgePoint(side: EdgeSide) -> CGPoint {
        CGPoint(x: side == .right ? windowSize.width : 0, y: windowSize.height / 2)
    }

    /// Does a window-local point (y-down) open, or keep open, the nub?
    static func pointerHits(_ point: CGPoint, open isOpen: Bool, side: EdgeSide = .right) -> Bool {
        // Fold the left edge onto the right-edge maths.
        let p = side == .right ? point : CGPoint(x: windowSize.width - point.x, y: point.y)
        let edge = edgePoint(side: .right)
        if isOpen { return open.contains(p, edge: edge, scale: openSlack) }
        let depth = edge.x - p.x
        return depth >= 0 && depth <= hotZoneDepth && abs(p.y - edge.y) <= hotZoneHalfHeight
    }

    /// Panel frame in AppKit coordinates (bottom-left origin), flush with the chosen edge.
    /// `verticalPosition`: 0 = top, 1 = bottom of the free area.
    static func panelFrame(screenFrame: CGRect, side: EdgeSide, verticalPosition: Double) -> CGRect {
        let size = windowSize
        let free = max(0, screenFrame.height - size.height - 2 * screenMargin)
        let t = CGFloat(min(1, max(0, verticalPosition.isFinite ? verticalPosition : defaultVerticalPosition)))
        let y = screenFrame.maxY - screenMargin - size.height - free * t
        let x = side == .right ? screenFrame.maxX - size.width : screenFrame.minX
        return CGRect(x: x, y: y, width: size.width, height: size.height)
    }

    /// Open/closed progress (0...1) → how much of the content has faded in (starts at 45 % open).
    static func contentProgress(open: Double) -> Double {
        max(0, min(1, (open - 0.45) / 0.55))
    }

    /// Lit dots of a ten-dot bar for a fraction (nil/NaN → 0).
    static func litDots(fraction: Double?) -> Int {
        guard let f = fraction, f.isFinite else { return 0 }
        return max(0, min(dots, Int((f * Double(dots)).rounded())))
    }
}

/// Is the sibling Dial app running? Then the nub steps aside.
enum DialPresence {
    static let bundleID = "io.github.benjagc2002.dial"

    static func isRunning(bundleIDs: [String?]) -> Bool {
        bundleIDs.contains { $0 == bundleID }
    }

    /// The nub shows only when the user wants it and Dial is not already on that edge.
    static func nubVisible(userEnabled: Bool, dialRunning: Bool) -> Bool {
        userEnabled && !dialRunning
    }
}

/// Resting-line colour decision.
enum NubAlert {
    /// Something is critical when the last refresh failed.
    static func isCritical(snapshot: WidgetSnapshot, errorMessage: String? = nil) -> Bool {
        guard snapshot.isConfigured else { return false }
        return snapshot.lastError != nil || errorMessage != nil
    }
}
