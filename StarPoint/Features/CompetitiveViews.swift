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
                    Text(sp("PLAYER RATING", "RATING INDIVIDUALE")).font(.caption.weight(.bold)).tracking(1.4).foregroundStyle(CourtStyle.teal)
                    Spacer()
                    Text(rating.provisional ? sp("Provisional", "Provvisorio") : sp("Estimate", "Stima")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(rating.matches == 0 ? "—" : ratingNumber(rating.rating)).font(.system(.largeTitle, design: .rounded, weight: .heavy)).monospacedDigit()
                    VStack(alignment: .leading, spacing: 3) {
                        Text("≈95% · \(ratingNumber(rating.lower))–\(ratingNumber(rating.upper))").font(.subheadline.weight(.semibold)).monospacedDigit()
                        Text(matchCount(rating.matches)).font(.caption).foregroundStyle(.secondary)
                    }
                    }.fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(rating.matches == 0 ? "—" : ratingNumber(rating.rating)).font(.system(.largeTitle, design: .rounded, weight: .bold)).monospacedDigit()
                        Text("≈95% · \(ratingNumber(rating.lower))–\(ratingNumber(rating.upper))").font(.subheadline).monospacedDigit()
                        Text(matchCount(rating.matches)).font(.caption).foregroundStyle(.secondary)
                    }
                }
                RatingIntervalBar(value: rating.rating, lower: rating.lower, upper: rating.upper)
                Text(rating.matches == 0 ? sp("No evidence yet. 1500 is the starting assumption, not an observed skill level.", "Nessuna evidenza. 1500 è l'ipotesi iniziale, non una forza osservata.") : sp("Adjusted for partners and opponents.", "Tiene conto di compagni e avversari.")).font(.caption).foregroundStyle(.secondary)
                if showsHistory && !rating.history.isEmpty {
                    ratingChart(rating.history)
                } else if showsHistory && rating.matches > 0 {
                    let pending = library.matches.filter { match in
                        match.importMetadata?.chronologyUncertain == true && match.participants.contains { $0.playerID == playerID }
                    }
                    Text(sp("The timeline needs confirmed dates.", "Il grafico richiede date confermate.")).font(.caption).foregroundStyle(.secondary)
                    if !pending.isEmpty {
                        NavigationLink { StatisticMatchList(library: library, ids: pending.map(\.id)) } label: {
                            Label(sp("Review dates", "Verifica le date") + " (\(pending.count))", systemImage: "calendar.badge.exclamationmark")
                        }.font(.subheadline).buttonStyle(.bordered)
                    }
                }
            }.padding(20).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 24))
        }
    }
    private func ratingChart(_ history: [RatingHistoryPoint]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(sp("Rating through time", "Rating nel tempo")).font(.subheadline.weight(.semibold))
            Chart(Array(history.enumerated()), id: \.offset) { _, point in
                AreaMark(x: .value(sp("Date", "Data"), point.date), yStart: .value(sp("Lower 95%", "Limite inferiore 95%"), point.lower), yEnd: .value(sp("Upper 95%", "Limite superiore 95%"), point.upper)).foregroundStyle(CourtStyle.teal.opacity(0.13))
                LineMark(x: .value(sp("Date", "Data"), point.date), y: .value("Rating", point.rating)).foregroundStyle(CourtStyle.teal)
                PointMark(x: .value(sp("Date", "Data"), point.date), y: .value("Rating", point.rating)).symbolSize(14).foregroundStyle(CourtStyle.teal)
            }
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
            .frame(height: 170)
            .accessibilityLabel(sp("Sequential rating estimates with 95 percent uncertainty intervals", "Stime cronologiche del rating con intervalli di incertezza al 95 per cento"))
            Text(sp("Each point uses only earlier results and that date's results. Unconfirmed chronology is excluded from this chart.", "Ogni punto usa solo risultati precedenti e della stessa data. Le cronologie non confermate sono escluse dal grafico.")).font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct RatingIntervalBar: View {
    let value: Double
    let lower: Double
    let upper: Double
    private var minimum: Double { min(1000, lower - 40) }
    private var maximum: Double { max(2000, upper + 40) }
    private func position(_ x: Double) -> Double { min(1, max(0, (x - minimum) / (maximum - minimum))) }
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.12)).frame(height: 5)
                Capsule().fill(CourtStyle.teal.opacity(0.32)).frame(width: max(2, geometry.size.width * (position(upper) - position(lower))), height: 9).offset(x: geometry.size.width * position(lower))
                Circle().fill(CourtStyle.teal).frame(width: 13, height: 13).offset(x: max(0, geometry.size.width * position(value) - 6))
            }.frame(height: 18)
        }.frame(height: 18).accessibilityHidden(true)
    }
}

