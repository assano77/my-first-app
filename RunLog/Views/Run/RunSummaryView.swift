import SwiftUI
import SwiftData

/// ゴール直後の結果画面
struct RunSummaryView: View {
    let run: RunSnapshot
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var saved = false
    @State private var showComposer = false
    @State private var confirmDiscard = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("おつかれさまでした！")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.accent)
                    Text(Fmt.runTitle(run.startDate))
                        .font(.system(size: 30, weight: .black))
                    Text(Fmt.date(run.startDate))
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                }
                .padding(.top, 20)

                if run.hasRoute {
                    RouteMapView(segments: run.coordinateSegments)
                        .frame(height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }

                RunStatsBlock(run: run)

                if let weather = run.weather {
                    WeatherCard(weather: weather)
                }

                if !run.splits.isEmpty {
                    SplitsView(run: run)
                }

                VStack(spacing: 12) {
                    Button {
                        save()
                        showComposer = true
                    } label: {
                        Label("写真に記録を重ねる", systemImage: "camera.fill")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Capsule().fill(Theme.accent))
                    }
                    .buttonStyle(PressableStyle())

                    Button {
                        save()
                        dismiss()
                    } label: {
                        Text(saved ? "閉じる" : "保存して閉じる")
                            .font(.system(size: 17, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Capsule().stroke(Theme.stroke, lineWidth: 1.5))
                    }
                    .buttonStyle(PressableStyle())

                    if !saved {
                        Button("この記録を破棄", role: .destructive) {
                            confirmDiscard = true
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.top, 4)
                    }
                }
                .padding(.top, 8)
            }
            .padding(20)
            .padding(.bottom, 30)
        }
        .background(Color.black)
        .sheet(isPresented: $showComposer) {
            ShareComposerView(run: run)
        }
        .confirmationDialog("この記録を破棄しますか？", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("破棄する", role: .destructive) { dismiss() }
            Button("キャンセル", role: .cancel) { }
        }
        .interactiveDismissDisabled()
    }

    private func save() {
        guard !saved else { return }
        context.insert(RunRecord(snapshot: run))
        try? context.save()
        saved = true
    }
}

/// 距離・時間・ペースなどの数値ブロック
struct RunStatsBlock: View {
    let run: RunSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: -4) {
                Text(Fmt.km(run.distance))
                    .font(.metric(96))
                Text("KILOMETERS")
                    .font(.caps(12, weight: .bold))
                    .tracking(4)
                    .foregroundStyle(Theme.accent)
            }
            Grid(horizontalSpacing: 12, verticalSpacing: 18) {
                GridRow {
                    MetricCell(label: "TIME", value: Fmt.duration(run.duration), size: 28)
                    MetricCell(label: "AVG PACE", value: Fmt.pace(run.averagePace), unit: "/km", size: 28)
                }
                GridRow {
                    MetricCell(label: "SPEED", value: Fmt.speed(run.averageSpeedKmh), unit: "km/h", size: 28)
                    MetricCell(label: "ELEV GAIN", value: String(format: "%.0f", run.elevationGain), unit: "m", size: 28)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CardBackground())
    }
}

/// 1km ごとのラップ
struct SplitsView: View {
    let run: RunSnapshot

    private struct Row: Identifiable {
        let id: Int
        let label: String
        let pace: Double
    }

    private var rows: [Row] {
        var result = run.splits.enumerated().map { Row(id: $0.offset, label: "\($0.offset + 1)", pace: $0.element) }
        let restDistance = run.distance - Double(run.splits.count) * 1000
        let restTime = run.duration - run.splits.reduce(0, +)
        if restDistance > 50, restTime > 0 {
            result.append(Row(id: result.count,
                              label: String(format: "%.2f", restDistance / 1000),
                              pace: restTime / (restDistance / 1000)))
        }
        return result
    }

    var body: some View {
        let items = self.rows
        let slowest = items.map(\.pace).max() ?? 1
        let fastest = items.map(\.pace).min() ?? 0

        VStack(alignment: .leading, spacing: 12) {
            SectionLabel("SPLITS")
            ForEach(items) { row in
                HStack(spacing: 12) {
                    Text(row.label)
                        .font(.system(size: 13, weight: .bold))
                        .monospacedDigit()
                        .frame(width: 40, alignment: .leading)
                        .foregroundStyle(Theme.secondary)
                    Text(Fmt.pace(row.pace))
                        .font(.metric(20, weight: .bold))
                        .frame(width: 60, alignment: .leading)
                    GeometryReader { geo in
                        // 速いほど長いバー
                        let ratio = slowest > 0 ? max(0.15, min(1, (slowest * 1.15 - row.pace) / (slowest * 1.15 - fastest + 0.001))) : 0.5
                        Capsule()
                            .fill(row.pace == fastest ? Theme.accent : Color.white.opacity(0.25))
                            .frame(width: geo.size.width * ratio, height: 8)
                            .frame(maxHeight: .infinity)
                    }
                    .frame(height: 20)
                }
            }
        }
        .padding(18)
        .background(CardBackground())
    }
}
