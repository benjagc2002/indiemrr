import AppKit
import Observation
import SwiftUI

@Observable
@MainActor
final class NubModel {
    var hovering = false
    var reduceMotion = false
}

/// Silhouette: the right edge of the rect is the screen edge; the left edge mirrors it.
struct BulgeShape: Shape {
    var geometry: BulgeGeometry = .standard
    var side: EdgeSide = .right

    func path(in rect: CGRect) -> Path {
        let p = Path(geometry.path(edge: CGPoint(x: rect.maxX, y: rect.midY)))
        guard side == .left else { return p }
        return p.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: rect.minX + rect.maxX, ty: 0))
    }
}

/// Window-sized, edge = screen edge. Collapsed it is a nub on the bezel; hovering springs it open.
struct NubView: View {
    let store: MetricsStore
    let model: NubModel

    var body: some View {
        NubScene(
            open: model.hovering ? 1 : 0, hovering: model.hovering, snapshot: store.snapshot,
            side: store.edgeSide, critical: NubAlert.isCritical(snapshot: store.snapshot, errorMessage: store.errorMessage),
            reduceMotion: model.reduceMotion, liveGlass: true
        )
        .frame(width: EdgeNubMetrics.windowSize.width, height: EdgeNubMetrics.windowSize.height)
        .animation(openAnimation, value: model.hovering)
    }

    private var openAnimation: Animation? {
        if model.reduceMotion { return .easeOut(duration: 0.12) }
        return model.hovering ? .spring(response: 0.42, dampingFraction: 0.74)
                              : .spring(response: 0.32, dampingFraction: 0.95)
    }
}

/// Everything that depends on how open the nub is; `open` animates per frame.
struct NubScene: View, Animatable {
    var open: Double
    var hovering: Bool
    var snapshot: WidgetSnapshot
    var side: EdgeSide
    var critical: Bool
    var reduceMotion: Bool
    var liveGlass: Bool

    nonisolated var animatableData: Double {
        get { open }
        set { open = newValue }
    }

    var body: some View {
        let geo = EdgeNubMetrics.collapsed.mixed(with: EdgeNubMetrics.open, CGFloat(open))
        let c = EdgeNubMetrics.contentProgress(open: open)
        let edge = EdgeNubMetrics.edgePoint(side: side)
        let dir: CGFloat = side == .right ? -1 : 1
        let size = EdgeNubMetrics.windowSize
        ZStack {
            NubSurface(geometry: geo, side: side, liveGlass: liveGlass, open: open)

            // Resting hint: a short line in the identity colour (red if something is critical).
            Capsule()
                .fill(critical ? NubPalette.red : NubPalette.green)
                .frame(width: 2, height: 14)
                .position(x: edge.x + dir * 3.5, y: edge.y)
                .opacity(max(0, 1 - open * 3))

            if c > 0.001 {
                NubReadout(snapshot: snapshot, focused: hovering, animated: !reduceMotion)
                    .position(x: edge.x + dir * EdgeNubMetrics.readoutInset, y: edge.y + EdgeNubMetrics.readoutDrop)
                    .opacity(c)
                    .scaleEffect(0.92 + 0.08 * c, anchor: UnitPoint(x: side == .right ? 1 : 0, y: 0.5))
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityLabel(Text("MRR: \(valueText)"))
    }

    private var valueText: String {
        snapshot.isConfigured
            ? CurrencyFormatter.formatWholeCurrency(snapshot.totalMRR, symbol: snapshot.currencySymbol) : "—"
    }
}

/// Solid bezel black at the edge dissolving into smoked glass toward the middle, hairline catch light.
struct NubSurface: View {
    var geometry: BulgeGeometry
    var side: EdgeSide
    var liveGlass: Bool
    var open: Double

    private static let glassClear: CGFloat = 0.46
    private static let glassSolid: CGFloat = 0.88

    var body: some View {
        let shape = BulgeShape(geometry: geometry, side: side)
        let r = geometry.radius
        ZStack {
            Group {
                if liveGlass {
                    NubBehindWindowGlass()
                } else {
                    // Offscreen stand-in: what the material looks like over a colourful wallpaper.
                    LinearGradient(colors: [Color(hex: 0x6A3550), Color(hex: 0x2B3F6E), Color(hex: 0x1D5560)],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
            .clipShape(shape)
            shape.fill(Color.black.opacity(0.25))
            shape.fill(Color.black)
                .mask(
                    RadialGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .clear, location: Self.glassClear),
                        .init(color: .black, location: Self.glassSolid),
                        .init(color: .black, location: 1),
                    ], center: UnitPoint(x: side == .right ? 1 : 0, y: 0.5), startRadius: 0, endRadius: max(r, 1))
                )
            // Collapsed it is just bezel: solid black, the glass only appears as it opens.
            shape.fill(Color.black).opacity(max(0, 1 - open * 2.2))
            NubCatchLight(radius: r, side: side)
                .opacity(max(0, min(1, open * 1.3)))
        }
    }
}

/// Hairline highlight along the outer arc: brighter at the top, faint in the middle.
struct NubCatchLight: View {
    var radius: CGFloat
    var side: EdgeSide

    var body: some View {
        let edge = EdgeNubMetrics.edgePoint(side: side)
        let dir: CGFloat = side == .right ? -1 : 1
        let span = 74.0
        Path { path in
            let steps = 56
            for i in 0...steps {
                let a = (-span + 2 * span * Double(i) / Double(steps)) * .pi / 180
                let pt = CGPoint(x: edge.x + dir * (radius - 0.5) * CGFloat(cos(a)),
                                 y: edge.y + (radius - 0.5) * CGFloat(sin(a)))
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
        }
        .stroke(LinearGradient(stops: [
            .init(color: .white.opacity(0.36), location: 0.1),
            .init(color: .white.opacity(0.05), location: 0.5),
            .init(color: .white.opacity(0.16), location: 0.9),
        ], startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
    }
}

struct NubBehindWindowGlass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        v.appearance = NSAppearance(named: .darkAqua)
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Round tile inside the goal ring, the MRR in mono, and a ten-dot bar.
struct NubReadout: View {
    var snapshot: WidgetSnapshot
    var focused: Bool
    var animated: Bool

    var body: some View {
        let text = snapshot.isConfigured
            ? CurrencyFormatter.formatWholeCurrency(snapshot.totalMRR, symbol: snapshot.currencySymbol) : "—"
        VStack(spacing: 0) {
            MRRBadge(fraction: snapshot.goalFraction)
                .padding(.bottom, 4)
            RollingValue(text: text, focused: focused, animated: animated)
                .font(.system(size: 22, weight: .semibold, design: .monospaced))
                .tracking(-1)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .frame(width: 60)
            DotBar(fraction: snapshot.isConfigured ? snapshot.goalFraction : nil)
                .padding(.top, 6)
        }
    }
}
