import SwiftUI

struct PlayerDirectoryView: View {
    let library: LibraryModel
    @State private var search = ""
    @State private var showArchived = false
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                Text(playerCount(filtered.count)).font(.subheadline).foregroundStyle(.secondary)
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
                            let stats = StatisticsEngine.summary(playerID: player.id, matches: library.matches)
                            Text(matchCount(stats.played)).font(.caption).foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                        }.surfaceCard()
                    }.buttonStyle(.plain)
                }
            }.padding(20)
        }
        .background(Theme.background)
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
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.section - 4) {
                hero
                EditorSection(title: sp("Identity", "Identità"),
                              footer: sp("When set, the nickname is shown instead of first and last name.", "Se presente, il nickname viene mostrato al posto di nome e cognome.")) {
                    EditorTextField(title: sp("First name", "Nome"), text: $draft.firstName, prompt: sp("Required", "Obbligatorio"), contentType: .givenName)
                    EditorDivider()
                    EditorTextField(title: sp("Last name", "Cognome"), text: $draft.lastName, prompt: sp("Optional", "Facoltativo"), contentType: .familyName)
                    EditorDivider()
                    EditorTextField(title: "Nickname", text: $draft.nickname, prompt: sp("Optional", "Facoltativo"))
                    EditorDivider()
                    EditorToggle(title: sp("This is my profile", "Questo è il mio profilo"), isOn: $draft.isOwner)
                }
                EditorSection(title: sp("Preferred side", "Lato preferito")) {
                    EditorChoiceGrid(title: sp("Preferred side", "Lato preferito"), selection: $draft.preferredSide,
                                     options: [PlayingSide.left, .right, .both, .unknown].map { (value: $0, label: $0.localizedName) })
                }
                EditorSection(title: sp("Notes", "Note")) {
                    EditorTextField(title: sp("Personal notes", "Note personali"), text: $draft.notes, prompt: sp("Optional", "Facoltative"), multiline: true)
                }
                if existing != nil {
                    EditorSection(title: sp("Archive", "Archivio"),
                                  footer: sp("Archived players remain in history and statistics.", "I giocatori archiviati restano nello storico e nelle statistiche.")) {
                        EditorToggle(title: sp("Archive player", "Archivia giocatore"), isOn: $draft.isArchived)
                    }
                }
            }
            .padding(Theme.Spacing.page)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
        .navigationTitle(existing == nil ? sp("New player", "Nuovo giocatore") : sp("Edit player", "Modifica giocatore"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(sp("Cancel", "Annulla")) { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button(sp("Save", "Salva")) { attemptSave() }.fontWeight(.bold).disabled(draft.firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
        }
        .tint(Theme.accent)
        .confirmationDialog(sp("A player with this name exists", "Esiste già un giocatore con questo nome"), isPresented: $confirmsDuplicate, titleVisibility: .visible) {
            Button(sp("Create a separate player", "Crea un giocatore distinto")) { save() }
            Button(sp("Cancel", "Annulla"), role: .cancel) { }
        } message: { Text(sp("Players are never merged automatically. Continue only if this is a different person.", "I giocatori non vengono mai uniti automaticamente. Continua se è una persona diversa.")) }
    }

    /// Live preview of how the player will appear across the app.
    private var hero: some View {
        let name = draft.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return HStack(alignment: .center, spacing: 16) {
            if name.isEmpty {
                Image(systemName: "person.fill")
                    .font(.title.weight(.semibold)).foregroundStyle(Theme.lime.opacity(0.6))
                    .frame(width: 72, height: 72)
                    .background(Theme.ink, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.lime.opacity(0.25), lineWidth: 1))
                    .accessibilityHidden(true)
            } else {
                PlayerAvatar(player: draft, size: 72)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(name.isEmpty ? sp("New player", "Nuovo giocatore") : name)
                    .font(.scoreboard(.title2, weight: .bold))
                    .foregroundStyle(name.isEmpty ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                if draft.preferredSide != .unknown {
                    Text(sp("Side", "Lato") + ": " + draft.preferredSide.localizedName).font(.subheadline).foregroundStyle(.secondary)
                }
                if draft.isOwner {
                    Label(sp("Your profile", "Il tuo profilo"), systemImage: "star.fill").font(.caption.weight(.semibold)).foregroundStyle(Theme.lime)
                }
            }
            Spacer(minLength: 0)
        }
        .nightPanel(padding: 18)
        .accessibilityElement(children: .combine)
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
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .center, spacing: 16) {
                            PlayerAvatar(player: player, size: 72)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(player.displayName).font(.scoreboard(.title2, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                                Text(sp("Side", "Lato") + ": " + player.preferredSide.localizedName).font(.subheadline).foregroundStyle(.secondary)
                                if player.isOwner { Label(sp("Your profile", "Il tuo profilo"), systemImage: "star.fill").font(.caption.weight(.semibold)).foregroundStyle(Theme.lime) }
                            }
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 24) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(percentage(stats.winRate)).font(.scoreboard(.largeTitle, weight: .black)).monospacedDigit().foregroundStyle(Theme.lime)
                                Text(sp("Wins", "Vittorie")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            }.accessibilityElement(children: .combine)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(stats.played)").font(.scoreboard(.title, weight: .heavy)).monospacedDigit()
                                Text(sp("Played, all time", "Giocate, tutto lo storico")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            }.accessibilityElement(children: .combine)
                        }
                        if stats.decided > 0 { ResultSplitBar(wins: stats.wins, draws: stats.draws, losses: stats.losses) }
                    }
                    .nightPanel()
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeading(title: sp("Recent form", "Forma recente"))
                        RecentFormView(form: stats.recentForm)
                        NavigationLink { AnalyticsView(library: library, playerID: playerID) } label: {
                            Label(sp("Results, partners & opponents", "Risultati, compagni e avversari"), systemImage: "chart.bar.xaxis")
                                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                        }
                        NavigationLink {
                            if let owner = library.owner, owner.id != playerID {
                                HeadToHeadView(library: library, firstID: owner.id, secondID: playerID)
                            } else {
                                HeadToHeadView(library: library, firstID: playerID)
                            }
                        } label: {
                            Label(library.owner.map { $0.id != playerID } == true ? sp("Head to head with you", "Testa a testa con te") : sp("Head to head", "Testa a testa"), systemImage: "person.line.dotted.person")
                                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                        }
                    }
                    NavigationLink {
                        PlayerRatingDetail(library: library, playerID: playerID)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Label(sp("Estimated strength", "Forza stimata"), systemImage: "chart.xyaxis.line").font(.headline)
                                Spacer()
                                if let rating = library.competitive.player(playerID), rating.matches > 0 {
                                    Text(rating.rating.formatted(.number.precision(.fractionLength(0)))).font(.scoreboard(.title3, weight: .heavy)).monospacedDigit()
                                }
                                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                            Text(sp("Internal rating, uncertainty and evidence over time", "Rating interno, incertezza ed evidenze nel tempo")).font(.subheadline).foregroundStyle(.secondary)
                        }.frame(minHeight: 60, alignment: .leading).surfaceCard()
                    }.buttonStyle(.plain)
                    if !player.notes.isEmpty { Text(player.notes).font(.body).foregroundStyle(.secondary) }
                    let history = library.sortedMatches.filter { $0.participants.contains(where: { $0.playerID == playerID }) }
                    SectionHeading(title: sp("History", "Storico"), detail: matchCount(history.count))
                    if history.isEmpty { ContentUnavailableView(sp("No matches yet", "Nessuna partita"), systemImage: "tennisball") }
                    ForEach(history) { match in
                        NavigationLink { MatchReviewView(library: library, matchID: match.id) } label: { MatchScoreboard(match: match, compact: true, perspectivePlayerID: playerID) }.buttonStyle(.plain)
                    }
                }.padding(20)
            }
        }
        .background(Theme.background)
        .navigationTitle(sp("Player profile", "Profilo giocatore"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(sp("Edit", "Modifica")) { if let player { editor = .player(player) } } } }
        .sheet(item: $editor) { _ in NavigationStack { PlayerEditorView(library: library, existing: player) } }
    }
}
