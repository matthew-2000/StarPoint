import SwiftUI
import Charts

struct CompetitivePortal: View {
    let library: LibraryModel
    var body: some View {
        VStack(spacing: 0) {
            NavigationLink { CompetitiveInsightsView(library: library) } label: {
                entry(sp("Player & pair ratings", "Rating giocatori e coppie"), icon: "chart.xyaxis.line")
            }
            Divider().padding(.leading, 46)
            NavigationLink { MatchBalanceView(library: library) } label: {
                entry(sp("Balance a match", "Equilibra una partita"), icon: "sportscourt")
            }
        }.buttonStyle(.plain).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
    }
    private func entry(_ title: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(CourtStyle.teal).frame(width: 22)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }.padding(16).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).contentShape(Rectangle())
    }
}

struct PlayerCompetitiveCard: View {
    let library: LibraryModel
    let playerID: UUID
    var showsHistory = true
    var body: some View {
        if let rating = library.competitive.player(playerID) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text(sp("Estimated rating", "Rating stimato")).font(.subheadline.weight(.semibold)).foregroundStyle(CourtStyle.teal)
                    Spacer()
                    Text(rating.provisional ? sp("Provisional", "Provvisorio") : sp("Estimate", "Stima")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                if rating.matches == 0 {
                    Text(sp("No rating evidence yet", "Nessuna evidenza per il rating")).font(.headline)
                    Text(sp("Record a decisive doubles result with four identified players. The starting reference of 1500 is not an observed level.", "Registra un risultato di doppio decisivo con quattro giocatori identificati. Il riferimento iniziale di 1500 non è un livello osservato.")).font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Text(ratingNumber(rating.rating)).font(.system(.largeTitle, design: .rounded, weight: .heavy)).monospacedDigit()
                    Text(intervalText(rating.lower, rating.upper)).font(.subheadline).monospacedDigit()
                    Text(matchCount(rating.matches) + " · " + sp("All eligible history", "Tutto lo storico idoneo")).font(.caption).foregroundStyle(.secondary)
                    Text(sp("Local strength estimate, adjusted for partners and opponents. Wider intervals mean less certainty.", "Stima della forza nel gruppo, tenendo conto di compagni e avversari. Un intervallo più ampio indica più incertezza.")).font(.caption).foregroundStyle(.secondary)
                    if showsHistory {
                        if !rating.history.isEmpty { ratingChart(rating.history) }
                        let pending = library.matches.filter { match in
                            match.importMetadata?.chronologyUncertain == true && match.participants.contains { $0.playerID == playerID }
                        }
                        if !pending.isEmpty {
                            NavigationLink { StatisticMatchList(library: library, ids: pending.map(\.id)) } label: {
                                Label(sp("Dates to review", "Date da verificare") + " · " + matchCount(pending.count), systemImage: "calendar.badge.exclamationmark")
                            }.font(.subheadline).buttonStyle(.bordered)
                        } else if rating.history.isEmpty {
                            Text(sp("No confirmed timeline available.", "Nessuna cronologia confermata disponibile.")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }.padding(20).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 24))
        }
    }
    private func ratingChart(_ history: [RatingHistoryPoint]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(sp("How the evidence changed", "Come cambiano le evidenze")).font(.subheadline.weight(.semibold))
            Chart(Array(history.enumerated()), id: \.offset) { _, point in
                AreaMark(x: .value(sp("Date", "Data"), point.date), yStart: .value(sp("Lower 95%", "Limite inferiore 95%"), point.lower), yEnd: .value(sp("Upper 95%", "Limite superiore 95%"), point.upper)).foregroundStyle(CourtStyle.teal.opacity(0.13))
                LineMark(x: .value(sp("Date", "Data"), point.date), y: .value("Rating", point.rating)).foregroundStyle(CourtStyle.teal)
                PointMark(x: .value(sp("Date", "Data"), point.date), y: .value("Rating", point.rating)).symbolSize(14).foregroundStyle(CourtStyle.teal)
            }
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(appLocale)) } }
            .frame(height: 170)
            .accessibilityLabel(sp("Sequential rating estimates with 95 percent uncertainty intervals", "Stime cronologiche del rating con intervalli di incertezza al 95 per cento"))
            Text(sp("Line: rating estimate · band: approximate 95% interval. Each estimate uses only results available by that date. This is changing evidence, not proof of improvement.", "Linea: rating stimato · fascia: intervallo approssimato al 95%. Ogni stima usa solo i risultati disponibili a quella data. Le evidenze cambiano: non è una prova di miglioramento.")).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Current skill estimates use the whole archive; result filters never change these estimates.
