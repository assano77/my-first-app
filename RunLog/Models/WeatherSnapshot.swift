import Foundation
import SwiftUI

/// ラン開始時の天気
struct WeatherSnapshot: Codable, Hashable {
    var temperature: Double          // 気温 ℃
    var apparentTemperature: Double  // 体感温度 ℃
    var humidity: Double             // 湿度 %
    var pressure: Double             // 気圧（現地気圧）hPa
    var windSpeed: Double            // 風速 m/s
    var windDirection: Double        // 風向（吹いてくる方向）度
    var solarRadiation: Double       // 日射量 W/m²
    var weatherCode: Int             // WMO 天気コード
    var isDay: Bool
    var fetchedAt: Date

    // MARK: - WBGT（暑さ指数）

    /// 気温・湿度・日射量・風速から推定した WBGT（℃）。
    /// 環境省の熱中症予防情報サイトで使われている推定式（小野ら, 2014）を使用。
    var wbgt: Double {
        let ta = temperature
        let rh = humidity
        let sr = solarRadiation / 1000   // kW/m²
        let ws = windSpeed
        return 0.735 * ta + 0.0374 * rh + 0.00292 * ta * rh
            + 7.619 * sr - 4.557 * sr * sr - 0.0572 * ws - 4.064
    }

    var wbgtLevel: WBGTLevel { WBGTLevel(wbgt: wbgt) }

    // MARK: - 表示用

    var conditionText: String {
        switch weatherCode {
        case 0: return "快晴"
        case 1: return "晴れ"
        case 2: return "晴れ時々曇り"
        case 3: return "曇り"
        case 45, 48: return "霧"
        case 51, 53, 55: return "霧雨"
        case 56, 57: return "着氷性の霧雨"
        case 61: return "小雨"
        case 63: return "雨"
        case 65: return "強い雨"
        case 66, 67: return "着氷性の雨"
        case 71: return "小雪"
        case 73: return "雪"
        case 75: return "大雪"
        case 77: return "霧雪"
        case 80: return "にわか雨"
        case 81: return "強いにわか雨"
        case 82: return "激しいにわか雨"
        case 85, 86: return "にわか雪"
        case 95: return "雷雨"
        case 96, 99: return "雷雨（ひょう）"
        default: return "—"
        }
    }

    var symbolName: String {
        switch weatherCode {
        case 0, 1: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55: return "cloud.drizzle.fill"
        case 56, 57, 66, 67: return "cloud.sleet.fill"
        case 61, 63: return "cloud.rain.fill"
        case 65, 82: return "cloud.heavyrain.fill"
        case 71, 73, 75, 85, 86: return "cloud.snow.fill"
        case 77: return "snowflake"
        case 80, 81: return isDay ? "cloud.sun.rain.fill" : "cloud.moon.rain.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    /// 16 方位（例: 北北東）
    var windDirectionText: String {
        let names = ["北", "北北東", "北東", "東北東", "東", "東南東", "南東", "南南東",
                     "南", "南南西", "南西", "西南西", "西", "西北西", "北西", "北北西"]
        let index = Int((windDirection / 22.5).rounded()) % 16
        return names[(index + 16) % 16]
    }

    var temperatureText: String { String(format: "%.0f℃", temperature) }
    var humidityText: String { String(format: "%.0f%%", humidity) }
    var windText: String { String(format: "%@ %.1fm/s", windDirectionText, windSpeed) }
    var pressureText: String { String(format: "%.0fhPa", pressure) }
    var wbgtText: String { String(format: "%.1f", wbgt) }
}

/// 暑さ指数の危険度（日本スポーツ協会の指針に準拠）
enum WBGTLevel {
    case safe, caution, warning, severe, danger

    init(wbgt: Double) {
        switch wbgt {
        case ..<21: self = .safe
        case ..<25: self = .caution
        case ..<28: self = .warning
        case ..<31: self = .severe
        default: self = .danger
        }
    }

    var label: String {
        switch self {
        case .safe: return "ほぼ安全"
        case .caution: return "注意"
        case .warning: return "警戒"
        case .severe: return "厳重警戒"
        case .danger: return "運動は原則中止"
        }
    }

    var color: Color {
        switch self {
        case .safe: return Color(red: 0.25, green: 0.62, blue: 1.0)
        case .caution: return Color(red: 0.35, green: 0.85, blue: 0.85)
        case .warning: return Color(red: 1.0, green: 0.85, blue: 0.2)
        case .severe: return Color(red: 1.0, green: 0.55, blue: 0.15)
        case .danger: return Color(red: 1.0, green: 0.25, blue: 0.25)
        }
    }
}
