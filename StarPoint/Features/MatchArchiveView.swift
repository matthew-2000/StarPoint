import SwiftUI
import Charts

struct MatchArchiveView: View {
    let library: LibraryModel
    @State private var search = ""
    @State private var period = 0
    @State private var playerID: UUID?
    @State private var partnerID: UUID?
    @State private var opponentID: UUID?
    @State private var outcome: MatchOutcome?
    @State private var scoringMode: ScoringMode?
    @State private var showsFilters = false

    var body: some View {
        let matches = filtered
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16, pinnedViews: [.sectionHeaders]) {
                HStack(spacing: 12) {
                    Text(matchCount(matches.count)).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer()
                    if activeFilterCount > 0 {
                        Button(sp("Clear", "Azzera"), action: clearFilters)
                            .font(.subheadline.weight(.semibold))
                            .accessibilityLabel(sp("Clear filters", "Azzera filtri"))
                    }
                    Button { withAnimation(.snappy) { showsFilters.toggle() } } label: {
                        Label(activeFilterCount > 0 ? sp("Filters", "Filtri") + " · \(activeFilterCount)" : sp("Filters", "Filtri"),
                              systemImage: "line.3.horizontal.decrease")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .foregroundStyle(activeFilterCount > 0 ? Theme.ink : Color.primary)
                            .background(activeFilterCount > 0 ? Theme.lime : Theme.surface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(sp("Filter matches", "Filtra partite"))
                    .accessibilityValue(activeFilterCount > 0 ? "\(activeFilterCount) " + sp("active", "attivi") : sp("None active", "Nessuno attivo"))
                }
                if showsFilters { filters }
                if matches.isEmpty {
                    ContentUnavailableView(sp("No matches found", "Nessuna partita trovata"), systemImage: "tennisball", description: Text(sp("Add a match with +, or change your filters.", "Aggiungi una partita con + oppure modifica i filtri.")))
                }
                ForEach(monthGroups(matches), id: \.month) { group in
                    Section {
                        ForEach(group.matches) { match in
                            NavigationLink { MatchReviewView(library: library, matchID: match.id) } label: { MatchScoreboard(match: match, compact: true, perspectivePlayerID: library.owner?.id) }.buttonStyle(.plain)
                        }
                    } header: {
                        HStack {
                            Text(group.month, format: .dateTime.month(.wide).year().locale(appLocale))
                                .font(.scoreboard(.headline, weight: .bold))
                            Spacer()
                            Text(matchCount(group.matches.count)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(Theme.background)
                        .accessibilityAddTraits(.isHeader)
                    }
                }
            }.padding(20)
        }
        .background(Theme.background)
        .navigationTitle(sp("Matches", "Partite"))
        .searchable(text: $search, prompt: sp("Players, court, notes", "Giocatori, campo, note"))
    }

    private var filters: some View {
        VStack(spacing: 12) {
            Picker(sp("Period", "Periodo"), selection: $period) {
                Text(sp("All time", "Sempre")).tag(0)
                Text(sp("30 days", "30 giorni")).tag(30)
                Text(sp("90 days", "90 giorni")).tag(90)
                Text(sp("Year", "Anno")).tag(365)
            }.pickerStyle(.segmented)
            playerPicker(sp("Player", "Giocatore"), selection: $playerID)
            if playerID != nil {
                playerPicker(sp("Partner / pair", "Compagno / coppia"), selection: $partnerID)
                playerPicker(sp("Opponent", "Avversario"), selection: $opponentID)
            }
            Picker(sp("Outcome", "Esito"), selection: $outcome) {
                Text(sp("All outcomes", "Tutti gli esiti")).tag(MatchOutcome?.none)
                Text(sp("Team A wins", "Vince squadra A")).tag(Optional(MatchOutcome.teamA))
                Text(sp("Team B wins", "Vince squadra B")).tag(Optional(MatchOutcome.teamB))
                Text(sp("Draw", "Pareggio")).tag(Optional(MatchOutcome.draw))
                Text(sp("No outcome", "Senza esito")).tag(Optional(MatchOutcome.unknown))
            }
            Picker(sp("Scoring", "Punteggio"), selection: $scoringMode) {
                Text(sp("All modes", "Tutte le modalità")).tag(ScoringMode?.none)
                ForEach(ScoringMode.allCases, id: \.self) { Text($0.displayName).tag(Optional($0)) }
            }
        }
        .surfaceCard()
    }
    private var activeFilterCount: Int {
        [period != 0, playerID != nil, partnerID != nil, opponentID != nil, outcome != nil, scoringMode != nil].filter { $0 }.count
    }

    private func clearFilters() {
        period = 0; playerID = nil; partnerID = nil; opponentID = nil; outcome = nil; scoringMode = nil
    }

    private func monthGroups(_ matches: [CompletedMatch]) -> [(month: Date, matches: [CompletedMatch])] {
        let calendar = Calendar.current
        var groups: [(month: Date, matches: [CompletedMatch])] = []
        for match in matches {
            let month = calendar.date(from: calendar.dateComponents([.year, .month], from: match.completedAt)) ?? match.completedAt
            if groups.last?.month == month { groups[groups.count - 1].matches.append(match) }
            else { groups.append((month, [match])) }
        }
        return groups
    }

    private func playerPicker(_ title: String, selection: Binding<UUID?>) -> some View {
        Picker(title, selection: selection) {
            Text(sp("Any", "Qualsiasi")).tag(UUID?.none)
            ForEach(library.players) { Text($0.displayName).tag(Optional($0.id)) }
        }
    }
    private var filtered: [CompletedMatch] {
        library.sortedMatches.filter { match in
            if period > 0, let start = Calendar.current.date(byAdding: .day, value: -period, to: Date()), match.completedAt < start { return false }
            if let scoringMode, match.importMetadata?.scoringModeKnown == false || match.scoringMode != scoringMode { return false }
            if let outcome, match.outcome != outcome { return false }
            if let playerID {
                guard let team = StatisticsEngine.team(for: playerID, in: match) else { return false }
                if let partnerID, partnerID == playerID || StatisticsEngine.team(for: partnerID, in: match) != team { return false }
                if let opponentID, StatisticsEngine.team(for: opponentID, in: match) == team || StatisticsEngine.team(for: opponentID, in: match) == nil { return false }
            }
            return search.isEmpty || [match.teamAName, match.teamBName, match.venue, match.notes].contains(where: { $0.localizedStandardContains(search) })
        }
    }
}

struct MatchReviewView: View {
    let library: LibraryModel
    let matchID: UUID
    @State private var editor: AppSheet?
    @State private var confirmsDeletion = false
    @Environment(\.dismiss) private var dismiss
    private var match: CompletedMatch? { library.matches.first(where: { $0.id == matchID }) }

    var body: some View {
        ScrollView {
            if let match {
                VStack(alignment: .leading, spacing: 26) {
                    MatchScoreboard(match: match, perspectivePlayerID: library.owner?.id)
                    Text(match.completedAt, format: .dateTime.day().month(.wide).year().hour().minute().locale(appLocale))
                        .font(.subheadline).foregroundStyle(.secondary)
                    if match.status == .planned {
                        Button { library.configureWatch(match) } label: { Label(sp("Prepare Apple Watch", "Prepara Apple Watch"), systemImage: "applewatch") }.buttonStyle(CourtButtonStyle())
                    }
                    if match.status == .interrupted {
                        Label(sp("Interrupted · no winner recorded", "Interrotta · nessun vincitore"), systemImage: "pause.circle").font(.subheadline).foregroundStyle(.secondary)
                    }
                    if !match.venue.isEmpty { Label(match.venue, systemImage: "mappin.and.ellipse").font(.headline) }
                    HStack(alignment: .top, spacing: 10) {
                        StatTile(value: match.duration.map(minutesText) ?? "—", title: sp("Duration", "Durata"), footnote: match.duration == nil ? sp("Not recorded", "Non registrata") : nil)
                        StatTile(value: match.importMetadata?.scoringModeKnown == false ? "—" : match.scoringMode.displayName, title: sp("Scoring", "Punteggio"), footnote: match.importMetadata?.scoringModeKnown == false ? sp("Not recorded", "Non registrato") : nil)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeading(title: sp("On court", "In campo"))
                        ForEach([Team.teamA, .teamB], id: \.self) { team in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    TeamMarker(team: team)
                                    Text(team == .teamA ? sp("Team A", "Squadra A") : sp("Team B", "Squadra B")).font(.caption.weight(.bold)).foregroundStyle(Theme.team(team))
                                }
                                let entries = match.participants.filter { $0.team == team }
                                if entries.isEmpty { TeamNameStack(names: match.playerNames(team), team: team) }
                                ForEach(entries) { entry in
                                    HStack {
                                        if let id = entry.playerID, let player = library.players.first(where: { $0.id == id }) {
                                            NavigationLink { PlayerProfileView(library: library, playerID: player.id) } label: { Label(entry.name.isEmpty ? player.displayName : entry.name, systemImage: "person.crop.circle") }
                                        } else { Text(entry.name.isEmpty ? sp("Unidentified player", "Giocatore non identificato") : entry.name) }
                                        Spacer()
                                        Text(entry.side.localizedName).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }.surfaceCard()
                        }
                    }
                    if !match.events.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionHeading(title: sp("Match timeline", "Cronologia partita"))
                            HStack(alignment: .top, spacing: 10) {
                                StatTile(value: "\(match.events.count)", title: sp("Recorded points", "Punti registrati"))
                                StatTile(value: "\(match.events.filter(\.isDecidingPoint).count)", title: sp("Deciding points", "Punti decisivi"))
                            }
                            NavigationLink { PointTimelineView(match: match) } label: { Label(sp("Explore every point", "Esplora tutti i punti"), systemImage: "list.bullet.rectangle") }.buttonStyle(.bordered)
                        }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeading(title: sp("Details", "Dettagli"))
                        if match.importMetadata == nil { Text(sp("Format", "Formato") + ": \(match.rules.setsToWin) " + sp("sets to win", "set per vincere") + ", \(match.rules.gamesPerSet) " + sp("games per set", "game per set")).font(.subheadline) }
                        Text(sp("Source", "Provenienza") + ": " + (match.importMetadata?.source ?? sourceName(match.source))).font(.subheadline).foregroundStyle(.secondary)
                        if match.source == .legacy { Text(sp("Historical summary: unrecorded points and set details are unavailable.", "Riepilogo storico: i punti e i dettagli dei set non registrati non sono disponibili.")).font(.caption).foregroundStyle(.secondary) }
                        if match.outcomeIsExplicit { Text(sp("Outcome entered explicitly", "Esito inserito esplicitamente")).font(.caption).foregroundStyle(.secondary) }
                        if !match.notes.isEmpty { Text(match.notes).padding(.top, 8) }
                    }
                    if match.importMetadata != nil {
                        NavigationLink { ImportedRecordView(match: match, library: library) } label: {
                            Label(sp("Source & date verification", "Fonte e verifica delle date"), systemImage: "doc.text.magnifyingglass")
                        }.buttonStyle(.bordered)
                    }
                    Button(role: .destructive) { confirmsDeletion = true } label: { Label(sp("Delete match", "Elimina partita"), systemImage: "trash") }.padding(.top, 8)
                }.padding(20)
            }
        }
        .background(Theme.background)
        .navigationTitle(sp("Match review", "Dettaglio partita"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let match, MatchShareCard.canShare(match) {
                ToolbarItem(placement: .topBarTrailing) { MatchShareButton(match: match) }
            }
            ToolbarItem(placement: .topBarTrailing) { Button(sp("Edit", "Modifica")) { if let match { editor = .match(match) } } }
        }
        .sheet(item: $editor) { _ in NavigationStack { MatchEditorView(library: library, existing: match) } }
        .confirmationDialog(sp("Delete this match?", "Eliminare questa partita?"), isPresented: $confirmsDeletion, titleVisibility: .visible) {
            Button(sp("Delete match", "Elimina partita"), role: .destructive) { if let match { if library.deleteMatch(match) { dismiss() } } }
            Button(sp("Cancel", "Annulla"), role: .cancel) { }
        } message: { Text(sp("The match will be removed from this archive and statistics will be recalculated.", "La partita verrà rimossa dall'archivio e le statistiche saranno ricalcolate.")) }
    }
    private func sourceName(_ source: MatchSource) -> String {
        switch source {
        case .watch: "Apple Watch"
        case .manual: sp("Manual entry", "Inserimento manuale")
        case .legacy: sp("Previous archive", "Archivio precedente")
        case .imported: sp("Imported history", "Storico importato")
        }
    }
}

struct PointTimelineView: View {
    let match: CompletedMatch
    var body: some View {
        let entries = MatchTimeline.entries(for: match)
        List {
            if !entries.isEmpty {
                Section {
                    Chart(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        AreaMark(x: .value(sp("Point", "Punto"), index + 1), y: .value(sp("Point balance A / B", "Saldo punti A / B"), entry.pointBalance))
                            .foregroundStyle(Theme.accent.opacity(0.15))
                        LineMark(x: .value(sp("Point", "Punto"), index + 1), y: .value(sp("Point balance A / B", "Saldo punti A / B"), entry.pointBalance))
                            .foregroundStyle(Theme.accent).lineStyle(StrokeStyle(lineWidth: 2))
                        RuleMark(y: .value(sp("Level", "Parità"), 0)).foregroundStyle(.secondary.opacity(0.3))
                    }
                    .frame(height: 170)
                    .accessibilityLabel(sp("Cumulative point balance. Positive favours Team A, negative favours Team B.", "Saldo cumulato dei punti. Positivo per squadra A, negativo per squadra B."))
                    Text(sp("Above zero: Team A · Below zero: Team B", "Sopra lo zero: squadra A · Sotto lo zero: squadra B")).font(.caption).foregroundStyle(.secondary)
                } header: { Text(sp("Momentum", "Andamento")) }
                Section(sp("Score after each point", "Punteggio dopo ogni punto")) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        HStack(alignment: .top, spacing: 14) {
                            Text("\(index + 1)").font(.scoreboard(.title3, weight: .bold)).foregroundStyle(Theme.accent).frame(minWidth: 30)
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    TeamMarker(team: entry.team, size: 8)
                                    TeamNameStack(names: match.playerNames(entry.team), team: entry.team, font: .subheadline.weight(.semibold))
                                }
                                Text(sp("Set", "Set") + " \(entry.setNumber) · " + sp("Game", "Game") + " \(entry.gameNumber)").font(.caption).foregroundStyle(.secondary)
                                Text("\(entry.pointsA)–\(entry.pointsB)")
                                    .font(.scoreboard(.title3, weight: .bold)).monospacedDigit()
                                Text(sp("Games", "Game") + " \(entry.gamesA)–\(entry.gamesB) · " + sp("Sets", "Set") + " \(entry.setsA)–\(entry.setsB)").font(.caption).foregroundStyle(.secondary)
                                if entry.setWinner != nil { Label(sp("Set won", "Set vinto"), systemImage: "flag.checkered").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent) }
                                else if entry.gameWinner != nil { Label(sp("Game won", "Game vinto"), systemImage: "checkmark.circle").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent) }
                                if entry.isTieBreak { Text("Tie-break").font(.caption.weight(.semibold)) }
                                if entry.isDecidingPoint { Label(sp("Deciding point", "Punto decisivo"), systemImage: "sparkle").font(.caption).foregroundStyle(Theme.accent) }
                            }
                            Spacer(minLength: 0)
                            Text(entry.timestamp, format: .dateTime.hour().minute().locale(appLocale)).font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 5).accessibilityElement(children: .combine)
                    }
                }
            } else {
                ContentUnavailableView(sp("Timeline unavailable", "Cronologia non disponibile"), systemImage: "clock", description: Text(sp("This record does not contain a complete point history.", "Questa partita non contiene una cronologia completa dei punti.")))
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(sp("Point timeline", "Cronologia punti"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