struct CompetitiveInsightsView: View {
    let library: LibraryModel
    var embedded = false
    @State private var showsPairs = false

    var body: some View {
        if embedded { content }
        else {
            ScrollView { content.padding(20) }
                .background(CourtStyle.background)
                .navigationTitle(sp("Strength estimates", "Stime di forza"))
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text(sp("Internal rating", "Rating interno")).font(.title2.weight(.bold))
                Text(matchCount(library.competitive.eligibleMatches) + " · " + sp("All eligible history", "Tutto lo storico idoneo")).font(.subheadline.weight(.semibold)).foregroundStyle(CourtStyle.teal)
                Text(sp("Result filters do not apply here. Rating estimates strength within your group, accounting for partners and opponents. It is separate from Playtomic levels.", "Qui non si applicano i filtri dei risultati. Il rating stima la forza nel gruppo tenendo conto di compagni e avversari. È separato dai livelli Playtomic.")).font(.subheadline).foregroundStyle(.secondary)
            }
            NavigationLink { RatingComparisonView(library: library) } label: {
                competitiveRoute(sp("Compare player estimates", "Confronta le stime dei giocatori"), subtitle: sp("Read ratings and uncertainty together", "Leggi insieme rating e incertezza"), icon: "person.2")
            }.buttonStyle(.plain)
            Picker(sp("Estimate type", "Tipo di stima"), selection: $showsPairs) {
                Text(sp("Players", "Giocatori")).tag(false)
                Text(sp("Pairs", "Coppie")).tag(true)
            }.pickerStyle(.segmented)
            Text(sp("Ordered by estimate, not a proven hierarchy. Approximate 95% intervals that overlap do not establish a strength difference.", "Ordine per stima, non una gerarchia accertata. Intervalli approssimati al 95% sovrapposti non dimostrano una differenza di forza.")).font(.caption).foregroundStyle(.secondary)
            if showsPairs { pairEstimates } else { playerEstimates }
            NavigationLink { CompetitiveValidationView(library: library) } label: {
                competitiveRoute(sp("Can I trust the predictions?", "Quanto sono attendibili le previsioni?"), subtitle: sp("Historical checks and missing evidence", "Verifiche storiche e dati mancanti"), icon: "checkmark.shield")
            }.buttonStyle(.plain)
            NavigationLink { CompetitiveMethodView() } label: {
                competitiveRoute(sp("Understand the rating", "Come interpretare il rating"), subtitle: sp("Starting reference, intervals and assumptions", "Riferimento iniziale, intervalli e ipotesi"), icon: "info.circle")
            }.buttonStyle(.plain)
            NavigationLink { MatchBalanceView(library: library) } label: {
                Label(sp("Prepare a balanced match", "Prepara una partita equilibrata"), systemImage: "sportscourt").frame(maxWidth: .infinity, minHeight: 44)
            }.buttonStyle(.borderedProminent)
        }
    }
    private var playerEstimates: some View {
        LazyVStack(spacing: 10) {
            ForEach(library.competitive.players) { entry in
                if let player = library.players.first(where: { $0.id == entry.id }) {
                    NavigationLink { PlayerRatingDetail(library: library, playerID: player.id) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top, spacing: 10) {
                                PlayerAvatar(player: player, size: 36)
                                Text(player.displayName).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
                                Text(entry.matches == 0 ? "—" : ratingNumber(entry.rating)).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                            }
                            Text(matchCount(entry.matches) + (entry.matches > 0 && entry.provisional ? " · " + sp("Provisional estimate", "Stima provvisoria") : "")).font(.caption).foregroundStyle(.secondary)
                            if entry.matches > 0 { Text(intervalText(entry.lower, entry.upper)).font(.caption).foregroundStyle(.secondary).monospacedDigit() }
                            else { Text(sp("No evidence yet", "Nessuna evidenza disponibile")).font(.caption).foregroundStyle(.secondary) }
                        }.padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain)
                }
            }
            if library.competitive.players.isEmpty {
                ContentUnavailableView(sp("No ratings yet", "Nessun rating"), systemImage: "chart.xyaxis.line", description: Text(sp("Add players and completed doubles results.", "Aggiungi giocatori e risultati di doppio completati.")))
            }
        }
    }
    private var pairEstimates: some View {
        LazyVStack(spacing: 10) {
            if library.competitive.pairs.isEmpty {
                ContentUnavailableView(sp("No pair evidence", "Nessuna evidenza sulle coppie"), systemImage: "person.2", description: Text(sp("Complete a decisive doubles match with four identified players.", "Completa una partita di doppio decisiva con quattro giocatori identificati.")))
            }
            ForEach(library.competitive.pairs) { pair in
                NavigationLink { CompetitivePairDetail(library: library, pairID: pair.id) } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 12) {
                            Text(pair.playerIDs.map { competitiveName($0, library: library) }.joined(separator: " + ")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
                            Text(ratingNumber(pair.rating)).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }
                        Text(matchCount(pair.matches) + " · " + (pair.chemistryIdentified ? sp("Specific pair effect: model evidence", "Effetto specifico: evidenza nel modello") : sp("Specific effect uncertain", "Effetto specifico incerto"))).font(.caption).foregroundStyle(.secondary)
                        Text(intervalText(pair.lower, pair.upper)).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                    }.padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
                }.buttonStyle(.plain)
            }
        }
    }
}

