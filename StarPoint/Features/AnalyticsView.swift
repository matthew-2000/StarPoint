import SwiftUI
import Charts

struct AnalyticsView: View {
    let library: LibraryModel
    @State private var selectedID: UUID?
    @State private var comparedID: UUID?
    @State private var period = 0
    @State private var partnerID: UUID?
    @State private var opponentID: UUID?
    @State private var scoringMode: ScoringMode?
    @State private var granularity: MatchGranularity?
    @State private var source: MatchSource?
    @State private var showsFilters = false

    private var player: Player? { library.players.first { $0.id == selectedID } ?? library.owner ?? library.players.first }
    private var filter: StatisticsFilter {
        StatisticsFilter(fromDate: period > 0 ? Calendar.current.date(byAdding: .day, value: -period, to: Date()) : nil, partnerID: partnerID, opponentID: opponentID, scoringMode: scoringMode, granularity: granularity, source: source)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack {
                    Text(sp("Results", "Risultati")).font(.title2.weight(.bold))
                    Button { showsFilters.toggle() } label: { Image(systemName: "line.3.horizontal.decrease").font(.title3).padding(12).background(CourtStyle.surface, in: Circle()) }.accessibilityLabel(sp("Statistics filters", "Filtri statistiche"))
                }
                Picker(sp("Player", "Giocatore"), selection: Binding(get: { player?.id }, set: { selectedID = $0 })) {
                    Text(sp("Select a player", "Scegli un giocatore")).tag(UUID?.none)
                    ForEach(library.players) { Text($0.displayName).tag(Optional($0.id)) }
                }.pickerStyle(.menu)
                Picker(sp("Period", "Periodo"), selection: $period) {
                    Text(sp("All time", "Sempre")).tag(0)
                    Text(sp("30 days", "30 giorni")).tag(30)
                    Text(sp("90 days", "90 giorni")).tag(90)
                    Text(sp("Year", "Anno")).tag(365)
                }.pickerStyle(.segmented)
                if showsFilters { filterControls }
                if let player {
                    let stats = StatisticsEngine.summary(playerID: player.id, matches: library.matches, filter: filter)
                    summary(stats, player: player)
                    trend(player: player)
                    comparison(player: player)
                    relationships(player: player)
                    NavigationLink { StatisticMatchList(library: library, ids: stats.matchIDs) } label: {
                        Label(sp("Explore these matches", "Esplora queste partite") + " (\(stats.played))", systemImage: "arrow.up.right.square")
                    }.buttonStyle(.bordered)
                } else {
                    ContentUnavailableView(sp("Start with a player", "Inizia da un giocatore"), systemImage: "chart.xyaxis.line", description: Text(sp("Add a player and associate them with your matches to unlock real statistics.", "Aggiungi un giocatore e associalo alle partite per visualizzare le statistiche reali.")))
                }
                rankings
                pairRankings
            }.padding(20)
        }
        .background(CourtStyle.background)
        .navigationTitle(sp("Statistics", "Statistiche"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { CompetitiveInsightsView(library: library) } label: { Text("Rating") }
                    .accessibilityLabel(sp("Player and pair ratings", "Rating giocatori e coppie"))
            }
        }
    }

    private var filterControls: some View {
        VStack(spacing: 10) {
            registryPicker(sp("Partner / pair", "Compagno / coppia"), selection: $partnerID)
            registryPicker(sp("Opponent", "Avversario"), selection: $opponentID)
            Picker(sp("Scoring", "Punteggio"), selection: $scoringMode) {
                Text(sp("All scoring modes", "Tutte le modalità")).tag(ScoringMode?.none)
                ForEach(ScoringMode.allCases, id: \.self) { Text($0.displayName).tag(Optional($0)) }
            }
            Picker(sp("Available data", "Dati disponibili"), selection: $granularity) {
                Text(sp("All detail levels", "Tutti i livelli")).tag(MatchGranularity?.none)
                Text(sp("Outcome only", "Solo esito")).tag(Optional(MatchGranularity.outcome))
                Text(sp("Set scores", "Risultati set")).tag(Optional(MatchGranularity.sets))
                Text(sp("Point history", "Cronologia punti")).tag(Optional(MatchGranularity.points))
            }
            Picker(sp("Source", "Provenienza"), selection: $source) {
                Text(sp("All sources", "Tutte le provenienze")).tag(MatchSource?.none)
                Text("Apple Watch").tag(Optional(MatchSource.watch))
                Text(sp("Manual", "Manuale")).tag(Optional(MatchSource.manual))
                Text(sp("Imported", "Importazione")).tag(Optional(MatchSource.imported))
                Text(sp("Legacy", "Storico precedente")).tag(Optional(MatchSource.legacy))
            }
        }.padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
    }
    private func registryPicker(_ title: String, selection: Binding<UUID?>) -> some View {
        Picker(title, selection: selection) {
            Text(sp("Any", "Qualsiasi")).tag(UUID?.none)
            ForEach(library.players) { Text($0.displayName).tag(Optional($0.id)) }
        }
    }

    private func summary(_ stats: PlayerStatistics, player: Player) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                PlayerAvatar(player: player)
                VStack(alignment: .leading, spacing: 4) {
                    Text(player.displayName).font(.title3.weight(.bold))
                    Text("\(stats.played) " + sp("matches in this period", "partite nel periodo")).font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(percentage(stats.winRate)).font(.system(.largeTitle, design: .rounded, weight: .heavy))
                Text(sp("WIN RATE", "VITTORIE %")).font(.caption.weight(.bold)).tracking(1.5).foregroundStyle(.secondary)
            }
            HStack {
                MetricLine(value: "\(stats.wins)", title: sp("Wins", "Vittorie"))
                MetricLine(value: "\(stats.losses)", title: sp("Losses", "Sconfitte"))
                MetricLine(value: "\(stats.draws)", title: sp("Draws", "Pareggi"))
            }
            Text(sp("Win rate uses only completed matches with a known outcome.", "La percentuale considera solo le partite completate con un esito noto.") + " (\(stats.decided))")
                .font(.caption).foregroundStyle(.secondary)
            if stats.interrupted > 0 { Text("\(stats.interrupted) " + sp("interrupted matches included in activity, excluded from win rate.", "partite interrotte incluse nell'attività, escluse dalla percentuale di vittorie.")).font(.caption).foregroundStyle(.secondary) }
            Divider()
            HStack {
                MetricLine(value: stats.setMatchCount > 0 ? "\(stats.setsWon)–\(stats.setsLost)" : "—", title: sp("Sets won / lost", "Set vinti / persi"))
                MetricLine(value: stats.gameMatchCount > 0 ? "\(stats.gamesWon)–\(stats.gamesLost)" : "—", title: sp("Games won / lost", "Game vinti / persi"))
            }
            Text(sp("Coverage", "Copertura") + ": \(stats.setMatchCount) " + sp("matches with sets", "partite con set") + " · \(stats.gameMatchCount) " + sp("with games", "con game")).font(.caption).foregroundStyle(.secondary)
            if stats.pointMatchCount > 0 || stats.durationMatchCount > 0 {
                HStack {
                    if stats.pointMatchCount > 0 { MetricLine(value: percentage(stats.pointWinRate), title: sp("Points won", "Punti vinti")) }
                    if stats.durationMatchCount > 0 { MetricLine(value: stats.averageDuration.map(minutesText) ?? "—", title: sp("Average duration", "Durata media")) }
                }
                Text("\(stats.pointMatchCount) " + sp("matches with points", "partite con punti") + " · \(stats.durationMatchCount) " + sp("with duration", "con durata")).font(.caption).foregroundStyle(.secondary)
            } else {
                Text(sp("Points and duration not recorded.", "Punti e durata non registrati.")).font(.caption).foregroundStyle(.secondary)
            }
            RecentFormView(form: stats.recentForm)
            DisclosureGroup(sp("Streaks & comebacks", "Serie e rimonte")) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        MetricLine(value: "\(stats.currentWinStreak)", title: sp("Current win streak", "Serie attuale"))
                        MetricLine(value: "\(stats.bestWinStreak)", title: sp("Best win streak", "Migliore serie"))
                    }
                    MetricLine(value: "\(stats.comebackWins)", title: sp("Wins after losing set 1", "Vittorie dopo 1° set perso"))
                }.padding(.top, 12)
            }.font(.subheadline.weight(.semibold))
            if stats.pointMatchCount > 0 {
                HStack {
                    MetricLine(value: "\(stats.decidingPointsWon) / \(stats.decidingPointsPlayed)", title: sp("Deciding points won", "Punti decisivi vinti"))
                    MetricLine(value: "\(stats.bestPointStreak)", title: sp("Best point streak", "Migliore serie di punti"))
                }
            }
        }
        .padding(22).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 26))
    }

    @ViewBuilder private func trend(player: Player) -> some View {
        let periods = StatisticsEngine.trend(playerID: player.id, matches: library.matches, filter: filter)
        if !periods.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeading(title: sp("Matches by month", "Partite per mese"))
                Chart(periods) { item in
                    BarMark(x: .value(sp("Month", "Mese"), item.date, unit: .month), y: .value(sp("Matches", "Partite"), item.played), stacking: .unstacked)
                        .foregroundStyle(CourtStyle.teal.opacity(0.28))
                    BarMark(x: .value(sp("Month", "Mese"), item.date, unit: .month), y: .value(sp("Wins", "Vittorie"), item.wins), stacking: .unstacked)
                        .foregroundStyle(CourtStyle.teal)
                }
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) { value in AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
                .frame(height: 190)
                .accessibilityLabel(sp("Matches and wins by month", "Partite e vittorie per mese"))
                Text(sp("Light: matches played · Dark: matches won", "Chiaro: partite giocate · Scuro: partite vinte")).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func comparison(player: Player) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: sp("Player comparison", "Confronta giocatori"))
            registryPicker(sp("Compare with", "Confronta con"), selection: $comparedID)
            if let compared = library.players.first(where: { $0.id == comparedID }), compared.id != player.id {
                let own = StatisticsEngine.summary(playerID: player.id, matches: library.matches, filter: filter)
                let other = StatisticsEngine.summary(playerID: compared.id, matches: library.matches, filter: filter)
                comparisonRow(sp("Played", "Giocate"), "\(own.played)", "\(other.played)")
                comparisonRow(sp("Wins", "Vittorie"), "\(own.wins)", "\(other.wins)")
                comparisonRow(sp("Win rate", "Vittorie %"), percentage(own.winRate), percentage(other.winRate))
                comparisonRow(sp("Sets won", "Set vinti"), own.setMatchCount > 0 ? "\(own.setsWon)" : "—", other.setMatchCount > 0 ? "\(other.setsWon)" : "—")
                comparisonRow(sp("Games won", "Game vinti"), own.gameMatchCount > 0 ? "\(own.gamesWon)" : "—", other.gameMatchCount > 0 ? "\(other.gamesWon)" : "—")
                Text(player.displayName + " / " + compared.displayName).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    private func comparisonRow(_ label: String, _ first: String, _ second: String) -> some View {
        HStack { Text(label).foregroundStyle(.secondary); Spacer(); Text(first).bold().frame(minWidth: 60); Text(second).bold().frame(minWidth: 60) }.font(.subheadline).monospacedDigit()
    }

    private func relationships(player: Player) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            let partners = StatisticsEngine.partners(playerID: player.id, matches: library.matches, filter: filter)
            let opponents = StatisticsEngine.opponents(playerID: player.id, matches: library.matches, filter: filter)
            if !partners.isEmpty { relationshipList(partners, title: sp("Partners", "Compagni")) }
            if !opponents.isEmpty { relationshipList(opponents, title: sp("Head-to-head", "Confronti diretti")) }
        }
    }
    private func relationshipList(_ entries: [RelationshipStatistics], title: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.title3.weight(.bold))
            ForEach(entries) { entry in
                HStack {
                    Text(library.players.first(where: { $0.id == entry.playerID })?.displayName ?? "—").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(entry.wins)–\(entry.losses)").font(.subheadline.weight(.bold))
                    Text("n=\(entry.played)").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var rankings: some View {
        let standings = StatisticsEngine.leaderboard(players: library.players, matches: library.matches, filter: filter)
        return VStack(alignment: .leading, spacing: 16) {
            SectionHeading(title: sp("Player standings", "Classifica giocatori"))
            Text(sp("Ranked by wins, then win rate. Compare sample sizes before drawing conclusions.", "Ordine per vittorie, poi percentuale. Considera il numero di partite prima di confrontare i risultati.")).font(.caption).foregroundStyle(.secondary)
            if standings.isEmpty { Text(sp("No results in this selection.", "Nessun risultato nella selezione.")).foregroundStyle(.secondary) }
            ForEach(Array(standings.enumerated()), id: \.element.id) { index, standing in
                NavigationLink { PlayerProfileView(library: library, playerID: standing.player.id) } label: {
                    HStack(spacing: 12) {
                        Text("\(index + 1)").font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(CourtStyle.teal).frame(width: 25)
                        PlayerAvatar(player: standing.player, size: 40)
                        Text(standing.player.displayName).font(.subheadline.weight(.semibold))
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("\(standing.statistics.wins) " + sp("W", "V")).font(.subheadline.weight(.bold))
                            Text("n=\(standing.statistics.played) · " + percentage(standing.statistics.winRate)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }.buttonStyle(.plain)
            }
        }
    }

    private var pairRankings: some View {
        let pairs = StatisticsEngine.pairs(matches: library.matches, filter: filter)
        return VStack(alignment: .leading, spacing: 16) {
            SectionHeading(title: sp("Pair performance", "Rendimento coppie"))
            if pairs.isEmpty { Text(sp("Associate both partners with player profiles to analyse a pair.", "Associa entrambi i compagni ai profili per analizzare una coppia.")).font(.subheadline).foregroundStyle(.secondary) }
            ForEach(pairs) { pair in
                NavigationLink { PairReviewView(library: library, pair: pair, filter: filter) } label: {
                    HStack {
                        Text(pair.playerIDs.compactMap { id in library.players.first(where: { $0.id == id })?.displayName }.joined(separator: " / ")).font(.subheadline.weight(.semibold))
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("\(pair.statistics.wins)–\(pair.statistics.losses)").font(.subheadline.weight(.bold))
                            Text("n=\(pair.statistics.played) · " + percentage(pair.statistics.winRate)).font(.caption).foregroundStyle(.secondary)
                        }
                    }.padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 18))
                }.buttonStyle(.plain)
            }
        }
    }
}

