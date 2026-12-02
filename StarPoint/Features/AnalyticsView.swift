import SwiftUI
import Charts

struct AnalyticsView: View {
    let library: LibraryModel
    @State private var area = 0
    @State private var selectedID: UUID?
    @State private var period = 0
    @State private var partnerID: UUID?
    @State private var opponentID: UUID?
    @State private var scoringMode: ScoringMode?
    @State private var granularity: MatchGranularity?
    @State private var source: MatchSource?
    @State private var showsFilters = false
    @State private var showsPlayerEditor = false

    init(library: LibraryModel, playerID: UUID? = nil) {
        self.library = library
        _selectedID = State(initialValue: playerID)
    }

    private var player: Player? { library.players.first { $0.id == selectedID } ?? library.owner ?? library.players.first }
    private var filter: StatisticsFilter {
        StatisticsFilter(fromDate: period > 0 ? Calendar.current.date(byAdding: .day, value: -period, to: Date()) : nil, partnerID: partnerID, opponentID: opponentID, scoringMode: scoringMode, granularity: granularity, source: source)
    }
    private var periodName: String { period == 0 ? sp("All time", "Tutto lo storico") : sp("Last", "Ultimi") + " \(period) " + sp("days", "giorni") }
    private var activeFilters: [String] {
        var values = [String]()
        if let partnerID { values.append(sp("With", "Con") + " " + name(partnerID)) }
        if let opponentID { values.append(sp("Against", "Contro") + " " + name(opponentID)) }
        if let scoringMode { values.append(scoringMode.displayName) }
        if let granularity { values.append(detailName(granularity)) }
        if let source { values.append(sourceName(source)) }
        return values
    }
    private var scope: String { ([periodName] + activeFilters).joined(separator: " · ") }