struct PlayerRatingDetail: View {
    let library: LibraryModel
    let playerID: UUID
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(competitiveName(playerID, library: library)).font(.title2.weight(.bold))
                Text(sp("All eligible history · result filters do not apply", "Tutto lo storico idoneo · filtri dei risultati non applicati")).font(.caption).foregroundStyle(.secondary)
                PlayerCompetitiveCard(library: library, playerID: playerID)
                Text(sp("1500 is the starting reference. Higher ratings mean greater estimated strength within this group; they are not Playtomic levels.", "1500 è il riferimento iniziale. Un rating più alto indica una maggiore forza stimata nel gruppo; non è un livello Playtomic.")).font(.subheadline).foregroundStyle(.secondary)
                let evidenceIDs = competitiveEvidenceMatches(library).filter { $0.participants.contains { $0.playerID == playerID } }.map(\.id)
                if !evidenceIDs.isEmpty {
                    NavigationLink { StatisticMatchList(library: library, ids: evidenceIDs) } label: {
                        Label(sp("Review rating evidence", "Rivedi le partite del rating") + " · " + matchCount(evidenceIDs.count), systemImage: "tennisball")
                    }.buttonStyle(.bordered)
                }
                NavigationLink { CompetitiveMethodView() } label: {
                    competitiveRoute(sp("Understand the rating", "Come interpretare il rating"), subtitle: sp("Starting reference, intervals and assumptions", "Riferimento iniziale, intervalli e ipotesi"), icon: "info.circle")
                }.buttonStyle(.plain)
                NavigationLink { MatchBalanceView(library: library) } label: {
                    Label(sp("Prepare a balanced match", "Prepara una partita equilibrata"), systemImage: "sportscourt")
                }.buttonStyle(.bordered)
            }.padding(20)
        }.background(CourtStyle.background).navigationTitle(sp("Player rating", "Rating giocatore")).navigationBarTitleDisplayMode(.inline)
    }
}

private struct RatingComparisonView: View {
    let library: LibraryModel
    @State private var firstID: UUID?
    @State private var secondID: UUID?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(sp("All eligible history · result filters do not apply", "Tutto lo storico idoneo · filtri dei risultati non applicati")).font(.caption).foregroundStyle(.secondary)
                PlayerSelectionMenu(title: sp("First player", "Primo giocatore"), players: library.players.filter { $0.id != secondID }, selection: $firstID)
                PlayerSelectionMenu(title: sp("Second player", "Secondo giocatore"), players: library.players.filter { $0.id != firstID }, selection: $secondID)
                if let firstID, let secondID {
                    if let first = library.competitive.player(firstID), let second = library.competitive.player(secondID), first.matches > 0, second.matches > 0 {
                        Text(max(first.lower, second.lower) <= min(first.upper, second.upper) ? sp("The intervals overlap: these estimates do not establish who is stronger.", "Gli intervalli si sovrappongono: queste stime non stabiliscono chi è più forte.") : sp("The intervals are separate. This is evidence under this local model, not a certain ranking.", "Gli intervalli sono separati. È un'evidenza nel modello locale, non una classifica certa.")).font(.subheadline.weight(.semibold))
                    }
                    Text(competitiveName(firstID, library: library)).font(.headline)
                    PlayerCompetitiveCard(library: library, playerID: firstID, showsHistory: false)
                    Text(competitiveName(secondID, library: library)).font(.headline)
                    PlayerCompetitiveCard(library: library, playerID: secondID, showsHistory: false)
                } else {
                    Text(sp("Choose two players to compare their local strength estimates and evidence.", "Scegli due giocatori per confrontare le stime di forza nel gruppo e le evidenze disponibili.")).foregroundStyle(.secondary)
                }
            }.padding(20)
        }.background(CourtStyle.background).navigationTitle(sp("Compare estimates", "Confronta stime")).navigationBarTitleDisplayMode(.inline)
    }
}