/// Current skill estimates use the whole archive; period filters apply to descriptive results only.
struct CompetitiveInsightsView: View {
    let library: LibraryModel
    @State private var showsMethod = false
    @State private var showsPairs = false
    @State private var comparisonID: UUID?
    @State private var comparisonOtherID: UUID?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    Text(matchCount(library.competitive.eligibleMatches) + " · " + sp("All time", "Tutto lo storico")).font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    NavigationLink { MatchBalanceView(library: library) } label: {
                        Label(sp("Balance", "Equilibra"), systemImage: "sportscourt").font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    }.accessibilityLabel(sp("Balance a match", "Equilibra una partita"))
                }
                Picker(sp("Ratings", "Rating"), selection: $showsPairs) {
                    Text(sp("Players", "Giocatori")).tag(false)
                    Text(sp("Pairs", "Coppie")).tag(true)
                }.pickerStyle(.segmented)
                Text(sp("Approximate 95% intervals. Overlapping intervals do not establish a difference in strength.", "Intervalli approssimati al 95%. Se si sovrappongono, la differenza di forza non è certa.")).font(.caption).foregroundStyle(.secondary)
                if showsPairs { pairRankings } else {
                    playerRankings
                    DisclosureGroup(sp("Compare two players", "Confronta due giocatori")) { playerComparison.padding(.top, 12) }
                        .font(.subheadline.weight(.semibold)).padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
                }
                DisclosureGroup(sp("Prediction checks", "Verifica delle previsioni")) { validation.padding(.top, 12) }
                    .font(.subheadline.weight(.semibold)).padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
            }.padding(20)
        }
        .background(CourtStyle.background)
        .navigationTitle("Rating")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsMethod = true } label: { Image(systemName: "info.circle") }
                    .accessibilityLabel(sp("How ratings work", "Come funzionano i rating"))
            }
        }
        .sheet(isPresented: $showsMethod) { NavigationStack { CompetitiveMethodView() }.tint(CourtStyle.teal) }
    }

    private var playerRankings: some View {
        LazyVStack(spacing: 10) {
            ForEach(library.competitive.players) { entry in
                if let player = library.players.first(where: { $0.id == entry.id }) {
                    NavigationLink { PlayerProfileView(library: library, playerID: player.id) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top, spacing: 10) {
                                PlayerAvatar(player: player, size: 36)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(player.displayName).font(.subheadline.weight(.semibold))
                                    Text(matchCount(entry.matches) + (entry.provisional ? " · " + sp("Provisional", "Provvisorio") : "")).font(.caption).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                                Text(entry.matches == 0 ? "—" : ratingNumber(entry.rating)).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                            }
                            Text(sp("Interval", "Intervallo") + " · \(ratingNumber(entry.lower))–\(ratingNumber(entry.upper))").font(.caption).foregroundStyle(.secondary).monospacedDigit()
                            RatingIntervalBar(value: entry.rating, lower: entry.lower, upper: entry.upper)
                        }.padding(14).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain)
                }
            }
            if library.competitive.players.isEmpty {
                ContentUnavailableView(sp("No ratings yet", "Nessun rating"), systemImage: "chart.xyaxis.line", description: Text(sp("Add players and completed doubles results.", "Aggiungi giocatori e risultati di doppio completati.")))
            }
        }
    }
    private var playerComparison: some View {
        VStack(alignment: .leading, spacing: 12) {
            comparisonPicker(sp("First player", "Primo giocatore"), selection: $comparisonID, excluding: comparisonOtherID)
            comparisonPicker(sp("Second player", "Secondo giocatore"), selection: $comparisonOtherID, excluding: comparisonID)
            if let first = comparisonID, let second = comparisonOtherID {
                Text(name(first)).font(.subheadline.weight(.semibold))
                PlayerCompetitiveCard(library: library, playerID: first, showsHistory: false)
                Text(name(second)).font(.subheadline.weight(.semibold))
                PlayerCompetitiveCard(library: library, playerID: second, showsHistory: false)
            }
        }
    }
    private func comparisonPicker(_ title: String, selection: Binding<UUID?>, excluding: UUID?) -> some View {
        PlayerSelectionMenu(title: title, players: library.players.filter { $0.id != excluding }, selection: selection)
    }
    private var pairRankings: some View {
        LazyVStack(alignment: .leading, spacing: 10) {
            if library.competitive.pairs.isEmpty {
                ContentUnavailableView(sp("No pair results", "Nessun risultato di coppia"), systemImage: "person.2", description: Text(sp("Complete a doubles match with four identified players.", "Completa una partita di doppio con quattro giocatori identificati.")))
            }
            ForEach(library.competitive.pairs) { pair in
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 12) {
                        LabeledContent(sp("Expected from players", "Atteso dai giocatori"), value: ratingNumber(pair.expectedRating))
                        LabeledContent(sp("Pair rating", "Rating di coppia"), value: ratingNumber(pair.rating))
                        LabeledContent(sp("Observed wins", "Vittorie osservate"), value: "\(pair.wins)/\(pair.matches)")
                        LabeledContent(sp("Fitted expected wins", "Vittorie attese dal modello"), value: pair.expectedWins.formatted(.number.precision(.fractionLength(1))))
                        Text(sp("Expected wins use the same results as the fit; they are not a predictive check.", "Le vittorie attese usano gli stessi risultati della stima; non sono una verifica predittiva.")).font(.caption).foregroundStyle(Color.secondary)
                        Divider()
                        LabeledContent(sp("Chemistry", "Intesa"), value: signedRating(pair.chemistry))
                        Text("≈95% · " + signedRating(pair.chemistryLower) + "…" + signedRating(pair.chemistryUpper)).font(.caption).foregroundStyle(Color.secondary).monospacedDigit()
                    }.font(.subheadline).padding(.top, 12)
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 12) {
                            Text(pair.playerIDs.map { name($0) }.joined(separator: " + ")).font(.subheadline.weight(.semibold)).foregroundStyle(Color.primary).frame(maxWidth: .infinity, alignment: .leading)
                            Text(ratingNumber(pair.rating)).font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(Color.primary).monospacedDigit()
                        }
                        Text(matchCount(pair.matches) + " · " + (pair.chemistryIdentified ? sp("Pair effect supported", "Effetto di coppia rilevato") : sp("Chemistry: insufficient evidence", "Intesa: dati insufficienti"))).font(.caption).foregroundStyle(Color.secondary)
                        Text(sp("Interval", "Intervallo") + " · \(ratingNumber(pair.lower))–\(ratingNumber(pair.upper))").font(.caption).foregroundStyle(Color.secondary).monospacedDigit()
                    }
                }.padding(16).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))
            }
        }
    }
    private var validation: some View {
        VStack(alignment: .leading, spacing: 12) {
            if library.competitive.validation.matches > 0 {
                HStack {
                    MetricLine(value: "\(library.competitive.validation.matches)", title: sp("Predictions", "Previsioni"))
                    MetricLine(value: library.competitive.validation.brierScore.map { $0.formatted(.number.precision(.fractionLength(3))) } ?? "—", title: "Brier")
                    MetricLine(value: library.competitive.validation.logLoss.map { $0.formatted(.number.precision(.fractionLength(3))) } ?? "—", title: "Log loss")
                }
                Text(sp("Only earlier, confirmed results train each prediction. A constant 50% prediction has Brier 0.25 and log loss 0.693. Small samples cannot establish calibration.", "Ogni previsione usa solo risultati precedenti e confermati. Una previsione costante al 50% ha Brier 0,25 e log loss 0,693. Campioni piccoli non dimostrano calibrazione.")).font(.caption).foregroundStyle(.secondary)
            } else {
                Text(library.competitive.validation.chronologyExcluded > 0 ? sp("Confirm source dates to check historical predictions.", "Conferma le date delle fonti per verificare le previsioni storiche.") : sp("Add completed doubles results to check predictions.", "Registra risultati di doppio completati per verificare le previsioni.")).font(.subheadline).foregroundStyle(.secondary)
            }
            if library.competitive.validation.chronologyExcluded > 0 {
                let pending = library.matches.filter { $0.importMetadata?.chronologyUncertain == true }.map(\.id)
                Text("\(library.competitive.validation.chronologyExcluded) " + sp("results need date review.", "risultati richiedono la verifica delle date.")).font(.caption).foregroundStyle(.secondary)
                if !pending.isEmpty {
                    NavigationLink { StatisticMatchList(library: library, ids: pending) } label: { Label(sp("Review dates", "Verifica le date"), systemImage: "calendar.badge.exclamationmark") }
                }
            }
            if library.competitive.excludedMatches > 0 {
                Text("\(library.competitive.excludedMatches) " + sp("results excluded from ratings: they lack a decisive outcome, four identities or valid scores.", "risultati esclusi dal rating: manca un esito decisivo, quattro identità o un punteggio valido.")).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    private func name(_ id: UUID) -> String { library.players.first(where: { $0.id == id })?.displayName ?? sp("Archived identity", "Identità archiviata") }
}

struct MatchBalanceView: View {
    let library: LibraryModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selected: [UUID?]
    @State private var showsPlayers: Bool
    @State private var selectedConfiguration: String?
    @State private var draft: BalancedDraft?

    init(library: LibraryModel) {
        self.library = library
        let players = library.activePlayers.sorted { $0.isOwner != $1.isOwner ? $0.isOwner : $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        _selected = State(initialValue: (0..<4).map { $0 < players.count ? players[$0].id : nil })
        _showsPlayers = State(initialValue: players.count < 4)
    }
    private var ids: [UUID] { selected.compactMap { $0 } }
    private var configurations: [BalancedMatch] { ids.count == 4 && Set(ids).count == 4 ? library.competitive.balance(players: ids) : [] }
    private var chosen: BalancedMatch? { configurations.first(where: { $0.id == selectedConfiguration }) ?? configurations.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DisclosureGroup(isExpanded: $showsPlayers) {
                    VStack(spacing: 12) {
                        ForEach(0..<4, id: \.self) { index in
                            PlayerSelectionMenu(title: sp("Player", "Giocatore") + " \(index + 1)", players: availablePlayers(for: index), selection: $selected[index])
                        }
                    }.padding(.top, 12)
                } label: {
                    Label("\(ids.count)/4 " + sp("players", "giocatori"), systemImage: "person.2").font(.subheadline.weight(.semibold)).foregroundStyle(Color.primary)
                }.padding(16).frame(maxWidth: .infinity).background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 20))

                if let chosen {
                    Text(sp("Choose a pairing", "Scegli la formazione")).font(.headline)
                    if typeSize.isAccessibilitySize { VStack(spacing: 8) { configurationChoices } }
                    else { HStack(alignment: .top, spacing: 8) { configurationChoices } }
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
            if ids.count < 4 { showsPlayers = true }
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
        let title = index == 0 ? sp("Most balanced", "Più equilibrata") : sp("Option", "Opzione") + " \(index + 1)"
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
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SectionHeading(title: sp("Strength with uncertainty", "Forza e incertezza"))
                Text(sp("A regularized Bayesian Bradley–Terry model estimates individual strengths and pair effects from completed doubles results with four known, distinct identities. Every match contributes one outcome. Set scores and games stay descriptive: they are not counted again as independent evidence.", "Un modello bayesiano Bradley–Terry regolarizzato stima forza individuale ed effetti di coppia dai risultati di doppio completati con quattro identità note e distinte. Ogni partita contribuisce con un esito. Set e game restano descrittivi: non vengono contati di nuovo come evidenze indipendenti."))
                Text(sp("1500 is the common prior centre. Regularization pulls estimates toward the starting assumptions when evidence is weak. The 95% intervals are approximate posterior intervals, conditional on the model and its priors, not guarantees. Playtomic levels do not enter these estimates.", "1500 è il centro comune della distribuzione iniziale. La regolarizzazione riporta le stime verso le ipotesi iniziali quando le evidenze sono deboli. Gli intervalli al 95% sono approssimazioni posteriori condizionate al modello e alle sue ipotesi, non garanzie. I livelli Playtomic non entrano nelle stime."))
                Text(sp("Expected pair strength combines individual ability. Pair chemistry is the remaining regularized pair effect: a positive estimate alone does not establish chemistry. Repeated partnerships and small, connected groups can make individual and pair effects difficult to separate.", "La forza attesa di coppia combina le capacità individuali. L'intesa è l'effetto residuo regolarizzato della coppia: una stima positiva non basta a dimostrarla. Coppie ripetute e gruppi piccoli possono rendere difficile separare forza individuale e intesa."))
                Text(sp("The current estimate uses all eligible stored results. Historical charts and prediction checks are rebuilt in time order, without future results. Unconfirmed dates and overlaps are excluded from temporal checks. No automatic skill drift is assumed between matches.", "La stima attuale usa tutti i risultati archiviati idonei. Grafici e verifiche storiche sono ricostruiti in ordine temporale, senza risultati futuri. Date non confermate e sovrapposizioni sono escluse dalle verifiche temporali. Non si presume una variazione automatica della forza tra le partite."))
                Text(sp("These are local comparisons within your recorded group. They are not a universal padel level or a promise of future results.", "Sono confronti locali nel gruppo registrato. Non rappresentano un livello universale di padel o una promessa sui risultati futuri.")).foregroundStyle(.secondary)
            }.padding(22)
        }.background(CourtStyle.background)
        .navigationTitle(sp("Methodology", "Metodologia"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(sp("Done", "Fine")) { dismiss() } } }
    }
}

private func ratingNumber(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0))) }
private func signedRating(_ value: Double) -> String { (value > 0 ? "+" : "") + ratingNumber(value) }