    var body: some View {
        VStack(spacing: 0) {
            if library.players.isEmpty {
                ContentUnavailableView {
                    Label(sp("Start with a player", "Inizia da un giocatore"), systemImage: "person.crop.circle")
                } description: {
                    Text(sp("Create a profile, then associate it with recorded matches to explore results and estimates.", "Crea un profilo e associalo alle partite registrate per consultare risultati e stime."))
                } actions: {
                    Button { showsPlayerEditor = true } label: {
                        Label(sp("Create my profile", "Crea il mio profilo"), systemImage: "person.badge.plus")
                    }.buttonStyle(.borderedProminent)
                }
            } else {
                Picker(sp("Analysis", "Analisi"), selection: $area) {
                    Text(sp("Results", "Risultati")).tag(0)
                    Text(sp("Estimates", "Stime")).tag(1)
                    Text(sp("Prepare", "Prepara")).tag(2)
                }.pickerStyle(.segmented).padding(.horizontal, 20).padding(.vertical, 12)
                if area == 0 { results }
                else if area == 1 { ScrollView { CompetitiveInsightsView(library: library, embedded: true).padding(20) } }
                else { preparation }
            }
        }
        .background(Theme.background)
        .navigationTitle(sp("Statistics", "Statistiche"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsFilters) { filterSheet }
        .sheet(isPresented: $showsPlayerEditor) {
            NavigationStack { PlayerEditorView(library: library, existing: nil) }.tint(Theme.accent)
        }
        .onChange(of: player?.id) { _, id in
            if partnerID == id { partnerID = nil }
            if opponentID == id { opponentID = nil }
        }
    }

    private var results: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 0) {
                    Menu {
                        Picker(sp("Player", "Giocatore"), selection: Binding(get: { player?.id }, set: { selectedID = $0 })) {
                            ForEach(library.players) { Text($0.displayName).tag(Optional($0.id)) }
                        }
                    } label: {
                        HStack(alignment: .center, spacing: 12) {
                            if let player { PlayerAvatar(player: player, size: 40) }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(sp("Player", "Giocatore")).font(.caption).foregroundStyle(.secondary)
                                Text(player?.displayName ?? sp("Select a player", "Scegli un giocatore")).font(.headline).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                        }.frame(minHeight: 52).contentShape(Rectangle())
                    }
                    .accessibilityLabel(sp("Player", "Giocatore")).accessibilityValue(player?.displayName ?? "")
                    Divider().padding(.vertical, 6)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { periodMenu; Spacer(minLength: 8); filterButton }
                        VStack(alignment: .leading, spacing: 4) { periodMenu; filterButton }
                    }
                    if !activeFilters.isEmpty {
                        HStack(alignment: .firstTextBaseline) {
                            Text(activeFilters.joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary)
                            Spacer()
                            Button(sp("Clear", "Azzera")) { clearFilters() }.font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                                .accessibilityLabel(sp("Clear filters", "Azzera filtri"))
                        }
                    }
                }
                .surfaceCard(padding: 14)
                if let player {
                    let stats = StatisticsEngine.summary(playerID: player.id, matches: library.matches, filter: filter)
                    ObservedResultSummary(stats: stats)
                    if stats.played == 0 {
                        Text(sp("No played matches in this selection. Change the period or filters, or associate this player with a recorded match.", "Nessuna partita giocata nella selezione. Cambia periodo o filtri, oppure associa il giocatore a una partita registrata.")).foregroundStyle(.secondary)
                    }
                    SectionHeading(title: sp("Explore", "Approfondisci"))
                    VStack(spacing: 0) {
                        NavigationLink { ObservedTrendView(library: library, player: player, filter: filter, scope: scope) } label: {
                            AnalysisRoute(title: sp("Results over time", "Risultati nel tempo"), subtitle: sp("Compare months and their match counts", "Confronta mesi e numero di partite"), icon: "chart.bar.xaxis")
                        }
                        Divider()
                        NavigationLink { ObservedRelationshipsView(library: library, player: player, filter: filter, scope: scope, partners: true) } label: {
                            AnalysisRoute(title: sp("With whom do I win?", "Con chi vinco?"), subtitle: sp("Results with each partner", "Risultati con ogni compagno"), icon: "person.2")
                        }
                        Divider()
                        NavigationLink { ObservedRelationshipsView(library: library, player: player, filter: filter, scope: scope, partners: false) } label: {
                            AnalysisRoute(title: sp("Who is hardest to beat?", "Chi è più difficile da battere?"), subtitle: sp("Results against each opponent", "Risultati contro ogni avversario"), icon: "figure.tennis")
                        }
                        Divider()
                        NavigationLink { HeadToHeadView(library: library, firstID: player.id, secondID: opponentID) } label: {
                            AnalysisRoute(title: sp("Head to head", "Testa a testa"), subtitle: sp("Direct record and latest meetings with one player", "Bilancio diretto e ultimi confronti con un giocatore"), icon: "person.line.dotted.person")
                        }
                        Divider()
                        NavigationLink { ObservedDetailView(library: library, player: player, filter: filter, scope: scope) } label: {
                            AnalysisRoute(title: sp("Scores and match details", "Punteggi e dettagli"), subtitle: sp("Sets, games and recorded points", "Set, game e punti registrati"), icon: "list.number")
                        }
                    }.buttonStyle(.plain).background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).strokeBorder(Theme.line, lineWidth: 0.5))
                    NavigationLink { StatisticMatchList(library: library, ids: stats.matchIDs) } label: {
                        Label(sp("View matches", "Vedi partite") + " (\(stats.played))", systemImage: "tennisball")
                    }.buttonStyle(.bordered)
                } else {
                    ContentUnavailableView(sp("Start with a player", "Inizia da un giocatore"), systemImage: "person", description: Text(sp("Add a profile in Players and associate it with your matches.", "Aggiungi un profilo in Giocatori e associalo alle partite.")))
                }
                NavigationLink { ObservedComparisonsView(library: library, filter: filter, scope: scope) } label: {
                    AnalysisRoute(title: sp("Compare results", "Confronta risultati"), subtitle: sp("Players and pairs in this selection", "Giocatori e coppie nella selezione"), icon: "list.bullet.rectangle")
                }.buttonStyle(.plain).background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                Text(sp("These are recorded results. For strength adjusted for partners and opponents, open Estimates.", "Qui trovi i risultati registrati. Per la forza stimata tenendo conto di compagni e avversari, apri Stime.")).font(.caption).foregroundStyle(.secondary)
            }.padding(20)
        }
    }

    private var preparation: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(sp("Prepare a balanced match", "Prepara una partita equilibrata")).font(.title2.weight(.bold))
                Text(sp("Choose four players, compare the three pairings and save the one you want to play.", "Scegli quattro giocatori, confronta le tre formazioni e salva quella con cui vuoi giocare."))
                NavigationLink { MatchBalanceView(library: library) } label: {
                    Label(sp("Choose players", "Scegli i giocatori"), systemImage: "sportscourt").frame(maxWidth: .infinity)
                }.buttonStyle(CourtButtonStyle())
                Text(sp("Win probabilities use all eligible results. The filters in Results do not apply here. A planned match counts as played only after a result is recorded.", "Le probabilità usano tutto lo storico idoneo. I filtri di Risultati non si applicano qui. Una partita pianificata conta come giocata solo dopo aver registrato un risultato.")).font(.subheadline).foregroundStyle(.secondary)
            }.padding(20)
        }
    }

    private var periodMenu: some View {
        Menu {
            Picker(sp("Period", "Periodo"), selection: $period) {
                Text(sp("All time", "Tutto lo storico")).tag(0)
                Text(sp("30 days", "30 giorni")).tag(30)
                Text(sp("90 days", "90 giorni")).tag(90)
                Text(sp("365 days", "365 giorni")).tag(365)
            }
        } label: {
            Label(periodName, systemImage: "calendar").font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }
        .accessibilityLabel(sp("Period", "Periodo")).accessibilityValue(periodName)
    }

    private var filterButton: some View {
        Button { showsFilters = true } label: {
            Label(activeFilters.isEmpty ? sp("Filter", "Filtra") : sp("Filters", "Filtri") + " (\(activeFilters.count))", systemImage: "line.3.horizontal.decrease")
                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }
    }

    private var filterSheet: some View {
        NavigationStack {
            Form {
                Section {
                    registryPicker(sp("Partner", "Compagno"), selection: $partnerID)
                    registryPicker(sp("Opponent", "Avversario"), selection: $opponentID)
                    Picker(sp("Scoring mode", "Modalità punteggio"), selection: $scoringMode) {
                        Text(sp("All", "Tutte")).tag(ScoringMode?.none)
                        ForEach(ScoringMode.allCases, id: \.self) { Text($0.displayName).tag(Optional($0)) }
                    }
                    Picker(sp("Recorded detail", "Dettaglio registrato"), selection: $granularity) {
                        Text(sp("All", "Tutti")).tag(MatchGranularity?.none)
                        ForEach([MatchGranularity.outcome, .sets, .points], id: \.self) { Text(detailName($0)).tag(Optional($0)) }
                    }
                    Picker(sp("Source", "Provenienza"), selection: $source) {
                        Text(sp("All", "Tutte")).tag(MatchSource?.none)
                        ForEach(MatchSource.allCases, id: \.self) { Text(sourceName($0)).tag(Optional($0)) }
                    }
                } footer: { Text(sp("Applies to recorded results and their detail pages, including player and pair comparisons. Estimates and predictions use the full eligible archive.", "Si applica ai risultati registrati e ai loro approfondimenti, inclusi confronti tra giocatori e coppie. Stime e previsioni usano tutto lo storico idoneo.")) }
                Section { Button(sp("Clear filters", "Azzera filtri")) { clearFilters() } }
            }.navigationTitle(sp("Result filters", "Filtri risultati")).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button(sp("Done", "Fine")) { showsFilters = false } } }
        }.tint(Theme.accent)
    }
    private func registryPicker(_ title: String, selection: Binding<UUID?>) -> some View {
        Picker(title, selection: selection) {
            Text(sp("Any", "Qualsiasi")).tag(UUID?.none)
            ForEach(library.players.filter { $0.id != player?.id }) { Text($0.displayName).tag(Optional($0.id)) }
        }
    }
    private func clearFilters() { partnerID = nil; opponentID = nil; scoringMode = nil; granularity = nil; source = nil }
    private func name(_ id: UUID) -> String { library.players.first { $0.id == id }?.displayName ?? "—" }
    private func detailName(_ value: MatchGranularity) -> String {
        switch value { case .outcome: return sp("Outcome only", "Solo esito"); case .sets: return sp("Set scores", "Risultati set"); case .points: return sp("Point history", "Cronologia punti") }
    }
    private func sourceName(_ value: MatchSource) -> String {
        switch value { case .watch: return "Apple Watch"; case .manual: return sp("Manual", "Manuale"); case .legacy: return sp("Legacy", "Storico precedente"); case .imported: return sp("Imported", "Importazione") }
    }
}

