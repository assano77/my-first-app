import SwiftUI
import Charts

// MARK: - 1 回のランの「1km ごとのペース」グラフ

struct SplitPaceChart: View {
    let run: RunSnapshot

    private struct Point: Identifiable {
        let id: Int
        let km: Double      // 区間の終わりの距離（km）
        let pace: Double    // 秒/km
    }

    private var points: [Point] {
        var distance = 0.0
        var result: [Point] = []
        for (i, row) in run.splitRows.enumerated() {
            // 最後の端数区間は、その距離ぶんだけ進める
            if i < run.splits.count {
                distance += 1
            } else {
                distance += max(0, run.distance / 1000 - Double(run.splits.count))
            }
            result.append(Point(id: i, km: distance, pace: row.pace))
        }
        return result
    }

    var body: some View {
        let points = self.points
        let fastest = points.map(\.pace).min()
        let average = run.averagePace

        Chart {
            ForEach(points) { point in
                AreaMark(x: .value("距離", point.km), y: .value("ペース", point.pace))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(
                        LinearGradient(colors: [Theme.accent.opacity(0.35), Theme.accent.opacity(0.0)],
                                       startPoint: .top, endPoint: .bottom)
                    )
                LineMark(x: .value("距離", point.km), y: .value("ペース", point.pace))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                PointMark(x: .value("距離", point.km), y: .value("ペース", point.pace))
                    .foregroundStyle(point.pace == fastest ? Theme.accent : Color.white)
                    .symbolSize(point.pace == fastest ? 80 : 30)
            }
            if let average {
                RuleMark(y: .value("平均", average))
                    .foregroundStyle(Color.white.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .annotation(position: .top, alignment: .trailing) {
                        Text("平均 \(Fmt.pace(average))")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                    }
            }
        }
        // 速いほど上に来るように、縦軸を逆にする
        .chartYScale(domain: .automatic(includesZero: false, reversed: true))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Theme.stroke)
                AxisValueLabel {
                    if let pace = value.as(Double.self) {
                        Text(Fmt.pace(pace))
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 6)) { value in
                AxisGridLine().foregroundStyle(Theme.stroke)
                AxisValueLabel {
                    if let km = value.as(Double.self) {
                        Text("\(km, specifier: "%.0f")km")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }
        }
        .frame(height: 170)
    }
}

// MARK: - 記録タブの「推移」グラフ

struct RunTrendChart: View {
    let runs: [RunRecord]

    enum Metric: String, CaseIterable, Identifiable {
        case pace, distance
        var id: String { rawValue }
        var title: String { self == .pace ? "ペース" : "距離" }
    }

    @State private var metric: Metric = .pace

    private struct Item: Identifiable {
        let id: Int
        let date: Date
        let km: Double
        let pace: Double
    }

    /// 新しい 20 回分（短すぎる記録は除く）を古い順に並べる
    private var items: [Item] {
        let recent = runs
            .filter { $0.distance >= 500 && $0.duration > 0 }
            .sorted { $0.startDate > $1.startDate }
            .prefix(20)
            .reversed()
        return recent.enumerated().map { index, run in
            Item(id: index, date: run.startDate, km: run.distance / 1000,
                 pace: run.duration / (run.distance / 1000))
        }
    }

    var body: some View {
        let items = self.items

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionLabel("TREND")
                Spacer()
                Picker("表示", selection: $metric) {
                    ForEach(Metric.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 150)
            }

            if items.count < 2 {
                Text("2 回以上走ると、ここにグラフが出ます")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if metric == .pace {
                paceChart(items)
            } else {
                distanceChart(items)
            }

            Text("最近 \(items.count) 回のラン（0.5km 未満は除く）")
                .font(.system(size: 11))
                .foregroundStyle(Theme.tertiary)
        }
        .padding(18)
        .background(CardBackground())
    }

    private func paceChart(_ items: [Item]) -> some View {
        Chart(items) { item in
            LineMark(x: .value("日付", item.date), y: .value("ペース", item.pace))
                .interpolationMethod(.monotone)
                .foregroundStyle(Theme.accent)
                .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
            PointMark(x: .value("日付", item.date), y: .value("ペース", item.pace))
                .foregroundStyle(Theme.accent)
                .symbolSize(30)
        }
        .chartYScale(domain: .automatic(includesZero: false, reversed: true))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Theme.stroke)
                AxisValueLabel {
                    if let pace = value.as(Double.self) {
                        Text(Fmt.pace(pace))
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }
        }
        .chartXAxis { dateAxis }
        .frame(height: 170)
    }

    private func distanceChart(_ items: [Item]) -> some View {
        Chart(items) { item in
            BarMark(x: .value("日付", item.date, unit: .day), y: .value("距離", item.km))
                .foregroundStyle(Theme.accent)
                .cornerRadius(4)
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Theme.stroke)
                AxisValueLabel {
                    if let km = value.as(Double.self) {
                        Text("\(km, specifier: "%.0f")km")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }
        }
        .chartXAxis { dateAxis }
        .frame(height: 170)
    }

    private var dateAxis: some AxisContent {
        AxisMarks(values: .automatic(desiredCount: 4)) { _ in
            AxisGridLine().foregroundStyle(Theme.stroke)
            AxisValueLabel(format: .dateTime.month(.defaultDigits).day())
                .foregroundStyle(Theme.secondary)
        }
    }
}
