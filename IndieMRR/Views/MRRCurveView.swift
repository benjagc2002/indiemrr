import SwiftUI

/// Full-bleed MRR history: smooth area chart, latest-point dot and an optional dashed goal line.
struct MRRCurveView: View {
    let values: [Double]
    let goal: Double?
    let symbol: String
    let lineColor: Color
    let guideColor: Color
    let labelColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: Double = 0

    /// Snapshot runs render once, so they skip the draw-in.
    private var animates: Bool {
        !reduceMotion && UserDefaults.standard.string(forKey: "snapshot") == nil
    }

    private let insetTop: CGFloat = 76
    private let insetBottom: CGFloat = 10

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let finite = values.filter(\.isFinite)
            ZStack(alignment: .topLeading) {
                if finite.count < 2 {
                    placeholder(size: size)
                } else {
                    chart(values: finite, size: size)
                }
            }
            .frame(width: size.width, height: size.height)
        }
        .onAppear {
            if animates {
                progress = 0
                withAnimation(.easeOut(duration: 0.9)) { progress = 1 }
            } else {
                progress = 1
            }
        }
    }

    // MARK: - Chart

    @ViewBuilder
    private func chart(values: [Double], size: CGSize) -> some View {
        let scale = MRRCurveScale(values: values, goal: goal)
        let plotTop = insetTop
        let plotHeight = max(1, size.height - insetTop - insetBottom)
        let yFor: (Double) -> CGFloat = { plotTop + plotHeight * (1 - CGFloat(scale.fraction($0))) }
        let plotWidth = size.width - 11
        let step = plotWidth / CGFloat(values.count - 1)
        let points = values.enumerated().map { CGPoint(x: CGFloat($0.offset) * step, y: yFor($0.element)) }
        let line = Self.smoothPath(points)
        let area = Self.areaPath(points, width: size.width, bottom: size.height)
        let last = points[points.count - 1]

        area
            .fill(LinearGradient(
                colors: [lineColor.opacity(0.45), lineColor.opacity(0)],
                startPoint: .top, endPoint: .bottom))
            .opacity(progress)

        if let goal, goal > 0, scale.showsGoalLine {
            let gy = yFor(goal)
            Path { p in
                p.move(to: CGPoint(x: 0, y: gy))
                p.addLine(to: CGPoint(x: size.width, y: gy))
            }
            .stroke(guideColor, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

            Text("goal \(CurrencyFormatter.formatWholeCurrency(goal, symbol: symbol))")
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundStyle(labelColor)
                .fixedSize()
                .padding(.trailing, 14)
                .frame(width: size.width, alignment: .trailing)
                .offset(y: gy - 17)
        }

        line
            .trim(from: 0, to: progress)
            .stroke(lineColor, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))

        ZStack {
            Circle().fill(lineColor.opacity(0.22)).frame(width: 16, height: 16)
            Circle().fill(lineColor).frame(width: 7, height: 7)
        }
        .position(x: last.x, y: last.y)
        .opacity(progress)
    }

    private func placeholder(size: CGSize) -> some View {
        let y = insetTop + (size.height - insetTop - insetBottom) * 0.55
        return ZStack(alignment: .topLeading) {
            Path { p in
                p.move(to: CGPoint(x: 0, y: y))
                p.addLine(to: CGPoint(x: size.width, y: y))
            }
            .stroke(guideColor, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [4, 5]))

            Text("history builds up daily")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(labelColor)
                .position(x: size.width / 2, y: y + 16)
        }
    }

    // MARK: - Paths

    /// Catmull-Rom through the points, with control-point y clamped so the curve never overshoots a sample.
    static func smoothPath(_ pts: [CGPoint]) -> Path {
        Path { path in
            guard let first = pts.first else { return }
            path.move(to: first)
            guard pts.count > 1 else { return }
            for i in 0..<(pts.count - 1) {
                let p0 = pts[max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[min(i + 2, pts.count - 1)]
                let lo = min(p1.y, p2.y), hi = max(p1.y, p2.y)
                let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: min(max(p1.y + (p2.y - p0.y) / 6, lo), hi))
                let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: min(max(p2.y - (p3.y - p1.y) / 6, lo), hi))
                path.addCurve(to: p2, control1: c1, control2: c2)
            }
        }
    }

    static func areaPath(_ pts: [CGPoint], width: CGFloat, bottom: CGFloat) -> Path {
        var path = smoothPath(pts)
        guard let first = pts.first, let last = pts.last else { return path }
        path.addLine(to: CGPoint(x: width, y: last.y))
        path.addLine(to: CGPoint(x: width, y: bottom))
        path.addLine(to: CGPoint(x: first.x, y: bottom))
        path.closeSubpath()
        return path
    }
}

/// SF Mono amounts with a proportional, tightly kerned thousands comma so "$1,284" doesn't read "$1, 284".
enum MonoAmount {
    static func text(_ string: String, size: CGFloat, weight: Font.Weight, tracking: CGFloat) -> Text {
        var out = AttributedString()
        for ch in string {
            var piece = AttributedString(String(ch))
            if ch == "," {
                piece.font = .system(size: size, weight: weight)
                piece.kern = -size * 0.04
            } else {
                piece.font = .system(size: size, weight: weight, design: .monospaced)
                piece.kern = tracking
            }
            out.append(piece)
        }
        return Text(out)
    }
}