private struct AnalysisRoute: View {
    let title: String
    let subtitle: String
    let icon: String
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                .frame(width: 34, height: 34).background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }.padding(16).frame(minHeight: 60).contentShape(Rectangle())
    }
}

private struct ObservedScope: View {
    let playerName: String?
    let scope: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let playerName { Text(playerName).font(.scoreboard(.title3, weight: .bold)) }
            Label(scope, systemImage: "line.3.horizontal.decrease.circle").font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

private struct ObservedResultSummary: View {
    let stats: PlayerStatistics
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(sp("Win rate", "Percentuale di vittorie")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Text(matchCount(stats.played)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(percentage(stats.winRate)).font(.scoreboard(.largeTitle, weight: .black)).monospacedDigit().foregroundStyle(Theme.lime)
                    .accessibilityLabel(sp("Win rate", "Percentuale di vittorie")).accessibilityValue(percentage(stats.winRate))
                Text(observedWins(stats)).font(.subheadline.weight(.semibold))
            }
            if stats.decided > 0 { ResultSplitBar(wins: stats.wins, draws: stats.draws, losses: stats.losses) }
            if stats.interrupted > 0 {
                Label(sp("Interrupted", "Interrotte") + ": \(stats.interrupted), " + sp("excluded from the percentage", "escluse dalla percentuale"), systemImage: "pause.circle").font(.caption).foregroundStyle(.secondary)
            }
            if stats.completed > stats.decided {
                Label(sp("Unknown outcome", "Esito non noto") + ": \(stats.completed - stats.decided), " + sp("excluded from the percentage", "escluse dalla percentuale"), systemImage: "questionmark.circle").font(.caption).foregroundStyle(.secondary)
            }
            if !stats.recentForm.isEmpty {
                Divider().overlay(Color.white.opacity(0.15))
                Text(sp("Latest results", "Ultimi risultati")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                RecentFormView(form: stats.recentForm)
            }
        }.nightPanel()
    }
}

/// One row of a ranked or listed comparison: name, rate with denominator, sample note.
private struct RateRow: View {
    let title: String
    let stats: PlayerStatistics
    var rank: Int? = nil
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if let rank {
                Text("\(rank)").font(.scoreboard(.subheadline, weight: .heavy)).monospacedDigit().foregroundStyle(.secondary).frame(minWidth: 22)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.headline).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    Text(percentage(stats.winRate)).font(.scoreboard(.title3, weight: .heavy)).monospacedDigit()
                }
                RateBar(wins: stats.wins, total: stats.decided)
                Text(sampleNote).font(.caption).foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .surfaceCard()
        .accessibilityElement(children: .combine)
    }
    private var sampleNote: String {
        var parts = [matchCount(stats.played)]
        if stats.losses > 0 || stats.draws > 0 { parts.append(observedLossesAndDraws(stats)) }
        if stats.decided > 0 && stats.decided < 5 { parts.append(sp("small sample", "campione piccolo")) }
        return parts.joined(separator: ", ")
    }
}

