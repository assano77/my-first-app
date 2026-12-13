import SwiftUI

// シェア画像（外部に投稿される画像）では、Apple の SF Symbols を使わず、
// ここで描いたオリジナルのマークだけを使う。

// MARK: - Paceprint のマーク（ルートを表すジグザグ線）

struct BrandMark: View {
    var color: Color = Theme.accent

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let lineWidth = max(1, w * 0.14)
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: w * 0.12, y: h * 0.82))
                    p.addLine(to: CGPoint(x: w * 0.36, y: h * 0.50))
                    p.addLine(to: CGPoint(x: w * 0.56, y: h * 0.66))
                    p.addLine(to: CGPoint(x: w * 0.84, y: h * 0.22))
                }
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                Circle()
                    .stroke(color, lineWidth: lineWidth * 0.7)
                    .frame(width: w * 0.30, height: w * 0.30)
                    .position(x: w * 0.84, y: h * 0.22)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - 風向きの矢印

struct WindArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.28))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - 天気のマーク

struct WeatherGlyph: View {
    let weather: WeatherSnapshot

    enum Kind { case clear, partly, cloudy, fog, drizzle, rain, snow, thunder }

    private var kind: Kind {
        switch weather.weatherCode {
        case 0, 1: return .clear
        case 2: return .partly
        case 3: return .cloudy
        case 45, 48: return .fog
        case 51, 53, 55, 56, 57: return .drizzle
        case 61, 63, 65, 66, 67, 80, 81, 82: return .rain
        case 71, 73, 75, 77, 85, 86: return .snow
        case 95, 96, 99: return .thunder
        default: return .cloudy
        }
    }

    private let sunColor = Color(red: 1.0, green: 0.78, blue: 0.2)
    private let moonColor = Color(red: 0.95, green: 0.92, blue: 0.75)
    private let cloudColor = Color(white: 0.92)
    private let dropColor = Color(red: 0.45, green: 0.75, blue: 1.0)

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                switch kind {
                case .clear:
                    celestial(size: w * 0.62)
                case .partly:
                    celestial(size: w * 0.5)
                        .offset(x: w * 0.16, y: -w * 0.16)
                    cloud(width: w * 0.78)
                        .offset(y: w * 0.1)
                case .cloudy:
                    cloud(width: w * 0.9)
                case .fog:
                    VStack(spacing: w * 0.1) {
                        ForEach(0..<3, id: \.self) { i in
                            Capsule()
                                .fill(cloudColor)
                                .frame(width: w * (i == 1 ? 0.62 : 0.8), height: w * 0.09)
                        }
                    }
                case .drizzle, .rain, .snow, .thunder:
                    cloud(width: w * 0.86)
                        .offset(y: -w * 0.14)
                    precipitation(width: w)
                        .offset(y: w * 0.28)
                }
            }
            .frame(width: w, height: w)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder
    private func celestial(size: CGFloat) -> some View {
        if weather.isDay {
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    Capsule()
                        .fill(sunColor)
                        .frame(width: size * 0.1, height: size * 0.24)
                        .offset(y: -size * 0.52)
                        .rotationEffect(.degrees(Double(i) * 45))
                }
                Circle()
                    .fill(sunColor)
                    .frame(width: size * 0.62, height: size * 0.62)
            }
            .frame(width: size, height: size)
        } else {
            // 三日月
            Circle()
                .fill(moonColor)
                .frame(width: size * 0.8, height: size * 0.8)
                .mask(
                    ZStack {
                        Rectangle()
                        Circle()
                            .frame(width: size * 0.7, height: size * 0.7)
                            .offset(x: size * 0.26, y: -size * 0.16)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                )
                .frame(width: size, height: size)
        }
    }

    private func cloud(width: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Capsule()
                .fill(cloudColor)
                .frame(width: width, height: width * 0.36)
            Circle()
                .fill(cloudColor)
                .frame(width: width * 0.48, height: width * 0.48)
                .offset(x: -width * 0.16, y: -width * 0.14)
            Circle()
                .fill(cloudColor)
                .frame(width: width * 0.36, height: width * 0.36)
                .offset(x: width * 0.2, y: -width * 0.1)
        }
        .frame(width: width, height: width * 0.62, alignment: .bottom)
    }

    @ViewBuilder
    private func precipitation(width w: CGFloat) -> some View {
        switch kind {
        case .snow:
            HStack(spacing: w * 0.12) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle().fill(Color.white).frame(width: w * 0.11, height: w * 0.11)
                }
            }
        case .thunder:
            Path { p in
                p.move(to: CGPoint(x: w * 0.12, y: 0))
                p.addLine(to: CGPoint(x: 0, y: w * 0.16))
                p.addLine(to: CGPoint(x: w * 0.09, y: w * 0.16))
                p.addLine(to: CGPoint(x: w * 0.03, y: w * 0.3))
                p.addLine(to: CGPoint(x: w * 0.18, y: w * 0.11))
                p.addLine(to: CGPoint(x: w * 0.09, y: w * 0.11))
                p.closeSubpath()
            }
            .fill(sunColor)
            .frame(width: w * 0.18, height: w * 0.3)
        default:
            HStack(spacing: w * 0.13) {
                ForEach(0..<3, id: \.self) { _ in
                    Capsule()
                        .fill(dropColor)
                        .frame(width: w * 0.07, height: kind == .drizzle ? w * 0.1 : w * 0.2)
                        .rotationEffect(.degrees(15))
                }
            }
        }
    }
}
