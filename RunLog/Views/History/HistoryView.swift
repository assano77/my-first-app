import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct HistoryView: View {
    @Query(sort: \RunRecord.startDate, order: .reverse) private var runs: [RunRecord]
    @Environment(\.modelContext) private var context

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if !runs.isEmpty {
                        SummaryHeader(runs: runs)
                        RunTrendChart(runs: runs)
                    }
                    ForEach(runs) { run in
                        NavigationLink(value: run) {
                            RunRow(run: run)
                        }
                        .buttonStyle(PressableStyle())
                        .contextMenu {
                            Button("削除", systemImage: "trash", role: .destructive) {
                                context.delete(run)
                                try? context.save()
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.black)
            .navigationTitle("記録")
            .navigationDestination(for: RunRecord.self) { run in
                RunDetailView(run: run)
            }
            .toolbar {
                if !runs.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        ShareLink(item: CSVExport(runs: runs),
                                  preview: SharePreview("Paceprint.csv")) {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                }
            }
            .overlay {
                if runs.isEmpty {
                    ContentUnavailableView("まだ記録がありません",
                                           systemImage: "figure.run",
                                           description: Text("「ラン」タブからスタートしましょう"))
                }
            }
        }
    }
}

/// 今月と累計のまとめ
struct SummaryHeader: View {
    let runs: [RunRecord]

    private var monthRuns: [RunRecord] {
        let cal = Calendar.current
        return runs.filter { cal.isDate($0.startDate, equalTo: Date(), toGranularity: .month) }
    }

    var body: some View {
        let month = monthRuns
        let monthDistance = month.reduce(0) { $0 + $1.distance }
        let monthTime = month.reduce(0) { $0 + $1.duration }
        let totalDistance = runs.reduce(0) { $0 + $1.distance }

        VStack(alignment: .leading, spacing: 14) {
            SectionLabel("THIS MONTH")
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(String(format: "%.1f", monthDistance / 1000))
                    .font(.metric(72))
                Text("km")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
            HStack {
                MetricCell(label: "RUNS", value: "\(month.count)", size: 24)
                MetricCell(label: "TIME", value: Fmt.duration(monthTime), size: 24)
                MetricCell(label: "TOTAL", value: String(format: "%.0f", totalDistance / 1000), unit: "km", size: 24)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [Theme.accent.opacity(0.18), Theme.card],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Theme.stroke))
        )
    }
}

struct RunRow: View {
    let run: RunRecord

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.05))
                GlowingRoute(segments: run.segments.map { $0.map(\.coordinate) }, lineWidth: 2.5)
                    .padding(10)
            }
            .frame(width: 72, height: 72)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(Fmt.runTitle(run.startDate))
                        .font(.system(size: 13, weight: .bold))
                    Spacer()
                    if let weather = run.weather {
                        Label(weather.temperatureText, systemImage: weather.symbolName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(Fmt.km(run.distance))
                        .font(.metric(32))
                    Text("km")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.secondary)
                }
                HStack(spacing: 12) {
                    Text(Fmt.duration(run.duration))
                    Text("\(Fmt.pace(run.averagePace))/km")
                    Spacer()
                    Text(Fmt.shortDate(run.startDate))
                        .foregroundStyle(Theme.tertiary)
                }
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
            }
        }
        .padding(12)
        .background(CardBackground())
        .contentShape(Rectangle())
        .foregroundStyle(.white)
    }
}

/// CSV 書き出し（バックアップ・Excel 用）
struct CSVExport: Transferable {
    let text: String

    init(runs: [RunRecord]) {
        var lines = ["開始日時,距離(km),時間,平均ペース(/km),獲得標高(m),天気,気温(℃),体感(℃),湿度(%),気圧(hPa),風向,風速(m/s),WBGT,メモ"]
        for run in runs {
            let w = run.weather
            let memo = run.memo.replacingOccurrences(of: "\"", with: "\"\"")
            let cols: [String] = [
                Fmt.date(run.startDate),
                Fmt.km(run.distance),
                Fmt.duration(run.duration),
                Fmt.pace(run.averagePace).replacingOccurrences(of: "\"", with: "\"\""),
                String(format: "%.0f", run.elevationGain),
                w?.conditionText ?? "",
                w.map { String(format: "%.1f", $0.temperature) } ?? "",
                w.map { String(format: "%.1f", $0.apparentTemperature) } ?? "",
                w.map { String(format: "%.0f", $0.humidity) } ?? "",
                w.map { String(format: "%.0f", $0.pressure) } ?? "",
                w?.windDirectionText ?? "",
                w.map { String(format: "%.1f", $0.windSpeed) } ?? "",
                w.map { String(format: "%.1f", $0.wbgt) } ?? "",
                memo,
            ]
            lines.append(cols.map { "\"\($0)\"" }.joined(separator: ","))
        }
        // Excel で文字化けしないよう BOM を付ける
        text = "\u{FEFF}" + lines.joined(separator: "\n")
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { export in
            Data(export.text.utf8)
        }
        .suggestedFileName("Paceprint.csv")
    }
}
