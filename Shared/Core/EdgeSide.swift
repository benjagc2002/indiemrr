import CoreGraphics
import Foundation

/// Which screen edge the tab is pinned to.
enum EdgeSide: String, CaseIterable, Identifiable, Codable, Sendable {
    case right
    case left

    var id: String { rawValue }

    var title: String {
        switch self {
        case .right: "Right"
        case .left: "Left"
        }
    }

    /// The artwork is drawn for the right edge; the left edge mirrors it horizontally.
    var isMirrored: Bool { self == .left }

    var opposite: EdgeSide { self == .right ? .left : .right }
}

/// Pure geometry for the edge tab and its hover bubble (AppKit coordinates: origin bottom-left).
enum EdgeTabLayout {
    /// Design size of the tab; the artwork path is authored in this space.
    static let tabSize = CGSize(width: 86, height: 372)
    static let bubbleWidth: CGFloat = 236
    static let bubbleHeight: CGFloat = 250
    /// Space between the tab's inner lip and the bubble's tail tip.
    static let bubbleGap: CGFloat = 4
    static let tailWidth: CGFloat = 12
    static let screenMargin: CGFloat = 8

    /// Horizontal flip inside `0...width` for the left edge; identity for the right edge.
    static func mirrorTransform(side: EdgeSide, width: CGFloat) -> CGAffineTransform {
        guard side.isMirrored else { return .identity }
        return CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: width, ty: 0)
    }

    /// Tab flush with the chosen screen edge, vertically centered in the visible area.
    static func tabFrame(
        screenFrame: CGRect,
        visibleFrame: CGRect,
        side: EdgeSide,
        size: CGSize = tabSize
    ) -> CGRect {
        let height = min(size.height, max(visibleFrame.height - screenMargin * 2, 0))
        let x = side == .right ? screenFrame.maxX - size.width : screenFrame.minX
        let y = visibleFrame.midY - height / 2
        return CGRect(x: x, y: y, width: size.width, height: height)
    }

    /// Bubble placed on the inner side of the tab, vertically centered on it and clamped to the visible frame.
    static func bubbleFrame(
        tabFrame: CGRect,
        bubbleSize: CGSize,
        side: EdgeSide,
        visibleFrame: CGRect
    ) -> CGRect {
        let x = side == .right
            ? tabFrame.minX - bubbleGap - bubbleSize.width
            : tabFrame.maxX + bubbleGap
        var y = tabFrame.midY - bubbleSize.height / 2
        y = max(visibleFrame.minY + screenMargin, min(y, visibleFrame.maxY - screenMargin - bubbleSize.height))
        return CGRect(x: x, y: y, width: bubbleSize.width, height: bubbleSize.height)
    }

    /// Distance from the bubble's top edge to the tail tip, so the tail keeps pointing at the tab's center.
    static func tailOffsetFromTop(bubbleFrame: CGRect, tabFrame: CGRect) -> CGFloat {
        let raw = bubbleFrame.maxY - tabFrame.midY
        let inset: CGFloat = 26
        return max(inset, min(raw, bubbleFrame.height - inset))
    }
}
