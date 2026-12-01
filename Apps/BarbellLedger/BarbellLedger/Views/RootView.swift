import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var selection = 0
    @State private var showTrainingBrief = false
    @State private var autoGenerateTrainingBrief = false
    @State private var trainingBriefRequestID = UUID()

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack { DashboardView() }
                .tabItem { Label("Log", systemImage: "square.and.pencil") }
                .tag(0)
            NavigationStack { RoutineListView() }
                .tabItem { Label("Routines", systemImage: "list.bullet.clipboard") }
                .tag(1)
            NavigationStack { AnalyticsView(showTrainingBrief: $showTrainingBrief, autoGenerateTrainingBrief: $autoGenerateTrainingBrief, trainingBriefRequestID: $trainingBriefRequestID) }
                .tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(2)
            NavigationStack { ExerciseListView() }
                .tabItem { Label("Exercises", systemImage: "dumbbell.fill") }
                .tag(3)
            NavigationStack { SettingsView() }
                .tabItem { Label("More", systemImage: "ellipsis.circle") }
                .tag(4)
        }
        .tint(Color("AccentColor"))
        .task { DataController.seedExerciseCatalogIfNeeded(context: modelContext) }
        .onOpenURL { url in
            guard url.scheme == "barbellledger", url.host == "training-brief" else { return }
            selection = 2
            let shouldGenerate = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.contains { $0.name == "generate" && $0.value == "1" } == true
            if shouldGenerate { trainingBriefRequestID = UUID() }
            autoGenerateTrainingBrief = shouldGenerate
            showTrainingBrief = true
        }
    }
}