private struct CompetitivePairDetail: View {
    let library: LibraryModel
    let pairID: String
    var body: some View {
        ScrollView {
            if let pair = library.competitive.pairs.first(where: { $0.id == pairID }) {
                VStack(alignment: .leading, spacing: 24) {
                    Text(pair.playerIDs.map { competitiveName($0, library: library) }.joined(separator: " + ")).font(.title2.weight(.bold))
                    Text(sp("All eligible history · decisive doubles only", "Tutto lo storico idoneo · solo doppi con esito decisivo")).font(.caption).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 12) {
                        Text(sp("Observed results", "Risultati osservati")).font(.headline)
                        Text(percentage(Double(pair.wins) / Double(max(1, pair.matches)))) .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Text("\(pair.wins) " + sp("wins from", "vittorie su") + " " + matchCount(pair.matches)).font(.subheadline)
                        let sourceIDs = pairSourceIDs(pair)
                        NavigationLink { StatisticMatchList(library: library, ids: sourceIDs) } label: { Label(sp("Review pair matches", "Rivedi le partite della coppia"), systemImage: "tennisball") }
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 12) {
                        Text(sp("Estimated strength", "Forza stimata")).font(.headline)
                        LabeledContent(sp("From individual players", "Dai singoli giocatori"), value: ratingNumber(pair.expectedRating))
                        LabeledContent(sp("Including pair effect", "Con effetto di coppia"), value: ratingNumber(pair.rating))
                        Text(intervalText(pair.lower, pair.upper)).font(.caption).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text(sp("Does this pair add something?", "La coppia rende più dei singoli?" )).font(.headline)
                        LabeledContent(sp("Specific pair effect", "Effetto specifico di coppia"), value: signedRating(pair.chemistry))
                        Text(intervalText(pair.chemistryLower, pair.chemistryUpper)).font(.subheadline).monospacedDigit()
                        Text(pair.chemistryIdentified ? sp("The interval excludes zero: evidence of a specific effect under this model. It does not establish a causal chemistry effect.", "L'intervallo esclude zero: evidenza di un effetto specifico secondo il modello. Non dimostra un'intesa causale.") : sp("The interval includes zero. The results do not separate a specific pair effect from the players' strength with enough certainty.", "L'intervallo include zero. I risultati non permettono di distinguere con sufficiente certezza un effetto specifico dalla forza dei giocatori.")).font(.subheadline).foregroundStyle(.secondary)
                        Text(sp("This decomposition depends on the model's starting assumptions and the partnerships in your archive.", "Questa distinzione dipende dalle ipotesi iniziali del modello e dagli abbinamenti presenti nello storico.")).font(.caption).foregroundStyle(.secondary)
                    }
                    NavigationLink { MatchBalanceView(library: library) } label: { Label(sp("Prepare a balanced match", "Prepara una partita equilibrata"), systemImage: "sportscourt") }.buttonStyle(.bordered)
                }.padding(20)
            }
        }.background(CourtStyle.background).navigationTitle(sp("Pair analysis", "Analisi coppia")).navigationBarTitleDisplayMode(.inline)
    }
    private func pairSourceIDs(_ pair: CompetitivePairRating) -> [UUID] {
        let pairSet = Set(pair.playerIDs)
        return competitiveEvidenceMatches(library).filter { match in
            [Team.teamA, .teamB].contains { team in Set(match.participants.filter { $0.team == team }.compactMap(\.playerID)) == pairSet }
        }.map(\.id)
    }
}

