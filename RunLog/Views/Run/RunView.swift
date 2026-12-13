import SwiftUI
import MapKit
import UIKit

struct RunView: View {
    @Environment(RunSession.self) private var session
    @State private var countdown: Int?
    @State private var finishedRun: RunSnapshot?
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)

    var body: some View {
        ZStack {
            if session.state == .idle {
                idleView
            } else {
                ActiveRunView(position: $position) { snapshot in
                    finishedRun = snapshot
                }
            }

            if let countdown {
                CountdownOverlay(value: countdown)
                    .transition(.opacity)
            }
        }
        .toolbar(session.state == .idle && countdown == nil ? .visible : .hidden, for: .tabBar)
        .onAppear { session.prepare() }
        .fullScreenCover(item: $finishedRun) { run in
            RunSummaryView(run: run)
        }
    }

    // MARK: - スタート前の画面

    private var idleView: some View {
        ZStack(alignment: .bottom) {
            Map(position: $position) {
                UserAnnotation()
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .ignoresSafeArea()

            LinearGradient(colors: [.clear, .black.opacity(0.75), .black],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 480)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 22) {
                HStack {
                    Text("RUN")
                        .font(.system(size: 34, weight: .black).width(.expanded))
                    Spacer()
                    GPSBadge(accuracy: session.gpsAccuracy, authorized: session.isAuthorized)
                }
                Spacer()

                if let weather = session.weather {
                    WeatherStrip(weather: weather)
                } else if session.isAuthorized {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("天気を取得中…")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.secondary)
                    }
                    .padding(14)
                    .glassEffect(.regular, in: Capsule())
                }

                startButton

                if session.authorization == .denied || session.authorization == .restricted {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Text("位置情報がオフです。タップして設定で許可してください")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.danger)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    private var startButton: some View {
        Button {
            if session.isAuthorized {
                startCountdown()
            } else {
                session.prepare()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(Theme.accent)
                    .shadow(color: Theme.accent.opacity(0.5), radius: 30)
                Text("START")
                    .font(.system(size: 30, weight: .black).width(.expanded))
                    .foregroundStyle(.black)
            }
            .frame(width: 156, height: 156)
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.impact(weight: .heavy), trigger: countdown)
    }

    private func startCountdown() {
        guard countdown == nil else { return }
        Task { @MainActor in
            for n in [3, 2, 1] {
                withAnimation(.spring(duration: 0.3)) { countdown = n }
                try? await Task.sleep(for: .seconds(1))
            }
            session.start()
            withAnimation(.easeOut(duration: 0.25)) { countdown = nil }
        }
    }
}

// MARK: - 計測中の画面

struct ActiveRunView: View {
    @Environment(RunSession.self) private var session
    @Binding var position: MapCameraPosition
    var onFinish: (RunSnapshot) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Map(position: $position) {
                UserAnnotation()
                ForEach(Array(session.segments.enumerated()), id: \.offset) { _, segment in
                    MapPolyline(coordinates: segment.map(\.coordinate))
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .frame(height: 250)
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 80)
            }
            .overlay(alignment: .topTrailing) {
                GPSBadge(accuracy: session.gpsAccuracy, authorized: true)
                    .padding(.top, 60)
                    .padding(.trailing, 16)
            }
            .ignoresSafeArea(edges: .top)

            TimelineView(.periodic(from: .now, by: 1)) { context in
                metrics(at: context.date)
            }

