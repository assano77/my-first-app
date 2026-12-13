import SwiftUI

/// ラン画面の上に出すコンパクトな天気表示
struct WeatherStrip: View {
    let weather: WeatherSnapshot

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: weather.symbolName)
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 30))
                VStack(alignment: .leading, spacing: 0) {
                    Text(weather.temperatureText)
                        .font(.metric(34, weight: .bold))
                    Text("\(weather.conditionText)・体感 \(String(format: "%.0f℃", weather.apparentTemperature))")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                }
                Spacer()
                WBGTBadge(weather: weather)
            }
            HStack(spacing: 0) {
                miniItem("wind", weather.windText, rotation: weather.windDirection + 180)
                miniItem("humidity.fill", weather.humidityText)
                miniItem("gauge.with.dots.needle.33percent", weather.pressureText)
            }
            WeatherCredit()
        }
        .padding(16)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func miniItem(_ symbol: String, _ text: String, rotation: Double? = nil) -> some View {
        HStack(spacing: 5) {
            if let rotation {
                Image(systemName: "location.north.fill")
                    .font(.system(size: 10))
                    .rotationEffect(.degrees(rotation))
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 11))
            }
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
        }
        .foregroundStyle(.white.opacity(0.85))
        .frame(maxWidth: .infinity)
    }
}

/// 暑さ指数のバッジ
struct WBGTBadge: View {
    let weather: WeatherSnapshot

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text("WBGT")
                .font(.caps(9, weight: .bold))
                .foregroundStyle(Theme.secondary)
            Text(weather.wbgtText)
                .font(.metric(26, weight: .bold))
                .foregroundStyle(weather.wbgtLevel.color)
            Text(weather.wbgtLevel.label)
                .font(.system(size: 10, weight: .bold))
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(weather.wbgtLevel.color.opacity(0.2)))
                .foregroundStyle(weather.wbgtLevel.color)
        }
    }
}

/// 記録詳細で使う、すべての天気項目を並べたカード
struct WeatherCard: View {
    let weather: WeatherSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SectionLabel("WEATHER")
                Spacer()
                Text("ラン開始時")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
            }
            HStack(spacing: 14) {
                Image(systemName: weather.symbolName)
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 40))
                VStack(alignment: .leading, spacing: 2) {
                    Text(weather.temperatureText)
                        .font(.metric(44, weight: .bold))
                    Text("\(weather.conditionText)・体感 \(String(format: "%.0f℃", weather.apparentTemperature))")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                }
                Spacer()
                WBGTBadge(weather: weather)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                cell("湿度", weather.humidityText, symbol: "humidity.fill")
                windCell
                cell("気圧", weather.pressureText, symbol: "gauge.with.dots.needle.33percent")
            }
            WeatherCredit()
        }
        .padding(18)
        .background(CardBackground())
    }

    private func cell(_ title: String, _ value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.secondary)
            Text(value)
                .font(.system(size: 17, weight: .bold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var windCell: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "location.north.fill")
                    .rotationEffect(.degrees(weather.windDirection + 180))
                Text("風")
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.secondary)
            Text(String(format: "%.1fm/s", weather.windSpeed))
                .font(.system(size: 17, weight: .bold))
                .monospacedDigit()
            Text("\(weather.windDirectionText)の風")
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 天気データの出典（Open-Meteo の利用条件 CC BY 4.0 による表示）
struct WeatherCredit: View {
    var body: some View {
        Link("天気データ：Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!)
            .font(.system(size: 10))
            .foregroundStyle(Theme.tertiary)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caps(11, weight: .bold))
            .tracking(2)
            .foregroundStyle(Theme.secondary)
    }
}

struct CardBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Theme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
    }
}

/// 数値 + ラベルの組み合わせ
struct MetricCell: View {
    let label: String
    let value: String
    var unit: String? = nil
    var size: CGFloat = 34

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.metric(size, weight: .heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit {
                    Text(unit)
                        .font(.system(size: size * 0.36, weight: .bold))
                        .foregroundStyle(Theme.secondary)
                }
            }
            Text(label)
                .font(.caps(10, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