private struct CompetitiveValidationView: View {
    let library: LibraryModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                let check = library.competitive.validation
                Text(sp("Predictions tested before the result", "Previsioni verificate prima del risultato")).font(.title2.weight(.bold))
                Text(sp("Each historical prediction uses only earlier confirmed results. Current ratings use more data and are not this test.", "Ogni previsione storica usa solo risultati precedenti confermati. Il rating attuale usa più dati e non è questa verifica.")).font(.subheadline).foregroundStyle(.secondary)
                if check.matches > 0 {
                    Text(matchCount(check.matches) + " · " + sp("historical predictions", "previsioni storiche")).font(.headline)
                    Text(sp("Lower error is better. Compare with always predicting 50% for either team.", "Un errore più basso è migliore. Il confronto è con una previsione sempre al 50% per entrambe le squadre.")).font(.subheadline)
                    VStack(alignment: .leading, spacing: 14) {
                        validationMetric("Brier", value: check.brierScore, baseline: check.baselineBrier ?? 0.25)
                        Divider()
                        validationMetric("Log loss", value: check.logLoss, baseline: check.baselineLogLoss ?? log(2))
                    }.padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
                    Text(sp("These checks describe this archive. Small or selected samples do not establish reliable predictions for other groups.", "Queste verifiche descrivono questo storico. Campioni piccoli o selezionati non dimostrano previsioni affidabili per altri gruppi.")).font(.caption).foregroundStyle(.secondary)
                } else {
                    ContentUnavailableView(sp("No historical check yet", "Nessuna verifica storica disponibile"), systemImage: "checkmark.shield", description: Text(sp("Earlier confirmed results are needed before a later match can be tested.", "Servono risultati precedenti confermati prima di poter verificare una partita successiva.")))
                }
                let pending = library.matches.filter { $0.importMetadata?.chronologyUncertain == true }.map(\.id)
                if check.chronologyExcluded > 0 {
                    Text(matchCount(check.chronologyExcluded) + " · " + sp("excluded from temporal checks", "escluse dalle verifiche temporali")).font(.subheadline.weight(.semibold))
                    if !pending.isEmpty {
                        NavigationLink { StatisticMatchList(library: library, ids: pending) } label: { Label(sp("Review dates", "Verifica le date"), systemImage: "calendar.badge.exclamationmark") }.buttonStyle(.bordered)
                    }
                }
                if library.competitive.excludedMatches > 0 {
                    Text("\(library.competitive.excludedMatches) " + sp("archive records outside the estimate: planned, cancelled, interrupted, drawn or without a valid decisive doubles result and four distinct identities.", "record fuori dalla stima: pianificati, annullati, interrotti, pareggi o senza un risultato decisivo valido di doppio con quattro identità distinte.")).font(.caption).foregroundStyle(.secondary)
                }
            }.padding(20)
        }.background(CourtStyle.background).navigationTitle(sp("Prediction reliability", "Attendibilità previsioni")).navigationBarTitleDisplayMode(.inline)
    }
    private func validationMetric(_ title: String, value: Double?, baseline: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            LabeledContent(sp("Model error", "Errore del modello"), value: value.map { $0.formatted(.number.precision(.fractionLength(3))) } ?? "—")
            LabeledContent(sp("Always 50%", "Sempre 50%"), value: baseline.formatted(.number.precision(.fractionLength(3))))
        }.font(.subheadline).monospacedDigit()
    }
}

private func competitiveRoute(_ title: String, subtitle: String, icon: String) -> some View {
    HStack(alignment: .center, spacing: 12) {
        Image(systemName: icon).foregroundStyle(CourtStyle.teal).frame(width: 24)
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
    }.padding(16).frame(minHeight: 54).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
}

private func competitiveEvidenceMatches(_ library: LibraryModel) -> [CompletedMatch] {
    let evidenceIDs = Set(library.competitive.eligibleMatchIDs)
    return StatisticsEngine.uniqueMatches(library.matches).filter { evidenceIDs.contains($0.id) }
}

private func competitiveName(_ id: UUID, library: LibraryModel) -> String {
    library.players.first(where: { $0.id == id })?.displayName ?? sp("Archived identity", "Identità archiviata")
}
private func intervalText(_ lower: Double, _ upper: Double) -> String {
    sp("Approx. 95% interval", "Intervallo circa 95%") + " · " + ratingNumber(lower) + "–" + ratingNumber(upper)
}

