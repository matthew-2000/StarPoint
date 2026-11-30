import SwiftUI

struct PlayerDirectoryView: View {
    let library: LibraryModel
    @State private var search = ""
    @State private var showArchived = false
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                Text("\(filtered.count) " + sp("players", "giocatori")).font(.subheadline).foregroundStyle(.secondary)
                Toggle(sp("Include archived players", "Includi giocatori archiviati"), isOn: $showArchived).font(.subheadline)
                if filtered.isEmpty {
                    ContentUnavailableView(sp("No players yet", "Nessun giocatore"), systemImage: "person.2", description: Text(sp("Use + to add yourself and the people you play with.", "Usa + per aggiungere te e le persone con cui giochi.")))
                }
                ForEach(filtered) { player in
                    NavigationLink { PlayerProfileView(library: library, playerID: player.id) } label: {
                        HStack(spacing: 14) {
                            PlayerAvatar(player: player)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(player.displayName).font(.headline)
                                if player.isOwner { Text(sp("Your profile", "Il tuo profilo")).font(.subheadline).foregroundStyle(.secondary) }
                                else if player.preferredSide != .unknown { Text(player.preferredSide.localizedName).font(.subheadline).foregroundStyle(.secondary) }
                                if player.isArchived { Text(sp("Archived", "Archiviato")).font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer()
                            if let rating = library.competitive.player(player.id), rating.matches > 0 {
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("Rating").font(.caption).foregroundStyle(.secondary)
                                    Text(rating.rating.formatted(.number.precision(.fractionLength(0)))).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                                    Text(matchCount(rating.matches)).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                        }.padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain)
                }
            }.padding(20)
        }
        .background(CourtStyle.background)
        .searchable(text: $search, prompt: sp("Find a player", "Cerca un giocatore"))
        .navigationTitle(sp("Players", "Giocatori"))
    }
    private var filtered: [Player] {
        library.players.filter { (showArchived || !$0.isArchived) && (search.isEmpty || $0.displayName.localizedStandardContains(search)) }
            .sorted { $0.isOwner != $1.isOwner ? $0.isOwner : $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }
}

struct PlayerEditorView: View {
    let library: LibraryModel
    let existing: Player?
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Player
    @State private var confirmsDuplicate = false

    init(library: LibraryModel, existing: Player?) {
        self.library = library
        self.existing = existing
        _draft = State(initialValue: existing ?? Player(firstName: "", isOwner: library.owner == nil))
    }

