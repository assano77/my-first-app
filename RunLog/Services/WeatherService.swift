import Foundation
import CoreLocation

/// Open-Meteo（無料・APIキー不要）から現在の天気を取得する
enum WeatherService {
    private struct Response: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double
            let apparent_temperature: Double
            let relative_humidity_2m: Double
            let surface_pressure: Double
            let wind_speed_10m: Double
            let wind_direction_10m: Double
            let shortwave_radiation: Double?
            let weather_code: Int
            let is_day: Int
        }
        let current: Current
    }

    static func fetch(at coordinate: CLLocationCoordinate2D) async throws -> WeatherSnapshot {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", coordinate.longitude)),
            URLQueryItem(name: "current", value: [
                "temperature_2m", "apparent_temperature", "relative_humidity_2m",
                "surface_pressure", "wind_speed_10m", "wind_direction_10m",
                "shortwave_radiation", "weather_code", "is_day",
            ].joined(separator: ",")),
            URLQueryItem(name: "wind_speed_unit", value: "ms"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]

        let (data, response) = try await URLSession.shared.data(from: components.url!)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        let c = try JSONDecoder().decode(Response.self, from: data).current
        return WeatherSnapshot(
            temperature: c.temperature_2m,
            apparentTemperature: c.apparent_temperature,
            humidity: c.relative_humidity_2m,
            pressure: c.surface_pressure,
            windSpeed: c.wind_speed_10m,
            windDirection: c.wind_direction_10m,
            solarRadiation: c.shortwave_radiation ?? 0,
            weatherCode: c.weather_code,
            isDay: c.is_day == 1,
            fetchedAt: Date()
        )
    }
}