struct MatchBalanceView: View {
    let library: LibraryModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selected: [UUID?]
    @State private var selectedConfiguration: String?
    @State private var draft: BalancedDraft?

    init(library: LibraryModel) {
        self.library = library
        let players = library.activePlayers.sorted { $0.isOwner != $1.isOwner ? $0.isOwner : $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        _selected = State(initialValue: (0..<4).map { $0 < players.count ? players[$0].id : nil })
    }
    private var ids: [UUID] { selected.compactMap { $0 } }
    private var configurations: [BalancedMatch] { ids.count == 4 && Set(ids).count == 4 ? library.competitive.balance(players: ids) : [] }
    private var chosen: BalancedMatch? { configurations.first(where: { $0.id == selectedConfiguration }) ?? configurations.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(sp("Who is playing?", "Chi gioca?")).font(.headline)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2), alignment: .leading, spacing: 12) {
                        ForEach(0..<4, id: \.self) { index in
                            PlayerSelectionMenu(title: sp("Player", "Giocatore") + " \(index + 1)", players: availablePlayers(for: index), selection: $selected[index])
                        }
                    }
                }.padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))

                if let chosen {
                    Text(sp("Choose a pairing", "Scegli la formazione")).font(.headline)
                    if typeSize.isAccessibilitySize { VStack(spacing: 8) { configurationChoices } }
                    else { HStack(alignment: .top, spacing: 8) { configurationChoices } }
                    Text(sp("Estimated win probability", "Probabilità stimata di vittoria")).font(.subheadline.weight(.semibold))
                    Text(sp("Uses all eligible history, including pair effects.", "Usa tutto lo storico idoneo, inclusi gli effetti di coppia.")).font(.caption).foregroundStyle(.secondary)
                    court(chosen)
                    Text(sp("Team A · approximate 95% interval", "Squadra A · intervallo approssimato 95%") + ": " + percentage(chosen.prediction.lower) + "–" + percentage(chosen.prediction.upper)).font(.caption).foregroundStyle(.secondary)
                    if chosen.prediction.provisional {
                        Label(sp("Limited data: the prediction is uncertain.", "Dati limitati: previsione incerta."), systemImage: "info.circle").font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    ContentUnavailableView(sp("Select four players", "Scegli quattro giocatori"), systemImage: "person.2", description: Text(library.activePlayers.count < 4 ? sp("Add at least four profiles in Players, then choose who is playing.", "Aggiungi almeno quattro profili in Giocatori, poi scegli chi gioca.") : sp("Choose a different profile in each slot.", "Scegli un profilo diverso per ogni posto.")))
                }
            }.padding(20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let chosen {
                Button { draft = BalancedDraft(teamA: chosen.teamA, teamB: chosen.teamB) } label: {
                    Label(sp("Create planned match", "Crea partita pianificata"), systemImage: "plus")
                }.buttonStyle(CourtButtonStyle()).padding(.horizontal, 20).padding(.vertical, 12).background(.bar)
            }
        }
        .background(CourtStyle.background)
        .navigationTitle(sp("Balance a match", "Equilibra partita"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selected) { _, _ in selectedConfiguration = nil }
        .onChange(of: library.activePlayers.map(\.id)) { _, activeIDs in
            for index in selected.indices {
                if let id = selected[index], !activeIDs.contains(id) { selected[index] = nil }
            }
        }
        .sheet(item: $draft) { draft in
            NavigationStack { MatchEditorView(library: library, existing: nil, initialParticipants: participants(draft), initialStatus: .planned) }.tint(CourtStyle.teal)
        }
    }
    private func availablePlayers(for slot: Int) -> [Player] {
        library.activePlayers.filter { player in
            !selected.enumerated().contains { $0.offset != slot && $0.element == player.id }
        }
    }
    private var configurationChoices: some View {
        ForEach(Array(configurations.enumerated()), id: \.element.id) { index, configuration in
            configurationButton(configuration, index: index)
        }
    }
    private func configurationButton(_ configuration: BalancedMatch, index: Int) -> some View {
        let isChosen = chosen?.id == configuration.id
        let title = index == 0 ? sp("Closest to 50%", "Più vicina al 50%") : sp("Option", "Opzione") + " \(index + 1)"
        let probabilities = percentage(configuration.prediction.probability) + " / " + percentage(1 - configuration.prediction.probability)
        let teams = names(configuration.teamA) + sp(" versus ", " contro ") + names(configuration.teamB)
        let spokenProbability = sp("Team A", "Squadra A") + " " + percentage(configuration.prediction.probability)
        return Button { selectedConfiguration = configuration.id } label: {
            VStack(spacing: 6) {
                Text(title).font(.caption.weight(.semibold)).multilineTextAlignment(.center)
                Text(probabilities).font(.subheadline.weight(.bold)).monospacedDigit()
            }.frame(maxWidth: .infinity, minHeight: 48).padding(10)
                .foregroundStyle(isChosen ? CourtStyle.ink : Color.primary)
                .background(isChosen ? CourtStyle.lime : CourtStyle.surface, in: RoundedRectangle(cornerRadius: 14))
        }.buttonStyle(.plain)
            .accessibilityLabel(title + ": " + teams + ". " + spokenProbability)
            .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
    private func court(_ match: BalancedMatch) -> some View {
        VStack(spacing: 12) {
            courtHeader(sp("Team A", "Squadra A"), probability: match.prediction.probability)
            courtPair(match.teamA)
            Rectangle().fill(.white.opacity(0.35)).frame(height: 1).padding(.vertical, 8).accessibilityHidden(true)
            courtPair(match.teamB)
            courtHeader(sp("Team B", "Squadra B"), probability: 1 - match.prediction.probability)
        }.padding(18).background {
            CourtStyle.ink.overlay { CourtLines().stroke(.white.opacity(0.1), lineWidth: 1).accessibilityHidden(true) }
        }.clipShape(RoundedRectangle(cornerRadius: 24))
    }
    private func courtHeader(_ title: String, probability: Double) -> some View {
        HStack {
            Text(title).font(.caption.weight(.bold))
            Spacer()
            Text(percentage(probability)).font(.system(.title2, design: .rounded, weight: .bold)).monospacedDigit()
        }.foregroundStyle(CourtStyle.lime).accessibilityElement(children: .ignore)
            .accessibilityLabel(title + " · " + sp("Win probability", "Probabilità di vittoria") + " " + percentage(probability))
    }
    private func courtPair(_ ids: [UUID]) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(ids, id: \.self) { id in
                VStack(spacing: 6) {
                    if let player = library.players.first(where: { $0.id == id }) {
                        Text(player.initials).font(.system(size: 14, weight: .bold, design: .rounded)).frame(width: 32, height: 32).background(.white.opacity(0.1), in: Circle()).accessibilityHidden(true)
                        Text(player.displayName).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        Text(matchCount(library.competitive.player(id)?.matches ?? 0)).font(.caption).multilineTextAlignment(.center)
                    }
                }.foregroundStyle(.white).frame(maxWidth: .infinity)
            }
        }
    }
    private func names(_ ids: [UUID]) -> String { ids.map { id in library.players.first(where: { $0.id == id })?.displayName ?? "—" }.joined(separator: " + ") }
    private func participants(_ draft: BalancedDraft) -> [MatchParticipant] {
        [(draft.teamA, Team.teamA), (draft.teamB, Team.teamB)].flatMap { ids, team in ids.compactMap { id in
            library.players.first(where: { $0.id == id }).map { MatchParticipant(playerID: id, name: $0.displayName, team: team, side: $0.preferredSide) }
        } }
    }
}