            Spacer(minLength: 0)
            controls
                .padding(.bottom, 40)
        }
        .background(Color.black)
    }

    private func metrics(at date: Date) -> some View {
        VStack(spacing: 28) {
            if session.state == .paused {
                Text("PAUSED")
                    .font(.caps(13, weight: .black))
                    .tracking(4)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.accent))
                    .phaseAnimator([1.0, 0.4]) { view, phase in
                        view.opacity(phase)
                    } animation: { _ in .easeInOut(duration: 0.8) }
            }

            VStack(spacing: -6) {
                Text(Fmt.km(session.distance))
                    .font(.metric(132))
                    .contentTransition(.numericText())
                    .animation(.snappy, value: session.distance)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("KILOMETERS")
                    .font(.caps(13, weight: .bold))
                    .tracking(4)
                    .foregroundStyle(Theme.accent)
            }

            HStack {
                MetricCell(label: "TIME", value: Fmt.duration(session.elapsed(at: date)))
                divider
                MetricCell(label: "PACE", value: Fmt.pace(session.currentPace))
                divider
                MetricCell(label: "AVG PACE", value: Fmt.pace(session.averagePace(at: date)))
            }
            .padding(.horizontal, 16)

            if let weather = session.weather {
                HStack(spacing: 14) {
                    Label(weather.temperatureText, systemImage: weather.symbolName)
                    Text("湿度 \(weather.humidityText)")
                    Text("WBGT \(weather.wbgtText)")
                        .foregroundStyle(weather.wbgtLevel.color)
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.secondary)
            }
        }
        .padding(.top, 8)
    }

    private var divider: some View {
        Rectangle().fill(Theme.stroke).frame(width: 1, height: 40)
    }

    @ViewBuilder
    private var controls: some View {
        if session.state == .running {
            Button {
                withAnimation(.snappy) { session.pause() }
            } label: {
                Image(systemName: "pause.fill")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 104, height: 104)
                    .background(Circle().fill(.white))
            }
            .buttonStyle(PressableStyle())
            .sensoryFeedback(.impact, trigger: session.state)
        } else {
            HStack(spacing: 48) {
                HoldToFinishButton {
                    if let snapshot = session.finish() {
                        onFinish(snapshot)
                    }
                }
                Button {
                    withAnimation(.snappy) { session.resume() }
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(width: 104, height: 104)
                            .background(Circle().fill(Theme.accent))
                        Text("再開")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                    }
                }
                .buttonStyle(PressableStyle())
            }
        }
    }
}

// MARK: - 部品

/// 長押しで終了するボタン（誤操作防止）
struct HoldToFinishButton: View {
    var action: () -> Void
    @State private var progress: CGFloat = 0
    @State private var finished = false

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(Color.white.opacity(0.1))
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Theme.danger, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "stop.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 104, height: 104)
            .onLongPressGesture(minimumDuration: 1.0, maximumDistance: 60) {
                finished.toggle()
                action()
            } onPressingChanged: { pressing in
                if pressing {
                    withAnimation(.linear(duration: 1.0)) { progress = 1 }
                } else {
                    withAnimation(.easeOut(duration: 0.2)) { progress = 0 }
                }
            }
            .sensoryFeedback(.success, trigger: finished)

            Text("長押しで終了")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.secondary)
        }
    }
}

/// スタート前の 3・2・1（黒い背景に、1 秒ごとに減っていくリング）
struct CountdownOverlay: View {
    let value: Int
    @State private var progress: CGFloat = 1

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: 14)
                .frame(width: 260, height: 260)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 260, height: 260)
            VStack(spacing: 6) {
                Text("\(value)")
                    .font(.system(size: 120, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .contentTransition(.numericText(countsDown: true))
                Text("READY")
                    .font(.caps(12, weight: .bold))
                    .tracking(4)
                    .foregroundStyle(Theme.secondary)
            }
        }
        .onChange(of: value, initial: true) { _, _ in
            var reset = Transaction()
            reset.disablesAnimations = true
            withTransaction(reset) { progress = 1 }
            Task { @MainActor in
                await Task.yield()
                withAnimation(.linear(duration: 1)) { progress = 0 }
            }
        }
    }
}

struct GPSBadge: View {
    let accuracy: Double?
    let authorized: Bool

    private var status: (text: String, color: Color) {
        guard authorized else { return ("GPS オフ", Theme.danger) }
        guard let accuracy else { return ("GPS 検索中", .gray) }
        switch accuracy {
        case ..<10: return ("GPS 良好", .green)
        case ..<25: return ("GPS 普通", .yellow)
        default: return ("GPS 弱い", .orange)
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(status.color)
                .frame(width: 8, height: 8)
            Text(status.text)
                .font(.system(size: 12, weight: .semibold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .glassEffect(.regular, in: Capsule())
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}