private struct ObservedRelationshipsView: View {
    let library: LibraryModel
    let player: Player
    let filter: StatisticsFilter
    let scope: String
    let partners: Bool
    @State private var byRate = false
    private var entries: [RelationshipStatistics] {
        let values = partners ? StatisticsEngine.partners(playerID: player.id, matches: library.matches, filter: filter) : StatisticsEngine.opponents(playerID: player.id, matches: library.matches, filter: filter)
        return byRate ? values.sorted {
            if $0.winRate == $1.winRate { return $0.played > $1.played }
            if partners { return ($0.winRate ?? -1) > ($1.winRate ?? -1) }
            return ($0.winRate ?? 2) < ($1.winRate ?? 2)
        } : values
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ObservedScope(playerName: player.displayName, scope: scope)
                Picker(sp("Order", "Ordine"), selection: $byRate) {
                    Text(sp("Most played", "Più partite")).tag(false)
                    Text(partners ? sp("Most wins %", "Più vittorie %") : sp("Fewest wins %", "Meno vittorie %")).tag(true)
                }.pickerStyle(.segmented)
                Text(partners ? sp("Results together, without adjusting for opponents. A high percentage over few matches is weak evidence.", "Risultati insieme, senza correzione per gli avversari. Una percentuale alta su poche partite è un'indicazione debole.") : sp("Your wins against each opponent, across the recorded pairings. Compare match counts before judging difficulty.", "Le tue vittorie contro ogni avversario, nelle formazioni registrate. Confronta il numero di partite prima di valutarne la difficoltà.")).font(.subheadline).foregroundStyle(.secondary)
                if entries.isEmpty { ContentUnavailableView(sp("No results in this selection", "Nessun risultato nella selezione"), systemImage: "person.2") }
                ForEach(entries) { entry in
                    NavigationLink { StatisticMatchList(library: library, ids: entry.statistics.matchIDs) } label: {
                        RateRow(title: library.players.first { $0.id == entry.playerID }?.displayName ?? "—", stats: entry.statistics)
                    }.buttonStyle(.plain)
                }
            }.padding(20)
        }.background(Theme.background).navigationTitle(partners ? sp("Partners", "Compagni") : sp("Opponents", "Avversari")).navigationBarTitleDisplayMode(.inline)
    }
}

