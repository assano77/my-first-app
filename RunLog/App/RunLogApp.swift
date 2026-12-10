import SwiftUI
import SwiftData

@main
struct RunLogApp: App {
    @State private var session = RunSession()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
        .modelContainer(for: RunRecord.self)
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            Tab("ラン", systemImage: "figure.run") {
                RunView()
            }
            Tab("記録", systemImage: "chart.bar.xaxis") {
                HistoryView()
            }
        }
    }
}
