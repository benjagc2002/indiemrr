import SwiftUI

struct SparklineView: View {
    let values: [Double]
    let strokeColor: Color
    let emptyColor: Color
    var lineWidth: CGFloat = 2.0
    /// Opacity at the top of the area fill under the line.
    var fillOpacity: Double = 0.24

    var body: some View {
        GeometryReader { proxy in
            let normalized = SparklineNormalizer.normalize(values)
            let width = proxy.size.width
            let height = proxy.size.height

            if normalized.count < 2 || width <= 2 || height <= 2 {
                // Subtle baseline when not enough history exists yet.
                Path { path in
                    let y = height * 0.65
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: width, y: y))
                }
                .stroke(
                    emptyColor,
                    style: StrokeStyle(lineWidth: 1.25, lineCap: .round, dash: [3, 4])
                )
            } else {
                let insetX: CGFloat = 3
                let insetTop: CGFloat = 4
                let insetBottom: CGFloat = 4
                let usableWidth = max(1, width - insetX * 2)
                let usableHeight = max(1, height - insetTop - insetBottom)
                let stepX = usableWidth / CGFloat(normalized.count - 1)

                let points: [CGPoint] = normalized.enumerated().map { index, value in
                    let x = insetX + CGFloat(index) * stepX
                    let y = insetTop + usableHeight * (1.0 - CGFloat(value))
                    return CGPoint(x: x, y: y)
                }

                ZStack {
                    Path { path in
                        guard let first = points.first, let last = points.last else { return }
                        path.move(to: CGPoint(x: first.x, y: height))
                        path.addLine(to: first)
                        for point in points.dropFirst() {
                            path.addLine(to: point)
                        }
                        path.addLine(to: CGPoint(x: last.x, y: height))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [
                                strokeColor.opacity(fillOpacity),
                                strokeColor.opacity(0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    Path { path in
                        guard let first = points.first else { return }
                        path.move(to: first)
                        for point in points.dropFirst() {
                            path.addLine(to: point)
                        }
                    }
                    .stroke(
                        strokeColor,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                    )

                    if let last = points.last {
                        Circle()
                            .fill(strokeColor)
                            .frame(width: 5, height: 5)
                            .position(x: last.x, y: last.y)
                    }
                }
            }
        }
    }
}