private struct ObservedTrendView: View {
    let library: LibraryModel
    let player: Player
    let filter: StatisticsFilter
    let scope: String
    private var selected: [CompletedMatch] { StatisticsEngine.matches(playerID: player.id, matches: library.matches, filter: filter) }
    private var uncertain: [CompletedMatch] { selected.filter { $0.importMetadata?.chronologyUncertain == true } }
    private var periods: [PerformancePeriod] { StatisticsEngine.confirmedTrend(playerID: player.id, matches: library.matches, filter: filter) }
    private var resultKinds: [String] { [sp("Wins", "Vittorie"), sp("Losses", "Sconfitte"), sp("Draws", "Pareggi")] }
    private var monthBars: [MonthBar] {
        periods.flatMap { period in
            [MonthBar(date: period.date, kind: resultKinds[0], count: period.statistics.wins),
             MonthBar(date: period.date, kind: resultKinds[1], count: period.statistics.losses),
             MonthBar(date: period.date, kind: resultKinds[2], count: period.statistics.draws)].filter { $0.count > 0 }
        }
    }
    private struct MonthBar: Identifiable {
        let date: Date
        let kind: String
        let count: Int
        var id: String { "\(date.timeIntervalSince1970)-\(kind)" }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ObservedScope(playerName: player.displayName, scope: scope)
                Text(sp("Compare results, not just match volume. Different partners and opponents can change your win rate.", "Confronta i risultati, oltre al numero di partite. Compagni e avversari diversi possono cambiare la percentuale di vittorie.")).font(.subheadline).foregroundStyle(.secondary)
                if !uncertain.isEmpty {
                    NavigationLink { StatisticMatchList(library: library, ids: uncertain.map(\.id)) } label: {
                        Label(sp("Review dates", "Verifica le date") + " (\(uncertain.count))", systemImage: "calendar.badge.exclamationmark")
                    }.buttonStyle(.bordered)
                    Text(sp("These matches remain in overall results but are excluded from this timeline.", "Queste partite restano nei risultati complessivi ma sono escluse da questo andamento.")).font(.caption).foregroundStyle(.secondary)
                }
                if periods.isEmpty { ContentUnavailableView(sp("No confirmed timeline", "Nessun andamento con date confermate"), systemImage: "calendar") }
                else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(sp("Wins and losses by month", "Vittorie e sconfitte per mese")).font(.headline)
                        Chart(monthBars) { bar in
                            BarMark(x: .value(sp("Month", "Mese"), bar.date, unit: .month), y: .value(sp("Matches", "Partite"), bar.count))
                                .foregroundStyle(by: .value(sp("Result", "Esito"), bar.kind))
                        }
                        .chartForegroundStyleScale(domain: resultKinds, range: [Theme.win, Theme.loss, Theme.neutral])
                        .chartLegend(position: .top, alignment: .leading)
                        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
                        .chartXAxis { AxisMarks(values: .stride(by: .month)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.narrow).locale(appLocale)) } }
                        .frame(height: 180)
                        .accessibilityLabel(sp("Wins and losses by month. Exact results follow.", "Vittorie e sconfitte per mese. Seguono i risultati esatti."))
                        Text(sp("Bar height: matches with a known outcome in the month.", "Altezza della barra: partite con esito noto nel mese.")).font(.caption).foregroundStyle(.secondary)
                    }.surfaceCard()
                    SectionHeading(title: sp("Month by month", "Mese per mese"))
                    ForEach(periods.reversed()) { item in
                        NavigationLink { StatisticMatchList(library: library, ids: item.statistics.matchIDs) } label: {
                            RateRow(title: item.date.formatted(.dateTime.month(.wide).year().locale(appLocale)).capitalized(with: appLocale), stats: item.statistics)
                        }.buttonStyle(.plain)
                    }
                }
                NavigationLink { PlayerRatingDetail(library: library, playerID: player.id) } label: {
                    AnalysisRoute(title: sp("Estimated strength over time", "Forza stimata nel tempo"), subtitle: sp("All eligible history · result filters do not apply", "Tutto lo storico idoneo · senza i filtri dei risultati"), icon: "chart.xyaxis.line")
                }.buttonStyle(.plain).background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            }.padding(20)
        }.background(Theme.background).navigationTitle(sp("Results over time", "Risultati nel tempo")).navigationBarTitleDisplayMode(.inline)
    }
}

