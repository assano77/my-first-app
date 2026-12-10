import SwiftUI
import CoreLocation

/// 地図なしでルートの形だけを描く（シェア画像・一覧のサムネイル用）
struct RouteShape: Shape {
    let segments: [[CLLocationCoordinate2D]]

    func path(in rect: CGRect) -> Path {
        let all = segments.flatMap { $0 }
        guard all.count > 1 else { return Path() }

        // 緯度による横方向の縮みを補正
        let meanLat = all.map(\.latitude).reduce(0, +) / Double(all.count)
        let k = cos(meanLat * .pi / 180)
        let xs = all.map { $0.longitude * k }
        let ys = all.map(\.latitude)
        let minX = xs.min()!, maxX = xs.max()!
        let minY = ys.min()!, maxY = ys.max()!
        let w = max(maxX - minX, 1e-9)
        let h = max(maxY - minY, 1e-9)
        let scale = min(Double(rect.width) / w, Double(rect.height) / h)
        let offsetX = Double(rect.midX) - w * scale / 2
        let offsetY = Double(rect.midY) - h * scale / 2

        var path = Path()
        for segment in segments where segment.count > 1 {
            for (i, c) in segment.enumerated() {
                let point = CGPoint(x: offsetX + (c.longitude * k - minX) * scale,
                                    y: offsetY + (maxY - c.latitude) * scale)
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
        return path
    }
}

/// 光るルート線
struct GlowingRoute: View {
    let segments: [[CLLocationCoordinate2D]]
    var color: Color = Theme.accent
    var lineWidth: CGFloat = 4

    var body: some View {
        let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
        ZStack {
            RouteShape(segments: segments)
                .stroke(color.opacity(0.6), style: style)
                .blur(radius: lineWidth * 1.5)
            RouteShape(segments: segments)
                .stroke(color, style: style)
        }
    }
}
