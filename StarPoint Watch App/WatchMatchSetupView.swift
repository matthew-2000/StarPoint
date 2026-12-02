import SwiftUI

struct WatchMatchSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = LocalMatchStore.shared.loadMatchSettings()
    @State private var errorMessage: String?
    @State private var selectedIDs: [UUID?] = [nil, nil, nil, nil]
    private let players = LocalMatchStore.shared.loadPlayers().filter { !$0.isArchived }
    let onStart: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.text("Players", "Giocatori")) {
                    ForEach(0..<4, id: \.self) { index in
                        Picker(slotTitle(index), selection: $selectedIDs[index]) {
                            Text(L10n.text("Unknown", "Sconosciuto")).tag(UUID?.none)
                            ForEach(players.filter { $0.id == selectedIDs[index] || !selectedIDs.contains($0.id) }) { player in
                                Text(player.displayName).tag(Optional(player.id))
                            }
                        }
                    }
                }
                Section(L10n.text("Rules", "Regole")) {
                    Picker(L10n.text("Scoring", "Punteggio"), selection: $settings.scoringMode) {
                        ForEach(ScoringMode.allCases, id: \.self) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    Picker(L10n.text("Sets to win", "Set per vincere"), selection: $settings.rules.setsToWin) {
                        Text("1").tag(1)
                        Text("2").tag(2)
                        Text("3").tag(3)
                    }
                    Picker(L10n.text("Games per set", "Game per set"), selection: $settings.rules.gamesPerSet) {
                        Text("4").tag(4)
                        Text("6").tag(6)
                    }
                }
                Button(L10n.text("Start match", "Inizia partita")) { start() }
                    .buttonStyle(WatchPrimaryButtonStyle())
                    .listRowBackground(Color.clear)
            }
            .navigationTitle(L10n.text("New match", "Nuova partita"))
            .alert(L10n.text("Save failed", "Salvataggio non riuscito"), isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil; LocalMatchStore.shared.clearError() } })) {
                Button("OK", role: .cancel) { errorMessage = nil; LocalMatchStore.shared.clearError() }
            } message: { Text(errorMessage ?? "") }
            .onAppear {
                if settings.participants.count == 4 {
                    selectedIDs = settings.participants.map { participant in
                        players.contains(where: { $0.id == participant.playerID }) ? participant.playerID : nil
                    }
                }
                // You enter the points: with no saved line-up you start in Team A, the left button.
                if selectedIDs.allSatisfy({ $0 == nil }), let owner = players.first(where: \.isOwner) {
                    selectedIDs[0] = owner.id
                }
            }
        }
    }

    private func slotTitle(_ index: Int) -> String {
        L10n.text("Team ", "Squadra ") + (index < 2 ? "A" : "B") + " · " + L10n.text("Player ", "Giocatore ") + "\(index % 2 + 1)"
    }

    private func start() {
        settings.rules.tieBreakAt = settings.rules.gamesPerSet
        settings.participants = (0..<4).map { index in
            let player = players.first { $0.id == selectedIDs[index] }
            return MatchParticipant(playerID: player?.id, name: player?.displayName ?? "", team: index < 2 ? .teamA : .teamB, side: .unknown)
        }
        settings.teamAPlayers = TeamPlayers(playerOneName: settings.participants[0].name, playerTwoName: settings.participants[1].name)
        settings.teamBPlayers = TeamPlayers(playerOneName: settings.participants[2].name, playerTwoName: settings.participants[3].name)
        guard LocalMatchStore.shared.persistMatchSettings(settings) else {
            errorMessage = LocalMatchStore.shared.lastError
            return
        }
        onStart()
        dismiss()
    }
}