private struct ObservedDetailView: View {
    let library: LibraryModel
    let player: Player
    let filter: StatisticsFilter
    let scope: String
    var body: some View {
        let stats = StatisticsEngine.summary(playerID: player.id, matches: library.matches, filter: filter)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ObservedScope(playerName: player.displayName, scope: scope)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10, alignment: .top)], alignment: .leading, spacing: 10) {
                    StatTile(value: stats.setMatchCount > 0 ? "\(stats.setsWon)–\(stats.setsLost)" : "—", title: sp("Sets won–lost", "Set vinti–persi"), footnote: coverage(stats.setMatchCount))
                    StatTile(value: stats.gameMatchCount > 0 ? "\(stats.gamesWon)–\(stats.gamesLost)" : "—", title: sp("Games won–lost", "Game vinti–persi"), footnote: coverage(stats.gameMatchCount))
                    StatTile(value: percentage(stats.pointWinRate), title: sp("Points won", "Punti vinti"), footnote: stats.pointMatchCount > 0 ? "\(stats.pointsWon)/\(stats.pointsWon + stats.pointsLost) " + sp("points in", "punti in") + " " + matchCount(stats.pointMatchCount) : coverage(0))
                    StatTile(value: stats.averageDuration.map(minutesText) ?? "—", title: sp("Average duration", "Durata media"), footnote: coverage(stats.durationMatchCount))
                    if stats.decided > 0 {
                        StatTile(value: "\(stats.currentWinStreak)", title: sp("Current win streak", "Serie di vittorie attuale"), footnote: matchCount(stats.decided) + " " + sp("with outcome", "con esito"))
                        StatTile(value: "\(stats.bestWinStreak)", title: sp("Best win streak", "Migliore serie di vittorie"), footnote: matchCount(stats.decided) + " " + sp("with outcome", "con esito"))
                    }
                    if stats.firstSetsPlayed > 0 {
                        StatTile(value: "\(stats.comebackWins)", title: sp("Wins after losing set 1", "Vittorie dopo aver perso il 1° set"), footnote: matchCount(stats.firstSetsPlayed) + ", " + sp("first set known", "primo set noto"))
                    }
                    if stats.pointMatchCount > 0 {
                        StatTile(value: stats.decidingPointsPlayed > 0 ? "\(stats.decidingPointsWon)/\(stats.decidingPointsPlayed)" : "—", title: sp("Deciding points won", "Punti decisivi vinti"), footnote: coverage(stats.pointMatchCount))
                        StatTile(value: "\(stats.bestPointStreak)", title: sp("Best point streak", "Migliore serie di punti"), footnote: coverage(stats.pointMatchCount))
                    }
                }
                NavigationLink { StatisticMatchList(library: library, ids: stats.matchIDs) } label: { Label(sp("View source matches", "Vedi le partite di origine"), systemImage: "tennisball") }.buttonStyle(.bordered)
            }.padding(20)
        }.background(Theme.background).navigationTitle(sp("Scores and details", "Punteggi e dettagli")).navigationBarTitleDisplayMode(.inline)
    }
    private func coverage(_ count: Int) -> String {
        count == 0 ? sp("Not recorded", "Non registrato") : sp("Recorded in", "Registrato in") + " " + matchCount(count)
    }
}

