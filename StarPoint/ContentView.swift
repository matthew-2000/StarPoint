import SwiftUI

struct ContentView: View {
    @State private var library = LibraryModel()
    @State private var selectedTab = 0
    @State private var sheet: AppSheet?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                DashboardView(library: library, onNewMatch: { sheet = .match(nil) }, onOwner: { sheet = .player(nil) })
                    .toolbar { settingsButton }
            }.tabItem { Label("Home", systemImage: "house") }.tag(0)
            NavigationStack {
                MatchArchiveView(library: library)
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { sheet = .match(nil) } label: { Image(systemName: "plus") }.accessibilityLabel(sp("Add match", "Aggiungi partita")) } }
            }.tabItem { Label(sp("Matches", "Partite"), systemImage: "tennisball") }.tag(1)
            NavigationStack {
                PlayerDirectoryView(library: library)
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { sheet = .player(nil) } label: { Image(systemName: "person.badge.plus") }.accessibilityLabel(sp("Add player", "Aggiungi giocatore")) } }
            }.tabItem { Label(sp("Players", "Giocatori"), systemImage: "person.2") }.tag(2)
            NavigationStack { AnalyticsView(library: library).toolbar { settingsButton } }
                .tabItem { Label(sp("Statistics", "Statistiche"), systemImage: "chart.xyaxis.line") }.tag(3)
        }
        .tint(Theme.accent)
        .sheet(item: $sheet) { item in
            NavigationStack {
                switch item {
                case .match(let match): MatchEditorView(library: library, existing: match)
                case .player(let player): PlayerEditorView(library: library, existing: player)
                case .settings: LibrarySettingsView(library: library)
                }
            }.tint(Theme.accent)
        }
        .alert(sp("Storage needs attention", "Controlla i dati locali"), isPresented: Binding(get: { library.error != nil }, set: { if !$0 { library.dismissError() } })) {
            Button("OK") { library.dismissError() }
        } message: { Text(library.error ?? "") }
        .alert(sp("Apple Watch", "Apple Watch"), isPresented: Binding(get: { library.notice != nil }, set: { if !$0 { library.notice = nil } })) {
            Button("OK") { library.notice = nil }
        } message: { Text(library.notice ?? "") }
        .onChange(of: scenePhase) { _, value in
            if value == .active {
                library.reload()
                LiveMatchPresenter.shared.refresh()
            }
        }
    }

    private var settingsButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button { sheet = .settings } label: { Image(systemName: "slider.horizontal.3") }
                .accessibilityLabel(sp("Settings and backup", "Impostazioni e backup"))
        }
    }
}

enum AppSheet: Identifiable {
    case match(CompletedMatch?), player(Player?), settings
    var id: String {
        switch self {
        case .match(let match): "match-\(match?.id.uuidString ?? "new")"
        case .player(let player): "player-\(player?.id.uuidString ?? "new")"
        case .settings: "settings"
        }
    }
}
