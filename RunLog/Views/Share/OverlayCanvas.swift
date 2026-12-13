import SwiftUI
import UIKit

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

/// 写真・動画の上に重ねる記録のステッカー。size に合わせてすべての要素が拡大縮小する
struct OverlayCanvas: View {
    let run: RunSnapshot
    let photo: UIImage?
    let style: OverlayStyle
    let size: CGSize

    /// 1080px 基準の倍率（横長・正方形でもはみ出さないよう高さも考慮）
    private var s: CGFloat { min(size.width, size.height * 0.8) / 1080 }
    /// 文字用の倍率（大きさスライダーを反映）
    private var t: CGFloat { s * CGFloat(style.textScale) }
    private var tint: Color { style.color.color }
    private var f: OverlayFont { style.font }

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
                .shadow(color: .black.opacity(0.35), radius: 12 * s)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var content: some View {
        switch style.template {
        case .bold: bold
        case .minimal: minimal
        case .route: route
        case .card: card
        case .badge: badge
        case .stack: stack
        case .splits: splits
        case .weather: weather
        case .corner: corner
        }
    }

    // MARK: - BOLD：大きな距離

    private var bold: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                brand
                Spacer()
                Text(Fmt.shortDate(run.startDate))
                    .font(f.label(30 * t))
            }
            Spacer()
            if run.hasRoute {
                GlowingRoute(segments: run.coordinateSegments, color: tint, lineWidth: 7 * s)
                    .frame(width: 260 * s, height: 260 * s)
                    .padding(.bottom, 30 * s)
            }
            bigNumber(Fmt.km(run.distance), size: 320)
                .padding(.bottom, -20 * s)
            Text("KILOMETERS")
                .font(f.label(34 * t))
                .tracking(10 * t)
                .foregroundStyle(tint)
                .padding(.bottom, 40 * s)
            HStack(alignment: .top, spacing: 70 * s) {
                stat("PACE", Fmt.pace(run.averagePace), unit: "/km")
                stat("TIME", Fmt.duration(run.duration))
                if run.elevationGain >= 1 {
                    stat("ELEV", String(format: "%.0f", run.elevationGain), unit: "m")
                }
            }
            .padding(.bottom, 36 * s)
            weatherLine()
        }
        .padding(72 * s)
    }

    // MARK: - MINIMAL：中央に縦並び

    private var minimal: some View {
        VStack(spacing: 44 * s) {
            Spacer()
            centered("DISTANCE", Fmt.km(run.distance), unit: "km")
            centered("PACE", Fmt.pace(run.averagePace), unit: "/km")
            centered("TIME", Fmt.duration(run.duration), unit: nil)
            if run.hasRoute {
                GlowingRoute(segments: run.coordinateSegments, color: tint, lineWidth: 6 * s)
                    .frame(width: 200 * s, height: 200 * s)
            }
            Spacer()
            weatherLine()
            brand
        }
        .padding(72 * s)
        .frame(maxWidth: .infinity)
    }

    // MARK: - ROUTE：ルートが主役

    private var route: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6 * s) {
                    Text(Fmt.runTitle(run.startDate))
                        .font(f.text(44 * t))
                    Text(Fmt.date(run.startDate))
                        .font(f.text(26 * t))
                        .opacity(0.8)
                }
                Spacer()
                brand
            }
            Spacer(minLength: 30 * s)
            if run.hasRoute {
                GlowingRoute(segments: run.coordinateSegments, color: tint, lineWidth: 12 * s)
                    .padding(40 * s)
            } else {
                Spacer()
            }
            Spacer(minLength: 30 * s)
            weatherLine()
                .padding(.bottom, 40 * s)
            statRow(valueSize: 84)
        }
        .padding(72 * s)
    }

    // MARK: - CARD：下に半透明のカード

    private var card: some View {
        VStack {
            Spacer()
            VStack(alignment: .leading, spacing: 30 * s) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6 * s) {
                        Text(Fmt.runTitle(run.startDate))
                            .font(f.text(38 * t))
                        Text(Fmt.date(run.startDate))
                            .font(f.text(24 * t))
                            .opacity(0.7)
                    }
                    Spacer()
                    if run.hasRoute {
                        GlowingRoute(segments: run.coordinateSegments, color: tint, lineWidth: 5 * s)
                            .frame(width: 140 * s, height: 140 * s)
                    }
                }
                statRow(valueSize: 72)
                weatherLine(size: 24)
            }
            .padding(44 * s)
            .background(
                RoundedRectangle(cornerRadius: 44 * s, style: .continuous)
                    .fill(Color.black.opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 44 * s, style: .continuous)
                    .stroke(tint.opacity(0.7), lineWidth: 3 * s)
            )
        }
        .padding(56 * s)
    }

    // MARK: - BADGE：円形のバッジ

    private var badge: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.45))
            Circle()
                .stroke(tint, lineWidth: 12 * s)
            Circle()
                .inset(by: 30 * s)
                .stroke(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 3 * s, dash: [8 * s, 10 * s]))
            VStack(spacing: 8 * s) {
                Text(Fmt.shortDate(run.startDate))
                    .font(f.label(24 * t))
                    .opacity(0.8)
                bigNumber(Fmt.km(run.distance), size: 190)
                Text("KILOMETERS")
                    .font(f.label(26 * t))
                    .tracking(8 * t)
                    .foregroundStyle(tint)
                HStack(spacing: 30 * s) {
                    Text("\(Fmt.pace(run.averagePace))/km")
                    Text(Fmt.duration(run.duration))
                }
                .font(f.label(32 * t))
                .padding(.top, 10 * s)
                brand
                    .scaleEffect(0.8)
                    .padding(.top, 6 * s)
            }
            .padding(80 * s)
        }
        .frame(width: 660 * s, height: 660 * s)
    }

    // MARK: - STACK：ポスター風に数字を積む

    private var stack: some View {
        VStack(alignment: .leading, spacing: -24 * s) {
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 10 * s) {
                bigNumber(Fmt.km(run.distance), size: 250)
                    .foregroundStyle(tint)
                Text("KM")
                    .font(f.display(80 * t))
                    .foregroundStyle(tint)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10 * s) {
                bigNumber(Fmt.pace(run.averagePace), size: 250)
                Text("/KM")
                    .font(f.display(80 * t))
            }
            bigNumber(Fmt.duration(run.duration), size: 250)
            VStack(alignment: .leading, spacing: 18 * s) {
                Text("\(Fmt.runTitle(run.startDate))・\(Fmt.date(run.startDate))")
                    .font(f.text(28 * t))
                weatherLine(size: 26)
                brand
            }
            .padding(.top, 50 * s)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(72 * s)
    }

    // MARK: - SPLITS：ラップ一覧

    private var splits: some View {
        let rows = run.splitRows
        let maxRows = max(1, min(12, Int(size.height * 0.42 / (56 * s))))
        let shown = Array(rows.prefix(maxRows))
        let slowest = rows.map(\.pace).max() ?? 1
        let fastest = rows.map(\.pace).min() ?? 0

        return VStack(alignment: .leading, spacing: 18 * s) {
            HStack {
                brand
                Spacer()
                Text(Fmt.shortDate(run.startDate))
                    .font(f.label(28 * t))
            }
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 10 * s) {
                bigNumber(Fmt.km(run.distance), size: 170)
                Text("KM")
                    .font(f.label(40 * t))
                    .foregroundStyle(tint)
                Spacer()
                VStack(alignment: .trailing, spacing: 6 * s) {
                    Text(Fmt.duration(run.duration))
                    Text("\(Fmt.pace(run.averagePace))/km")
                }
                .font(f.label(34 * t))
            }
            .padding(.bottom, 10 * s)

            ForEach(shown) { row in
                HStack(spacing: 20 * s) {
                    Text(row.label)
                        .font(f.label(24 * t))
                        .frame(width: 90 * s, alignment: .leading)
                        .opacity(0.7)
                    Text(Fmt.pace(row.pace))
                        .font(f.display(40 * t))
                        .frame(width: 150 * s, alignment: .leading)
                    GeometryReader { geo in
                        Capsule()
                            .fill(row.pace == fastest ? tint : Color.white.opacity(0.55))
                            .frame(width: geo.size.width * splitRatio(row.pace, slowest: slowest, fastest: fastest),
                                   height: 14 * s)
                            .frame(maxHeight: .infinity)
                    }
                }
                .frame(height: 44 * s)
            }
            if rows.count > shown.count {
                Text("ほか \(rows.count - shown.count) 区間")
                    .font(f.text(22 * t))
                    .opacity(0.6)
            }
            weatherLine(size: 24)
                .padding(.top, 14 * s)
        }
        .padding(72 * s)
    }

    private func splitRatio(_ pace: Double, slowest: Double, fastest: Double) -> CGFloat {
        let top = slowest * 1.15
        let ratio = (top - pace) / max(top - fastest, 0.001)
        return CGFloat(max(0.15, min(1, ratio)))
    }

    // MARK: - WEATHER：天気が主役

    private var weather: some View {
        VStack(alignment: .leading, spacing: 34 * s) {
            HStack {
                brand
                Spacer()
                Text(Fmt.date(run.startDate))
                    .font(f.text(26 * t))
            }
            Spacer()
            if let w = run.weather {
                HStack(alignment: .center, spacing: 34 * s) {
                    WeatherGlyph(weather: w)
                        .frame(width: 170 * t, height: 170 * t)
                    VStack(alignment: .leading, spacing: 4 * s) {
                        bigNumber(w.temperatureText, size: 170)
                        Text("\(w.conditionText)・体感 \(String(format: "%.0f℃", w.apparentTemperature))")
                            .font(f.text(30 * t))
                            .opacity(0.85)
                    }
                }
                Grid(alignment: .leading, horizontalSpacing: 50 * s, verticalSpacing: 26 * s) {
                    GridRow {
                        weatherCell("HUMIDITY", w.humidityText)
                        weatherCell("WIND", w.windText)
                    }
                    GridRow {
                        weatherCell("PRESSURE", w.pressureText)
                        VStack(alignment: .leading, spacing: 4 * s) {
                            Text("WBGT")
                                .font(f.label(22 * t))
                                .tracking(3 * t)
                                .opacity(0.7)
                            HStack(alignment: .firstTextBaseline, spacing: 12 * s) {
                                Text(w.wbgtText)
                                    .font(f.display(56 * t))
                                    .foregroundStyle(w.wbgtLevel.color)
                                Text(w.wbgtLevel.label)
                                    .font(f.text(24 * t))
                                    .foregroundStyle(w.wbgtLevel.color)
                            }
                        }
                    }
                }
            } else {
                Text("天気データなし")
                    .font(f.text(36 * t))
                    .opacity(0.7)
            }
            Rectangle()
                .fill(tint)
                .frame(height: 4 * s)
            statRow(valueSize: 70)
            if run.weather != nil {
                weatherCredit
            }
        }
        .padding(72 * s)
    }

    private func weatherCell(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4 * s) {
            Text(label)
                .font(f.label(22 * t))
                .tracking(3 * t)
                .opacity(0.7)
            Text(value)
                .font(f.display(56 * t))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }

    // MARK: - CORNER：左上に小さく（動画向き）

    private var corner: some View {
        VStack {
            HStack {
                VStack(alignment: .leading, spacing: 10 * s) {
                    HStack(spacing: 10 * s) {
                        BrandMark(color: tint)
                            .frame(width: 26 * t, height: 26 * t)
                        Text(Fmt.shortDate(run.startDate))
                    }
                    .font(f.label(24 * t))
                    HStack(alignment: .firstTextBaseline, spacing: 8 * s) {
                        bigNumber(Fmt.km(run.distance), size: 110)
                        Text("KM")
                            .font(f.label(30 * t))
                            .foregroundStyle(tint)
                    }
                    Text("\(Fmt.pace(run.averagePace))/km ・ \(Fmt.duration(run.duration))")
                        .font(f.label(30 * t))
                    if let w = run.weather {
                        HStack(spacing: 14 * s) {
                            WeatherGlyph(weather: w)
                                .frame(width: 30 * t, height: 30 * t)
                            Text(w.temperatureText)
                            Text("WBGT \(w.wbgtText)")
                        }
                        .font(f.text(24 * t))
                        weatherCredit
                    }
                }
                .padding(36 * s)
                .background(
                    RoundedRectangle(cornerRadius: 32 * s, style: .continuous)
                        .fill(Color.black.opacity(0.4))
                )
                Spacer()
            }
            Spacer()
        }
        .padding(56 * s)
    }

    // MARK: - 部品

    private var brand: some View {
        HStack(spacing: 10 * s) {
            BrandMark(color: tint)
                .frame(width: 32 * t, height: 32 * t)
            Text("PACEPRINT")
                .font(f.label(30 * t))
                .tracking(4 * t)
        }
    }

    private func bigNumber(_ text: String, size: CGFloat) -> some View {
        Text(text)
            .font(f.display(size * t))
            .lineLimit(1)
            .minimumScaleFactor(0.4)
    }

    private func statRow(valueSize: CGFloat) -> some View {
        HStack(spacing: 0) {
            stat("DISTANCE", Fmt.km(run.distance), unit: "km", center: true, valueSize: valueSize)
            Rectangle().fill(Color.white.opacity(0.35)).frame(width: 2 * s, height: valueSize * 1.3 * s)
            stat("PACE", Fmt.pace(run.averagePace), unit: "/km", center: true, valueSize: valueSize)
            Rectangle().fill(Color.white.opacity(0.35)).frame(width: 2 * s, height: valueSize * 1.3 * s)
            stat("TIME", Fmt.duration(run.duration), center: true, valueSize: valueSize)
        }
    }

    private func stat(_ label: String, _ value: String, unit: String? = nil,
                      center: Bool = false, valueSize: CGFloat = 84) -> some View {
        VStack(alignment: center ? .center : .leading, spacing: 4 * s) {
            Text(label)
                .font(f.label(22 * t))
                .tracking(3 * t)
                .opacity(0.75)
            HStack(alignment: .firstTextBaseline, spacing: 4 * s) {
                Text(value)
                    .font(f.display(valueSize * t))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let unit {
                    Text(unit)
                        .font(f.label(valueSize * 0.33 * t))
                        .opacity(0.75)
                }
            }
        }
        .frame(maxWidth: center ? .infinity : nil)
    }

    private func centered(_ label: String, _ value: String, unit: String?) -> some View {
        VStack(spacing: 2 * s) {
            Text(label)
                .font(f.label(24 * t))
                .tracking(6 * t)
                .foregroundStyle(tint)
            HStack(alignment: .firstTextBaseline, spacing: 8 * s) {
                Text(value)
                    .font(f.display(150 * t))
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                if let unit {
                    Text(unit)
                        .font(f.label(40 * t))
                        .opacity(0.8)
                }
            }
        }
    }

    @ViewBuilder
    private func weatherLine(size: CGFloat = 28) -> some View {
        if let w = run.weather {
            VStack(alignment: .leading, spacing: 6 * s) {
                HStack(spacing: 26 * s) {
                    HStack(spacing: 8 * s) {
                        WeatherGlyph(weather: w)
                            .frame(width: size * 1.2 * t, height: size * 1.2 * t)
                        Text(w.temperatureText)
                    }
                    Text("湿度 \(w.humidityText)")
                    HStack(spacing: 6 * s) {
                        WindArrowShape()
                            .fill(Color.white)
                            .frame(width: size * 0.5 * t, height: size * 0.6 * t)
                            .rotationEffect(.degrees(w.windDirection + 180))
                        Text(w.windText)
                    }
                    Text("WBGT \(w.wbgtText)")
                }
                .font(f.text(size * t))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                weatherCredit
            }
        }
    }

    /// 天気データの出典（Open-Meteo の利用条件 CC BY 4.0 による表示）
    private var weatherCredit: some View {
        Text("Weather data: Open-Meteo.com")
            .font(.system(size: 15 * t, weight: .medium))
            .opacity(0.55)
    }
}