    var body: some View {
        Form {
            Section {
                HStack { Spacer(); PlayerAvatar(player: draft, size: 88); Spacer() }.listRowBackground(Color.clear)
            }
            Section(sp("Identity", "Identità")) {
                TextField(sp("First name", "Nome"), text: $draft.firstName).textContentType(.givenName)
                TextField(sp("Last name (optional)", "Cognome (facoltativo)"), text: $draft.lastName).textContentType(.familyName)
                TextField(sp("Nickname (optional)", "Nickname (facoltativo)"), text: $draft.nickname)
                Toggle(sp("This is my profile", "Questo è il mio profilo"), isOn: $draft.isOwner)
            }
            Section(sp("On court", "In campo")) {
                Picker(sp("Preferred side", "Lato preferito"), selection: $draft.preferredSide) {
                    ForEach([PlayingSide.unknown, .left, .right, .both], id: \.self) { side in Text(side.localizedName).tag(side) }
                }
                TextField(sp("Personal notes", "Note personali"), text: $draft.notes, axis: .vertical).lineLimit(3...8)
            }
            if existing != nil {
                Section {
                    Toggle(sp("Archive player", "Archivia giocatore"), isOn: $draft.isArchived)
                } footer: { Text(sp("Archived players remain in history and statistics.", "I giocatori archiviati restano nello storico e nelle statistiche.")) }
            }
        }
        .navigationTitle(existing == nil ? sp("New player", "Nuovo giocatore") : sp("Edit player", "Modifica giocatore"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(sp("Cancel", "Annulla")) { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button(sp("Save", "Salva")) { attemptSave() }.disabled(draft.firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
        }
        .confirmationDialog(sp("A player with this name exists", "Esiste già un giocatore con questo nome"), isPresented: $confirmsDuplicate, titleVisibility: .visible) {
            Button(sp("Create a separate player", "Crea un giocatore distinto")) { save() }
            Button(sp("Cancel", "Annulla"), role: .cancel) { }
        } message: { Text(sp("Players are never merged automatically. Continue only if this is a different person.", "I giocatori non vengono mai uniti automaticamente. Continua se è una persona diversa.")) }
    }
    private func attemptSave() {
        let normalized = draft.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if library.players.contains(where: { $0.id != draft.id && $0.displayName.localizedCaseInsensitiveCompare(normalized) == .orderedSame }) { confirmsDuplicate = true }
        else { save() }
    }
    private func save() {
        draft.firstName = draft.firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.lastName = draft.lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.nickname = draft.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if library.savePlayer(draft) { dismiss() }
    }
}

struct PlayerProfileView: View {
    let library: LibraryModel
    let playerID: UUID
    @State private var editor: AppSheet?
    private var player: Player? { library.players.first(where: { $0.id == playerID }) }
    var body: some View {
        ScrollView {
            if let player {
                let stats = StatisticsEngine.summary(playerID: playerID, matches: library.matches)
                VStack(alignment: .leading, spacing: 26) {
                    HStack(alignment: .top, spacing: 20) {
                        PlayerAvatar(player: player, size: 84)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(player.displayName).font(.system(.largeTitle, design: .rounded, weight: .bold))
                            Text(player.preferredSide.localizedName).foregroundStyle(.secondary)
                            if player.isOwner { Label(sp("Your profile", "Il tuo profilo"), systemImage: "star.fill").font(.caption.weight(.semibold)).foregroundStyle(CourtStyle.teal) }
                        }
                    }
                    HStack {
                        MetricLine(value: "\(stats.played)", title: sp("Played", "Giocate"))
                        MetricLine(value: "\(stats.wins) / \(stats.losses)", title: sp("Wins / losses", "Vittorie / sconfitte"))
                        MetricLine(value: percentage(stats.winRate), title: sp("Win rate", "Vittorie %"))
                    }
                    PlayerCompetitiveCard(library: library, playerID: playerID)
                    Divider()
                    SectionHeading(title: sp("Results", "Risultati"))
                    HStack {
                        MetricLine(value: stats.setMatchCount > 0 ? "\(stats.setsWon)–\(stats.setsLost)" : "—", title: sp("Sets won / lost", "Set vinti / persi"))
                        MetricLine(value: stats.gameMatchCount > 0 ? "\(stats.gamesWon)–\(stats.gamesLost)" : "—", title: sp("Games won / lost", "Game vinti / persi"))
                    }
                    if stats.pointMatchCount > 0 {
                        HStack {
                            MetricLine(value: "\(stats.pointsWon)–\(stats.pointsLost)", title: sp("Points won / lost", "Punti vinti / persi"))
                            MetricLine(value: "\(stats.pointMatchCount)", title: sp("Point-recorded matches", "Partite con punti"))
                        }
                    }
                    RecentFormView(form: stats.recentForm)
                    HStack {
                        MetricLine(value: "\(stats.bestWinStreak)", title: sp("Best winning streak", "Migliore serie"))
                        MetricLine(value: stats.averageDuration.map(minutesText) ?? "—", title: sp("Average duration", "Durata media"))
                    }
                    RelationshipSection(library: library, playerID: playerID, partners: true)
                    RelationshipSection(library: library, playerID: playerID, partners: false)
                    if !player.notes.isEmpty { Text(player.notes).font(.body).foregroundStyle(.secondary) }
                    SectionHeading(title: sp("History", "Storico"))
                    let history = library.sortedMatches.filter { $0.participants.contains(where: { $0.playerID == playerID }) }
                    if history.isEmpty { ContentUnavailableView(sp("No matches yet", "Nessuna partita"), systemImage: "tennisball") }
                    ForEach(history) { match in
                        NavigationLink { MatchReviewView(library: library, matchID: match.id) } label: { MatchScoreboard(match: match, compact: true) }.buttonStyle(.plain)
                    }
                }.padding(20)
            }
        }
        .background(CourtStyle.background)
        .navigationTitle(sp("Player profile", "Profilo giocatore"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(sp("Edit", "Modifica")) { if let player { editor = .player(player) } } } }
        .sheet(item: $editor) { _ in NavigationStack { PlayerEditorView(library: library, existing: player) } }
    }
}

struct RelationshipSection: View {
    let library: LibraryModel
    let playerID: UUID
    let partners: Bool
    var body: some View {
        let relationships = partners ? StatisticsEngine.partners(playerID: playerID, matches: library.matches) : StatisticsEngine.opponents(playerID: playerID, matches: library.matches)
        if !relationships.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeading(title: partners ? sp("Partners", "Compagni") : sp("Head-to-head", "Confronti diretti"))
                ForEach(relationships, id: \.playerID) { relationship in
                    if let player = library.players.first(where: { $0.id == relationship.playerID }) {
                        NavigationLink { PlayerProfileView(library: library, playerID: player.id) } label: {
                            HStack(spacing: 12) {
                                PlayerAvatar(player: player, size: 40)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(player.displayName).font(.subheadline.weight(.semibold))
                                    Text("\(relationship.played) " + sp("matches", "partite")).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(relationship.wins)–\(relationship.losses)").font(.subheadline.weight(.bold)).monospacedDigit()
                                Text(percentage(relationship.winRate)).font(.caption).foregroundStyle(.secondary)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