private struct ObservedComparisonsView: View {
    let library: LibraryModel
    let filter: StatisticsFilter
    let scope: String
    @State private var pairs = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ObservedScope(playerName: nil, scope: scope)
                Picker(sp("Compare", "Confronta"), selection: $pairs) {
                    Text(sp("Players", "Giocatori")).tag(false)
                    Text(sp("Pairs", "Coppie")).tag(true)
                }.pickerStyle(.segmented)
                if !pairs {
                    NavigationLink { ObservedTwoPlayersView(library: library, filter: filter, scope: scope) } label: {
                        Label(sp("Compare two players", "Confronta due giocatori"), systemImage: "person.2")
                    }.buttonStyle(.bordered)
                }
                Text(sp("Ordered by recorded wins. These results do not adjust for opponents or establish a strength ranking.", "Ordine per vittorie registrate. Questi risultati non tengono conto della forza degli avversari e non stabiliscono una graduatoria di forza.")).font(.subheadline).foregroundStyle(.secondary)
                if pairs {
                    let values = StatisticsEngine.pairs(matches: library.matches, filter: filter)
                    if values.isEmpty { empty }
                    ForEach(Array(values.enumerated()), id: \.element.id) { index, pair in
                        NavigationLink { PairReviewView(library: library, pair: pair, filter: filter, scope: scope) } label: {
                            RateRow(title: pair.playerIDs.compactMap { id in library.players.first { $0.id == id }?.displayName }.joined(separator: " + "), stats: pair.statistics, rank: index + 1)
                        }.buttonStyle(.plain)
                    }
                } else {
                    let values = StatisticsEngine.leaderboard(players: library.players, matches: library.matches, filter: filter)
                    if values.isEmpty { empty }
                    ForEach(Array(values.enumerated()), id: \.element.id) { index, value in
                        NavigationLink { ObservedPlayerResultView(library: library, player: value.player, filter: filter, scope: scope) } label: {
                            RateRow(title: value.player.displayName, stats: value.statistics, rank: index + 1)
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(20)
        }.background(Theme.background).navigationTitle(sp("Compare results", "Confronta risultati")).navigationBarTitleDisplayMode(.inline)
    }
    private var empty: some View { ContentUnavailableView(sp("No results in this selection", "Nessun risultato nella selezione"), systemImage: "list.bullet") }
}

private struct ObservedTwoPlayersView: View {
    let library: LibraryModel
    let filter: StatisticsFilter
    let scope: String
    @State private var firstID: UUID?
    @State private var secondID: UUID?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ObservedScope(playerName: nil, scope: scope)
                selection(sp("First player", "Primo giocatore"), value: $firstID, excluding: secondID)
                selection(sp("Second player", "Secondo giocatore"), value: $secondID, excluding: firstID)
                if let firstID, let secondID {
                    Text(sp("Each player is compared across their own results in this selection. This is not a head-to-head or a rating comparison.", "Ogni giocatore è confrontato sui propri risultati nella selezione. Non è un confronto diretto né un confronto di rating.")).font(.subheadline).foregroundStyle(.secondary)
                    ForEach([firstID, secondID], id: \.self) { id in
                        let stats = StatisticsEngine.summary(playerID: id, matches: library.matches, filter: filter)
                        VStack(alignment: .leading, spacing: 12) {
                            Text(library.players.first { $0.id == id }?.displayName ?? "—").font(.title3.weight(.bold))
                            ObservedResultSummary(stats: stats)
                            NavigationLink { StatisticMatchList(library: library, ids: stats.matchIDs) } label: {
                                Label(sp("View source matches", "Vedi le partite di origine"), systemImage: "tennisball")
                            }.buttonStyle(.bordered)
                        }
                    }
                } else {
                    Text(sp("Choose two distinct profiles to compare their recorded results and sample sizes.", "Scegli due profili distinti per confrontare risultati registrati e numero di partite.")).foregroundStyle(.secondary)
                }
            }.padding(20)
        }.background(Theme.background).navigationTitle(sp("Compare players", "Confronta giocatori")).navigationBarTitleDisplayMode(.inline)
    }
    private func selection(_ title: String, value: Binding<UUID?>, excluding: UUID?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Menu {
                Picker(title, selection: value) {
                    Text(sp("Select", "Scegli")).tag(UUID?.none)
                    ForEach(library.players.filter { $0.id != excluding }) { Text($0.displayName).tag(Optional($0.id)) }
                }
            } label: {
                HStack(alignment: .top) {
                    Text(library.players.first { $0.id == value.wrappedValue }?.displayName ?? sp("Select", "Scegli")).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.caption)
                }.frame(minHeight: 44).contentShape(Rectangle())
            }
        }
    }
}

private struct ObservedPlayerResultView: View {
    let library: LibraryModel
    let player: Player
    let filter: StatisticsFilter
    let scope: String
    var body: some View {
        let stats = StatisticsEngine.summary(playerID: player.id, matches: library.matches, filter: filter)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ObservedScope(playerName: player.displayName, scope: scope)
                ObservedResultSummary(stats: stats)
                NavigationLink { StatisticMatchList(library: library, ids: stats.matchIDs) } label: { Label(sp("View source matches", "Vedi le partite di origine"), systemImage: "tennisball") }.buttonStyle(.bordered)
                NavigationLink { PlayerProfileView(library: library, playerID: player.id) } label: { Label(sp("Full player profile · all time", "Profilo completo · tutto lo storico"), systemImage: "person.crop.circle") }.buttonStyle(.bordered)
            }.padding(20)
        }.background(Theme.background).navigationTitle(sp("Player results", "Risultati giocatore")).navigationBarTitleDisplayMode(.inline)
    }
}

