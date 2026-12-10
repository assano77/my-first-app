import SwiftUI
import UIKit

enum OverlayTemplate: String, CaseIterable, Identifiable {
    case bold, minimal, route
    var id: String { rawValue }

    var title: String {
        switch self {
        case .bold: return "BOLD"
        case .minimal: return "MINIMAL"
        case .route: return "ROUTE"
        }
    }
}

enum ShareAspect: String, CaseIterable, Identifiable {
    case feed, story, square
    var id: String { rawValue }

    var title: String {
        switch self {
        case .feed: return "フィード 4:5"
        case .story: return "ストーリーズ 9:16"
        case .square: return "正方形 1:1"
        }
    }

    /// 書き出しサイズ（Instagram 推奨サイズ）
    var size: CGSize {
        switch self {
        case .feed: return CGSize(width: 1080, height: 1350)
        case .story: return CGSize(width: 1080, height: 1920)
        case .square: return CGSize(width: 1080, height: 1080)
        }
    }
}

/// 写真の上に記録を重ねたシェア画像。size に合わせてすべての要素が拡大縮小する
struct OverlayCanvas: View {
    let run: RunSnapshot
    let photo: UIImage?
    let template: OverlayTemplate
    let size: CGSize

    /// 1080px 基準の倍率
    private var s: CGFloat { size.width / 1080 }

    var body: some View {
        ZStack {
            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
                LinearGradient(colors: [.black.opacity(0.45), .clear, .clear, .black.opacity(0.75)],
                               startPoint: .top, endPoint: .bottom)
            }
            content
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(photo == nil ? 0 : 0.35), radius: 12 * s)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var content: some View {
        switch template {
        case .bold: bold
        case .minimal: minimal
        case .route: route
        }
    }

    // MARK: - BOLD：大きな距離（Nike Run Club 風）

    private var bold: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                brand
                Spacer()
                Text(Fmt.shortDate(run.startDate))
                    .font(.system(size: 30 * s, weight: .bold).width(.expanded))
            }
            Spacer()
            if run.hasRoute {
                GlowingRoute(segments: run.coordinateSegments, lineWidth: 7 * s)
                    .frame(width: 280 * s, height: 280 * s)
                    .padding(.bottom, 30 * s)
            }
            Text(Fmt.km(run.distance))
                .font(.metric(330 * s))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.bottom, -30 * s)
            Text("KILOMETERS")
                .font(.caps(34 * s, weight: .black))
                .tracking(10 * s)
                .foregroundStyle(Theme.accent)
                .padding(.bottom, 40 * s)
            HStack(alignment: .top, spacing: 70 * s) {
                stat("PACE", Fmt.pace(run.averagePace), unit: "/km")
                stat("TIME", Fmt.duration(run.duration))
                if run.elevationGain >= 1 {
                    stat("ELEV", String(format: "%.0f", run.elevationGain), unit: "m")
                }
            }
            .padding(.bottom, 36 * s)
            weatherLine
        }
        .padding(72 * s)
    }

    // MARK: - MINIMAL：中央に縦並び（Strava 風）

    private var minimal: some View {
        VStack(spacing: 44 * s) {
            Spacer()
            centered("DISTANCE", Fmt.km(run.distance), unit: "km")
            centered("PACE", Fmt.pace(run.averagePace), unit: "/km")
            centered("TIME", Fmt.duration(run.duration), unit: nil)
            if run.hasRoute {
                GlowingRoute(segments: run.coordinateSegments, color: .white, lineWidth: 6 * s)
                    .frame(width: 220 * s, height: 220 * s)
            }
            Spacer()
            weatherLine
            brand
        }
        .padding(72 * s)
        .frame(maxWidth: .infinity)
    }

    // MARK: - ROUTE：ルートを主役に

    private var route: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6 * s) {
                    Text(Fmt.runTitle(run.startDate))
                        .font(.system(size: 44 * s, weight: .black))
                    Text(Fmt.date(run.startDate))
                        .font(.system(size: 26 * s, weight: .semibold))
                        .opacity(0.8)
                }
                Spacer()
                brand
            }
            Spacer(minLength: 30 * s)
            if run.hasRoute {
                GlowingRoute(segments: run.coordinateSegments, lineWidth: 12 * s)
                    .padding(40 * s)
            } else {
                Spacer()
            }
            Spacer(minLength: 30 * s)
            weatherLine
                .padding(.bottom, 40 * s)
            HStack(spacing: 0) {
                stat("DISTANCE", Fmt.km(run.distance), unit: "km", center: true)
                Rectangle().fill(.white.opacity(0.35)).frame(width: 2 * s, height: 110 * s)
                stat("PACE", Fmt.pace(run.averagePace), unit: "/km", center: true)
                Rectangle().fill(.white.opacity(0.35)).frame(width: 2 * s, height: 110 * s)
                stat("TIME", Fmt.duration(run.duration), center: true)
            }
        }
        .padding(72 * s)
    }

    // MARK: - 部品

    private var brand: some View {
        HStack(spacing: 10 * s) {
            Image(systemName: "figure.run")
                .font(.system(size: 30 * s, weight: .black))
                .foregroundStyle(Theme.accent)
            Text("RUNLOG")
                .font(.system(size: 30 * s, weight: .black).width(.expanded))
                .tracking(4 * s)
        }
    }

    private func stat(_ label: String, _ value: String, unit: String? = nil, center: Bool = false) -> some View {
        VStack(alignment: center ? .center : .leading, spacing: 4 * s) {
            Text(label)
                .font(.caps(22 * s, weight: .bold))
                .tracking(3 * s)
                .opacity(0.75)
            HStack(alignment: .firstTextBaseline, spacing: 4 * s) {
                Text(value)
                    .font(.metric(84 * s, weight: .heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let unit {
                    Text(unit)
                        .font(.system(size: 28 * s, weight: .bold))
                        .opacity(0.75)
                }
            }
        }
        .frame(maxWidth: center ? .infinity : nil)
    }

    private func centered(_ label: String, _ value: String, unit: String?) -> some View {
        VStack(spacing: 2 * s) {
            Text(label)
                .font(.caps(24 * s, weight: .bold))
                .tracking(6 * s)
                .opacity(0.75)
            HStack(alignment: .firstTextBaseline, spacing: 8 * s) {
                Text(value)
                    .font(.metric(150 * s, weight: .heavy))
                if let unit {
                    Text(unit)
                        .font(.system(size: 40 * s, weight: .bold))
                        .opacity(0.8)
                }
            }
        }
    }

    @ViewBuilder
    private var weatherLine: some View {
        if let w = run.weather {
            HStack(spacing: 26 * s) {
                HStack(spacing: 8 * s) {
                    Image(systemName: w.symbolName)
                        .symbolRenderingMode(.multicolor)
                    Text(w.temperatureText)
                }
                Text("湿度 \(w.humidityText)")
                HStack(spacing: 6 * s) {
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 20 * s))
                        .rotationEffect(.degrees(w.windDirection + 180))
                    Text(w.windText)
                }
                Text("WBGT \(w.wbgtText)")
            }
            .font(.system(size: 28 * s, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
    }
}
