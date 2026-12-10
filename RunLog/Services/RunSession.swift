import Foundation
import CoreLocation
import Observation

/// GPS 計測・タイマー・天気取得をまとめて管理する
@Observable
final class RunSession: NSObject, CLLocationManagerDelegate {
    enum State { case idle, running, paused }

    // MARK: - 画面に出す値

    private(set) var state: State = .idle
    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    private(set) var currentLocation: CLLocation?
    private(set) var distance: Double = 0
    private(set) var segments: [[RoutePoint]] = []
    private(set) var splits: [Double] = []
    private(set) var elevationGain: Double = 0
    /// 直近 30 秒のペース（秒/km）
    private(set) var currentPace: Double?
    private(set) var startDate: Date?
    private(set) var weather: WeatherSnapshot?
    private(set) var isLoadingWeather = false

    // タイマー用（一時停止を除いた経過時間）
    private var accumulated: TimeInterval = 0
    private var resumedAt: Date?

    // MARK: - 内部状態

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var lastAccepted: CLLocation?
    @ObservationIgnored private var recent: [(time: Date, distance: Double)] = []
    @ObservationIgnored private var lastSplitElapsed: TimeInterval = 0
    @ObservationIgnored private var altitudeBase: Double?

    override init() {
        super.init()
        manager.delegate = self
        manager.activityType = .fitness
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        authorization = manager.authorizationStatus
    }

    var isAuthorized: Bool {
        authorization == .authorizedWhenInUse || authorization == .authorizedAlways
    }

    /// GPS の受信状態（水平精度 m）
    var gpsAccuracy: Double? {
        guard let loc = currentLocation, loc.horizontalAccuracy >= 0 else { return nil }
        return loc.horizontalAccuracy
    }

    /// 一時停止を除いた経過時間
    func elapsed(at date: Date = Date()) -> TimeInterval {
        accumulated + (resumedAt.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }

    /// 平均ペース（秒/km）
    func averagePace(at date: Date = Date()) -> Double? {
        guard distance > 20 else { return nil }
        return elapsed(at: date) / (distance / 1000)
    }

    // MARK: - 操作

    /// 画面表示時に呼ぶ：許可をもらい、現在地と天気の取得を始める
    func prepare() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
        default:
            break
        }
    }

    func start() {
        guard state == .idle else { return }
        resetValues()
        let now = Date()
        startDate = now
        resumedAt = now
        segments = [[]]
        state = .running

        // 画面ロック中・バックグラウンドでも計測を続ける
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()

        // 天気が古ければ取り直す
        if let loc = currentLocation,
           weather == nil || Date().timeIntervalSince(weather!.fetchedAt) > 15 * 60 {
            loadWeather(at: loc.coordinate)
        }
    }

    func pause() {
        guard state == .running else { return }
        accumulated = elapsed()
        resumedAt = nil
        state = .paused
        lastAccepted = nil
        recent.removeAll()
        currentPace = nil
    }

    func resume() {
        guard state == .paused else { return }
        resumedAt = Date()
        segments.append([])
        state = .running
    }

    /// 終了して結果を返す（保存は呼び出し側で行う）
    func finish() -> RunSnapshot? {
        guard state != .idle, let startDate else { return nil }
        let duration = elapsed()
        let snapshot = RunSnapshot(
            startDate: startDate,
            endDate: Date(),
            distance: distance,
            duration: duration,
            elevationGain: elevationGain,
            splits: splits,
            segments: segments.filter { !$0.isEmpty },
            weather: weather
        )
        manager.allowsBackgroundLocationUpdates = false
        state = .idle
        resetValues()
        return snapshot
    }

    private func resetValues() {
        distance = 0
        segments = []
        splits = []
        elevationGain = 0
        currentPace = nil
        startDate = nil
        accumulated = 0
        resumedAt = nil
        lastAccepted = nil
        recent.removeAll()
        lastSplitElapsed = 0
        altitudeBase = nil
    }

    private func loadWeather(at coordinate: CLLocationCoordinate2D) {
        guard !isLoadingWeather else { return }
        isLoadingWeather = true
        Task { @MainActor in
            defer { self.isLoadingWeather = false }
            if let w = try? await WeatherService.fetch(at: coordinate) {
                self.weather = w
            }
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        if isAuthorized {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // 一時的な測位失敗は無視して次の更新を待つ
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for location in locations {
            process(location)
        }
    }

    private func process(_ location: CLLocation) {
        currentLocation = location

        // 天気がまだなら取得
        if weather == nil, location.horizontalAccuracy >= 0, location.horizontalAccuracy < 3000 {
            loadWeather(at: location.coordinate)
        }

        guard state == .running else { return }

        // 精度の悪い点・古い点は捨てる
        guard location.horizontalAccuracy >= 0,
              location.horizontalAccuracy <= 25,
              abs(location.timestamp.timeIntervalSinceNow) < 10 else { return }

        if let last = lastAccepted {
            let d = location.distance(from: last)
            let dt = location.timestamp.timeIntervalSince(last.timestamp)
            guard dt > 0 else { return }
            // 止まっているときの GPS の揺れは無視（動いた分は次の点でまとめて加算される）
            if d < 3 { return }
            // 43km/h を超える移動は GPS の飛びとみなして捨てる
            if d / dt > 12 { return }
            distance += d
            updateElevation(with: location)
        } else {
            altitudeBase = location.verticalAccuracy >= 0 ? location.altitude : nil
        }

        lastAccepted = location
        let point = RoutePoint(lat: location.coordinate.latitude,
                               lon: location.coordinate.longitude,
                               alt: location.altitude,
                               time: location.timestamp)
        if segments.isEmpty { segments = [[]] }
        segments[segments.count - 1].append(point)

        updateCurrentPace(at: location.timestamp)
        updateSplits(at: location.timestamp)
    }

    private func updateElevation(with location: CLLocation) {
        guard location.verticalAccuracy >= 0, location.verticalAccuracy < 20 else { return }
        guard let base = altitudeBase else {
            altitudeBase = location.altitude
            return
        }
        // 3m 以上の変化だけを拾ってノイズを抑える
        let diff = location.altitude - base
        if diff > 3 {
            elevationGain += diff
            altitudeBase = location.altitude
        } else if diff < -3 {
            altitudeBase = location.altitude
        }
    }

    private func updateCurrentPace(at time: Date) {
        recent.append((time, distance))
        recent.removeAll { time.timeIntervalSince($0.time) > 30 }
        guard let first = recent.first, let last = recent.last else { return }
        let dd = last.distance - first.distance
        let dt = last.time.timeIntervalSince(first.time)
        currentPace = (dd > 5 && dt >= 5) ? dt / (dd / 1000) : nil
    }

    private func updateSplits(at time: Date) {
        let completedKm = Int(distance / 1000)
        while splits.count < completedKm {
            let now = elapsed(at: time)
            splits.append(now - lastSplitElapsed)
            lastSplitElapsed = now
        }
    }
}