struct StatisticMatchList: View {
    let library: LibraryModel
    let ids: [UUID]
    var body: some View {
        let matches = library.sortedMatches.filter { ids.contains($0.id) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                Text(matchCount(matches.count)).font(.subheadline).foregroundStyle(.secondary)
                if matches.isEmpty { ContentUnavailableView(sp("No matches in this selection", "Nessuna partita nella selezione"), systemImage: "tennisball") }
                ForEach(matches) { match in
                    NavigationLink { MatchReviewView(library: library, matchID: match.id) } label: { MatchScoreboard(match: match, compact: true, perspectivePlayerID: library.owner?.id) }.buttonStyle(.plain)
                }
            }.padding(20)
        }.background(Theme.background).navigationTitle(sp("Source matches", "Partite di origine")).navigationBarTitleDisplayMode(.inline)
    }
}

struct PairReviewView: View {
    let library: LibraryModel
    let pair: PairStatistics
    let filter: StatisticsFilter
    var scope: String? = nil
    @State private var opponentPairID: String?
    private var candidates: [PairStatistics] { StatisticsEngine.pairs(matches: library.matches, filter: filter).filter { Set($0.playerIDs).isDisjoint(with: pair.playerIDs) } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                let names = pair.playerIDs.compactMap { id in library.players.first(where: { $0.id == id })?.displayName }.joined(separator: " + ")
                Text(names).font(.scoreboard(.title3, weight: .bold))
                if let scope { Text(scope).font(.subheadline).foregroundStyle(.secondary) }
                Text(sp("Opposing pair", "Coppia avversaria")).font(.caption).foregroundStyle(.secondary)
                Picker(sp("Opposing pair", "Coppia avversaria"), selection: $opponentPairID) {
                    Text(sp("All opponents", "Tutti gli avversari")).tag(String?.none)
                    ForEach(candidates) { candidate in
                        Text(candidate.playerIDs.compactMap { id in library.players.first(where: { $0.id == id })?.displayName }.joined(separator: " + ")).tag(Optional(candidate.id))
                    }
                }.pickerStyle(.menu)
                let pairFilter = StatisticsFilter(fromDate: filter.fromDate, toDate: filter.toDate, partnerID: pair.playerIDs[1], opponentID: filter.opponentID, scoringMode: filter.scoringMode, granularity: filter.granularity, source: filter.source)
                let stats = candidates.first(where: { $0.id == opponentPairID }).map { StatisticsEngine.pairHeadToHead(playerIDs: pair.playerIDs, opponentIDs: $0.playerIDs, matches: library.matches, filter: pairFilter) } ?? StatisticsEngine.pairs(matches: library.matches, filter: filter).first { $0.id == pair.id }?.statistics ?? PlayerStatistics()
                ObservedResultSummary(stats: stats)
                HStack(alignment: .top, spacing: 10) {
                    StatTile(value: stats.setMatchCount > 0 ? "\(stats.setsWon)–\(stats.setsLost)" : "—", title: sp("Sets won–lost", "Set vinti–persi"), footnote: sp("Recorded in", "Registrati in") + " " + matchCount(stats.setMatchCount))
                    StatTile(value: stats.gameMatchCount > 0 ? "\(stats.gamesWon)–\(stats.gamesLost)" : "—", title: sp("Games won–lost", "Game vinti–persi"), footnote: sp("Recorded in", "Registrati in") + " " + matchCount(stats.gameMatchCount))
                }
                NavigationLink { StatisticMatchList(library: library, ids: stats.matchIDs) } label: { Label(sp("View source matches", "Vedi le partite di origine"), systemImage: "tennisball") }.buttonStyle(.bordered)
            }.padding(20)
        }.background(Theme.background).navigationTitle(sp("Pair results", "Risultati coppia")).navigationBarTitleDisplayMode(.inline)
    }
}

private func observedWins(_ stats: PlayerStatistics) -> String {
    let wins = stats.wins == 1 ? sp("1 win", "1 vittoria") : "\(stats.wins) " + sp("wins", "vittorie")
    let outcomes = stats.decided == 1 ? sp("1 known outcome", "1 esito noto") : "\(stats.decided) " + sp("known outcomes", "esiti noti")
    return wins + sp(" from ", " su ") + outcomes
}

private func observedLossesAndDraws(_ stats: PlayerStatistics) -> String {
    let losses = stats.losses == 1 ? sp("1 loss", "1 sconfitta") : "\(stats.losses) " + sp("losses", "sconfitte")
    let draws = stats.draws == 1 ? sp("1 draw", "1 pareggio") : "\(stats.draws) " + sp("draws", "pareggi")
    return losses + " · " + draws
}
