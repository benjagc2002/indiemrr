import SwiftUI

/// The tab silhouette: its outer side sits flush with the screen edge and flares into concave
/// fillets at the top and bottom so the black "fuses" with the display bezel.
/// Authored for the right edge; `side == .left` mirrors it.
struct EdgeTabShape: Shape {
    var side: EdgeSide = .right

    /// Artwork coordinate space (matches the mockup SVG: 86 × 360).
    private static let artSize = CGSize(width: 86, height: 360)

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 86, y: 0))
        p.addCurve(to: CGPoint(x: 64, y: 30), control1: CGPoint(x: 86, y: 18), control2: CGPoint(x: 80, y: 26))
        p.addLine(to: CGPoint(x: 40, y: 34))
        p.addCurve(to: CGPoint(x: 10, y: 66), control1: CGPoint(x: 22, y: 37), control2: CGPoint(x: 10, y: 48))
        p.addLine(to: CGPoint(x: 10, y: 294))
        p.addCurve(to: CGPoint(x: 40, y: 326), control1: CGPoint(x: 10, y: 312), control2: CGPoint(x: 22, y: 323))
        p.addLine(to: CGPoint(x: 64, y: 330))
        p.addCurve(to: CGPoint(x: 86, y: 360), control1: CGPoint(x: 80, y: 334), control2: CGPoint(x: 86, y: 342))
        p.closeSubpath()

        let scale = CGAffineTransform(
            scaleX: rect.width / Self.artSize.width,
            y: rect.height / Self.artSize.height
        )
        let mirror = EdgeTabLayout.mirrorTransform(side: side, width: rect.width)
        let move = CGAffineTransform(translationX: rect.minX, y: rect.minY)
        return p.applying(scale.concatenating(mirror).concatenating(move))
    }

    /// Where the usable inner body starts, as a fraction of the width measured from the screen edge.
    static let bodyInsetFraction: CGFloat = 10.0 / 86.0
}

/// Black speech bubble with a tail on the side that faces the tab.
struct BubbleShape: Shape {
    /// Side of the screen the *tab* is on (the tail points toward it).
    var side: EdgeSide = .right
    /// Distance from the top of the bubble to the tail tip.
    var tailY: CGFloat = 60
    var cornerRadius: CGFloat = 18

    func path(in rect: CGRect) -> Path {
        let tail = EdgeTabLayout.tailWidth
        // Authored for a right-edge tab: body on the left, tail sticking out on the right.
        let body = CGRect(x: 0, y: 0, width: rect.width - tail, height: rect.height)
        var p = Path(roundedRect: body, cornerRadius: cornerRadius, style: .continuous)
        p.move(to: CGPoint(x: body.maxX - 1, y: tailY - 11))
        p.addLine(to: CGPoint(x: rect.width, y: tailY))
        p.addLine(to: CGPoint(x: body.maxX - 1, y: tailY + 11))
        p.closeSubpath()

        let mirror = EdgeTabLayout.mirrorTransform(side: side, width: rect.width)
        let move = CGAffineTransform(translationX: rect.minX, y: rect.minY)
        return p.applying(mirror.concatenating(move))
    }
}
