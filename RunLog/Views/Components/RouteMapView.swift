import SwiftUI
import MapKit

/// ダークな地図にルートを描く
struct RouteMapView: View {
    let segments: [[CLLocationCoordinate2D]]

    var body: some View {
        Map(initialPosition: .automatic) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                MapPolyline(coordinates: segment)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            if let start = segments.first?.first {
                Annotation("スタート", coordinate: start) {
                    Circle()
                        .fill(.white)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(.black, lineWidth: 3))
                }
                .annotationTitles(.hidden)
            }
            if let goal = segments.last?.last {
                Annotation("ゴール", coordinate: goal) {
                    Image(systemName: "flag.checkered")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(6)
                        .background(Circle().fill(Theme.accent))
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
        .environment(\.colorScheme, .dark)
    }
}