struct StatisticMatchList: View {
    let library: LibraryModel
    let ids: [UUID]
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                ForEach(library.sortedMatches.filter { ids.contains($0.id) }) { match in
                    NavigationLink { MatchReviewView(library: library, matchID: match.id) } label: { MatchScoreboard(match: match, compact: true) }.buttonStyle(.plain)
                }
            }.padding(20)
        }.background(CourtStyle.background).navigationTitle(sp("Source matches", "Partite di origine"))
    }
}

struct PairReviewView: View {
    let library: LibraryModel
    let pair: PairStatistics
    let filter: StatisticsFilter
    @State private var opponentPairID: String?
    private var candidates: [PairStatistics] { StatisticsEngine.pairs(matches: library.matches, filter: filter).filter { Set($0.playerIDs).isDisjoint(with: pair.playerIDs) } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                let names = pair.playerIDs.compactMap { id in library.players.first(where: { $0.id == id })?.displayName }.joined(separator: " / ")
                SectionHeading(title: names)
                Picker(sp("Opposing pair", "Coppia avversaria"), selection: $opponentPairID) {
                    Text(sp("All opponents", "Tutti gli avversari")).tag(String?.none)
                    ForEach(candidates) { candidate in
                        Text(candidate.playerIDs.compactMap { id in library.players.first(where: { $0.id == id })?.displayName }.joined(separator: " / ")).tag(Optional(candidate.id))
                    }
                }
                let pairFilter = StatisticsFilter(fromDate: filter.fromDate, toDate: filter.toDate, partnerID: pair.playerIDs[1], opponentID: filter.opponentID, scoringMode: filter.scoringMode, granularity: filter.granularity, source: filter.source)
                let stats = candidates.first(where: { $0.id == opponentPairID }).map { StatisticsEngine.pairHeadToHead(playerIDs: pair.playerIDs, opponentIDs: $0.playerIDs, matches: library.matches, filter: pairFilter) } ?? pair.statistics
                HStack {
                    MetricLine(value: "\(stats.played)", title: sp("Together", "Insieme"))
                    MetricLine(value: "\(stats.wins)–\(stats.losses)", title: sp("Wins / losses", "Vittorie / sconfitte"))
                    MetricLine(value: percentage(stats.winRate), title: sp("Win rate", "Vittorie %"))
                }
                Text("n=\(stats.decided) " + sp("known outcomes", "esiti noti")).font(.caption).foregroundStyle(.secondary)
                RecentFormView(form: stats.recentForm)
                HStack {
                    MetricLine(value: stats.setMatchCount > 0 ? "\(stats.setsWon)–\(stats.setsLost)" : "—", title: sp("Sets won / lost", "Set vinti / persi"))
                    MetricLine(value: stats.gameMatchCount > 0 ? "\(stats.gamesWon)–\(stats.gamesLost)" : "—", title: sp("Games won / lost", "Game vinti / persi"))
                }
                NavigationLink { StatisticMatchList(library: library, ids: stats.matchIDs) } label: { Label(sp("View source matches", "Vedi le partite di origine"), systemImage: "tennisball") }.buttonStyle(.bordered)
            }.padding(20)
        }.background(CourtStyle.background).navigationTitle(sp("Pair analysis", "Analisi coppia")).navigationBarTitleDisplayMode(.inline)
    }
}
