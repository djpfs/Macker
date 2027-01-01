//===----------------------------------------------------------------------===//
// Sparkline — a tiny inline chart for a series of values.
//===----------------------------------------------------------------------===//

import SwiftUI

/// A minimal line chart for a time series of values.
struct Sparkline: View {
    /// The values to plot, oldest first.
    let values: [Double]
    /// The color of the line.
    var color: Color = .accentColor
    /// The line width.
    var lineWidth: CGFloat = 2

    var body: some View {
        GeometryReader { geo in
            let inset: CGFloat = 8
            let plotSize = CGSize(
                width: max(geo.size.width - inset * 2, 1),
                height: max(geo.size.height - inset * 2, 1)
            )
            let points = normalizedPoints(in: plotSize).map {
                CGPoint(x: $0.x + inset, y: $0.y + inset)
            }
            ZStack {
                ChartGrid(lines: 3)
                    .padding(.horizontal, inset)
                    .padding(.vertical, inset)

                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: CGPoint(x: first.x, y: geo.size.height - inset))
                    for point in points {
                        path.addLine(to: point)
                    }
                    path.addLine(to: CGPoint(x: points.last?.x ?? inset, y: geo.size.height - inset))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.22), color.opacity(0.02)],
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
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))

                if points.count >= 2, let last = points.last {
                    Circle()
                        .fill(color)
                        .frame(width: 6, height: 6)
                        .position(last)
                }
            }
        }
    }

    /// Map the values into view coordinates.
    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        guard !values.isEmpty, size.width > 0, size.height > 0 else { return [] }
        let minValue = min(values.min() ?? 0, 0)
        let maxValue = values.max() ?? 1
        let range = max(maxValue - minValue, 0.0001)
        let step = size.width / CGFloat(max(values.count - 1, 1))
        return values.enumerated().map { index, value in
            let x = values.count == 1 ? size.width : CGFloat(index) * step
            let y = size.height - CGFloat((value - minValue) / range) * size.height
            return CGPoint(x: x, y: y)
        }
    }
}