struct PredictionSummary: View {
    let prediction: MatchPrediction
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                MetricLine(value: percentage(prediction.probability), title: sp("Team A wins", "Vince squadra A"))
                MetricLine(value: percentage(1 - prediction.probability), title: sp("Team B wins", "Vince squadra B"))
            }
            Text(sp("Team A · approximate 95% interval", "Squadra A · intervallo approssimato 95%") + ": " + percentage(prediction.lower) + "–" + percentage(prediction.upper)).font(.caption).foregroundStyle(.secondary)
            if prediction.provisional { Text(sp("Limited data: the prediction is uncertain.", "Dati limitati: previsione incerta.")).font(.caption).foregroundStyle(.secondary) }
        }.padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
    }
}

/// A custom menu label can wrap names without the fixed intrinsic height of a menu Picker.
private struct PlayerSelectionMenu: View {
    let title: String
    let players: [Player]
    @Binding var selection: UUID?
    private var value: String { players.first(where: { $0.id == selection })?.displayName ?? sp("Select", "Scegli") }

    var body: some View {
        Menu {
            Picker(title, selection: $selection) {
                Text(sp("Select", "Scegli")).tag(UUID?.none)
                ForEach(players) { player in Text(player.displayName).tag(Optional(player.id)) }
            }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.caption).foregroundStyle(Color.secondary)
                HStack(alignment: .top, spacing: 12) {
                    Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(Color.primary)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(CourtStyle.teal)
                }
            }.frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).padding(.vertical, 4).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityValue(value)
    }
}

