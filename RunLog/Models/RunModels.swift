import Foundation
import CoreLocation
import SwiftData

/// GPS で取得した 1 点
struct RoutePoint: Codable, Hashable {
    var lat: Double
    var lon: Double
    var alt: Double
    var time: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}

/// 画面表示・画像合成に使う「1 回分のラン」の値
struct RunSnapshot: Identifiable, Hashable {
    var id = UUID()
    var startDate: Date
    var endDate: Date
    var distance: Double            // m
    var duration: TimeInterval      // 一時停止を除いた時間（秒）
    var elevationGain: Double       // m
    var splits: [Double]            // 1km ごとのタイム（秒）
    var segments: [[RoutePoint]]    // 一時停止ごとに区切られたルート
    var weather: WeatherSnapshot?

    /// 平均ペース（秒/km）
    var averagePace: Double? {
        distance > 10 ? duration / (distance / 1000) : nil
    }

    /// 平均速度（km/h）
    var averageSpeedKmh: Double {
        duration > 0 ? distance / duration * 3.6 : 0
    }

    var coordinateSegments: [[CLLocationCoordinate2D]] {
        segments.map { $0.map(\.coordinate) }
    }

    var hasRoute: Bool {
        segments.contains { $0.count > 1 }
    }
}

/// ラップ表示の 1 行
struct SplitRow: Identifiable {
    let id: Int
    let label: String   // "1", "2", … 最後の端数は "0.43"
    let pace: Double    // 秒/km
}

extension RunSnapshot {
    /// 1km ごとのラップ + 最後の端数区間
    var splitRows: [SplitRow] {
        var rows = splits.enumerated().map { SplitRow(id: $0.offset, label: "\($0.offset + 1)", pace: $0.element) }
        let restDistance = distance - Double(splits.count) * 1000
        let restTime = duration - splits.reduce(0, +)
        if restDistance > 50, restTime > 0 {
            rows.append(SplitRow(id: rows.count,
                                 label: String(format: "%.2f", restDistance / 1000),
                                 pace: restTime / (restDistance / 1000)))
        }
        return rows
    }
}

/// 保存されるランの記録
@Model
final class RunRecord {
    var startDate: Date
    var endDate: Date
    var distance: Double
    var duration: TimeInterval
    var elevationGain: Double
    var splits: [Double]
    var routeData: Data
    var weatherData: Data?
    var memo: String

    init(snapshot: RunSnapshot) {
        startDate = snapshot.startDate
        endDate = snapshot.endDate
        distance = snapshot.distance
        duration = snapshot.duration
        elevationGain = snapshot.elevationGain
        splits = snapshot.splits
        routeData = (try? JSONEncoder().encode(snapshot.segments)) ?? Data()
        weatherData = snapshot.weather.flatMap { try? JSONEncoder().encode($0) }
        memo = ""
    }

    var segments: [[RoutePoint]] {
        (try? JSONDecoder().decode([[RoutePoint]].self, from: routeData)) ?? []
    }

    var weather: WeatherSnapshot? {
        guard let weatherData else { return nil }
        return try? JSONDecoder().decode(WeatherSnapshot.self, from: weatherData)
    }

    var averagePace: Double? {
        distance > 10 ? duration / (distance / 1000) : nil
    }

    var snapshot: RunSnapshot {
        RunSnapshot(
            startDate: startDate,
            endDate: endDate,
            distance: distance,
            duration: duration,
            elevationGain: elevationGain,
            splits: splits,
            segments: segments,
            weather: weather
        )
    }
}
