import SwiftUI
import SwiftData

struct RunDetailView: View {
    @Bindable var run: RunRecord
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var showComposer = false
    @State private var confirmDelete = false

    var body: some View {
        let snapshot = run.snapshot

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Fmt.runTitle(run.startDate))
                        .font(.system(size: 28, weight: .black))
                    Text(Fmt.date(run.startDate))
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                }

                if snapshot.hasRoute {
                    RouteMapView(segments: snapshot.coordinateSegments)
                        .frame(height: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }

                RunStatsBlock(run: snapshot)

                if let weather = snapshot.weather {
                    WeatherCard(weather: weather)
                }

                if !snapshot.splits.isEmpty {
                    SplitsView(run: snapshot)
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("MEMO")
                    TextField("コース、体調、シューズなど", text: $run.memo, axis: .vertical)
                        .lineLimit(2...6)
                        .font(.system(size: 15))
                }
                .padding(18)
                .background(CardBackground())

                Button {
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
            }
            .padding(16)
            .padding(.bottom, 24)
        }
        .background(Color.black)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Image(systemName: "trash")
                }
            }
        }
        .confirmationDialog("この記録を削除しますか？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("削除する", role: .destructive) {
                // 画面を閉じてから削除する（削除済みデータの表示を避ける）
                let target = run
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(500))
                    context.delete(target)
                    try? context.save()
                }
            }
            Button("キャンセル", role: .cancel) { }
        }
        .sheet(isPresented: $showComposer) {
            ShareComposerView(run: snapshot)
        }
    }
}