private struct BalancedDraft: Identifiable {
    let id = UUID()
    let teamA: [UUID]
    let teamB: [UUID]
}

struct CompetitiveMethodView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SectionHeading(title: sp("A local strength estimate", "Una stima della forza nel gruppo"))
                Text(sp("1500 is the common starting reference. A higher rating suggests more strength within this recorded group, accounting for partners and opponents. It is not a Playtomic level.", "1500 è il riferimento iniziale comune. Un rating maggiore suggerisce più forza nel gruppo registrato, tenendo conto di compagni e avversari. Non è un livello Playtomic."))
                Text(sp("Read the number with its interval and match count. Wide or overlapping intervals make ordering players uncertain. Zero matches means no evidence, not zero strength.", "Leggi il numero insieme all'intervallo e al numero di partite. Intervalli ampi o sovrapposti rendono incerto l'ordine tra giocatori. Zero partite significa assenza di evidenze, non forza nulla."))
                Text(sp("Model assumptions", "Ipotesi del modello")).font(.headline)
                Text(sp("A regularized Bayesian Bradley–Terry model estimates individual strengths and pair effects from completed doubles results with four known, distinct identities. Every match contributes one outcome. Set scores and games stay descriptive: they are not counted again as independent evidence.", "Un modello bayesiano Bradley–Terry regolarizzato stima forza individuale ed effetti di coppia dai risultati di doppio completati con quattro identità note e distinte. Ogni partita contribuisce con un esito. Set e game restano descrittivi: non vengono contati di nuovo come evidenze indipendenti."))
                Text(sp("1500 is the common prior centre. Regularization pulls estimates toward the starting assumptions when evidence is weak. The 95% intervals are approximate posterior intervals, conditional on the model and its priors, not guarantees. Playtomic levels do not enter these estimates.", "1500 è il centro comune della distribuzione iniziale. La regolarizzazione riporta le stime verso le ipotesi iniziali quando le evidenze sono deboli. Gli intervalli al 95% sono approssimazioni posteriori condizionate al modello e alle sue ipotesi, non garanzie. I livelli Playtomic non entrano nelle stime."))
                Text(sp("Expected pair strength combines individual ability. Pair chemistry is the remaining regularized pair effect: a positive estimate alone does not establish chemistry. Repeated partnerships and small, connected groups can make individual and pair effects difficult to separate.", "La forza attesa di coppia combina le capacità individuali. L'intesa è l'effetto residuo regolarizzato della coppia: una stima positiva non basta a dimostrarla. Coppie ripetute e gruppi piccoli possono rendere difficile separare forza individuale e intesa."))
                Text(sp("The current estimate uses all eligible stored results. Historical charts and prediction checks are rebuilt in time order, without future results. Unconfirmed dates and overlaps are excluded from temporal checks. No automatic skill drift is assumed between matches.", "La stima attuale usa tutti i risultati archiviati idonei. Grafici e verifiche storiche sono ricostruiti in ordine temporale, senza risultati futuri. Date non confermate e sovrapposizioni sono escluse dalle verifiche temporali. Non si presume una variazione automatica della forza tra le partite."))
                Text(sp("These are local comparisons within your recorded group. They are not a universal padel level or a promise of future results.", "Sono confronti locali nel gruppo registrato. Non rappresentano un livello universale di padel o una promessa sui risultati futuri.")).foregroundStyle(.secondary)
            }.padding(22)
        }.background(CourtStyle.background)
        .navigationTitle(sp("Methodology", "Metodologia"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private func ratingNumber(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0))) }
private func signedRating(_ value: Double) -> String { (value > 0 ? "+" : "") + ratingNumber(value) }
