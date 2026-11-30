import SwiftUI

struct MatchEditorView: View {
    let library: LibraryModel
    let existing: CompletedMatch?
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var venue: String
    @State private var notes: String
    @State private var durationMinutes: String
    @State private var participants: [MatchParticipant]
    @State private var scoringMode: ScoringMode
    @State private var rules: MatchRules
    @State private var status: MatchStatus
    @State private var outcome: MatchOutcome
    @State private var sets: [SetResult]
    @State private var detailed: Bool
    @State private var nonstandard = false
    @State private var convertPoints = false
    @State private var replaceLegacy = false
    private let initialParticipants: [MatchParticipant]
    private let initialDurationText: String
    @State private var confirmsConversion = false
    @State private var validationMessage: String?
    @State private var sendToWatch = false

    init(library: LibraryModel, existing: CompletedMatch?, initialParticipants: [MatchParticipant]? = nil, initialStatus: MatchStatus? = nil) {
        self.library = library
        self.existing = existing
        _date = State(initialValue: existing?.completedAt ?? Date())
        _venue = State(initialValue: existing?.venue ?? "")
        _notes = State(initialValue: existing?.notes ?? "")
        _durationMinutes = State(initialValue: existing?.duration.map { String(format: "%.0f", $0 / 60) } ?? "")
        var entries = existing?.participants ?? initialParticipants ?? library.settings.participants
        if let existing, entries.isEmpty {
            for (team, names) in [(Team.teamA, existing.teamAPlayers), (Team.teamB, existing.teamBPlayers)] {
                let knownNames = [names.playerOneName, names.playerTwoName].filter { !$0.isEmpty }
                entries += knownNames.map { MatchParticipant(name: $0, team: team) }
            }
        }
        for team in [Team.teamA, .teamB] {
            while entries.filter({ $0.team == team }).count < 2 { entries.append(MatchParticipant(name: "", team: team)) }
        }
        _participants = State(initialValue: entries)
        self.initialParticipants = entries
        initialDurationText = existing?.duration.map { String(format: "%.0f", $0 / 60) } ?? ""
        _scoringMode = State(initialValue: existing?.scoringMode ?? library.settings.scoringMode)
        _rules = State(initialValue: existing?.rules ?? library.settings.rules)
        _status = State(initialValue: existing?.status ?? initialStatus ?? .complete)
        _outcome = State(initialValue: existing?.outcome ?? .teamA)
        _sets = State(initialValue: existing?.sets ?? [])
        _detailed = State(initialValue: !(existing?.sets.isEmpty ?? true))
        _nonstandard = State(initialValue: existing?.outcomeIsExplicit ?? false)
    }

    private var currentPrediction: MatchPrediction? {
        let a = participants.filter { $0.team == .teamA }.compactMap(\.playerID)
        let b = participants.filter { $0.team == .teamB }.compactMap(\.playerID)
        return library.competitive.predict(teamA: a, teamB: b)
    }

    private var parsedDurationMinutes: Double? { Double(durationMinutes.replacingOccurrences(of: ",", with: ".")) }
    private var hasPointHistory: Bool { !(existing?.events.isEmpty ?? true) }
    private var hasLegacySummary: Bool { existing?.source == .legacy && existing?.sets.isEmpty == true }
    private var preservesRecording: Bool { (hasPointHistory && !convertPoints) || ((hasLegacySummary || existing?.importMetadata != nil) && !replaceLegacy) }
    private var canEditScore: Bool { !preservesRecording }

    var body: some View {
        Form {
            Section {
                Picker(sp("Match status", "Stato partita"), selection: $status) {
                    ForEach([MatchStatus.complete, .planned, .interrupted, .cancelled], id: \.self) { Text($0.localizedName).tag($0) }
                }
                .disabled(preservesRecording)
                DatePicker(sp("Date and time", "Data e ora"), selection: $date)
                TextField(sp("Court or location (optional)", "Campo o luogo (facoltativo)"), text: $venue)
            }
            participantSection(team: .teamA)
            participantSection(team: .teamB)
            if status == .planned, let prediction = currentPrediction {
                Section(sp("Match prediction", "Previsione partita")) { PredictionSummary(prediction: prediction).listRowInsets(EdgeInsets()) }
            }
            if existing == nil {
                Section {
                    NavigationLink { MatchBalanceView(library: library) } label: { Label(sp("Find balanced teams", "Trova squadre equilibrate"), systemImage: "sportscourt") }
                }
            }
            Section(sp("Match rules", "Regole partita")) {
                if preservesRecording && existing?.importMetadata?.scoringModeKnown == false {
                    LabeledContent(sp("Scoring", "Punteggio"), value: sp("Not recorded", "Non registrato"))
                    Text(sp("Rule defaults are not evidence of the original match format.", "Le regole predefinite non descrivono il formato originale.")).font(.caption).foregroundStyle(.secondary)
                } else {
                    Picker(sp("Scoring", "Punteggio"), selection: $scoringMode) {
                        ForEach(ScoringMode.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }.disabled(preservesRecording)
                }
                if preservesRecording && existing?.importMetadata != nil {
                    Text(sp("Original set scores and explicit outcome are preserved, including nonstandard formats.", "Risultati dei set ed esito originale sono conservati, anche nei formati non standard.")).font(.caption).foregroundStyle(.secondary)
                } else {
                    Stepper(sp("Sets to win", "Set per vincere") + ": \(rules.setsToWin)", value: $rules.setsToWin, in: 1...3).disabled(preservesRecording)
                    Stepper(sp("Games per set", "Game per set") + ": \(rules.gamesPerSet)", value: $rules.gamesPerSet, in: 4...6, step: 2)
                        .onChange(of: rules.gamesPerSet) { _, value in rules.tieBreakAt = value }
                        .disabled(preservesRecording)
                }
            }
            if status == .complete || status == .interrupted {
                resultSection
                Section(sp("Details", "Dettagli")) {
                    TextField(sp("Duration in minutes (optional)", "Durata in minuti (facoltativa)"), text: $durationMinutes).keyboardType(.decimalPad)
                }
            }
            Section(sp("Notes", "Note")) { TextField(sp("Your match notes", "Le tue note"), text: $notes, axis: .vertical).lineLimit(3...8) }
            if status == .planned {
                Section {
                    Toggle(sp("Send configuration to Apple Watch", "Invia configurazione ad Apple Watch"), isOn: $sendToWatch)
                } footer: { Text(sp("Apple Watch keeps the active match safe. New configurations are used for future matches.", "Apple Watch protegge la partita attiva. Le configurazioni vengono usate per le nuove partite.")) }
            }
        }
        .navigationTitle(existing == nil ? sp("New match", "Nuova partita") : sp("Edit match", "Modifica partita"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(sp("Cancel", "Annulla")) { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button(sp("Save", "Salva")) { save() } }
        }
        .confirmationDialog(sp("Replace recorded result?", "Sostituire il risultato registrato?"), isPresented: $confirmsConversion, titleVisibility: .visible) {
            Button(sp("Convert to manual result", "Converti in risultato manuale"), role: .destructive) { convertPoints = true; replaceLegacy = true }
            Button(sp("Cancel", "Annulla"), role: .cancel) { }
        } message: { Text(sp("Saving a manual correction replaces the original result and removes any point timeline. Player and date edits do not require conversion.", "Salvare una correzione manuale sostituisce il risultato originale e rimuove l’eventuale cronologia punti. Modificare giocatori e data non richiede la conversione.")) }
        .alert(sp("Check the match", "Controlla la partita"), isPresented: Binding(get: { validationMessage != nil }, set: { if !$0 { validationMessage = nil } })) {
            Button("OK") { validationMessage = nil }
        } message: { Text(validationMessage ?? "") }
    }

    private func participantSection(team: Team) -> some View {
        Section(team == .teamA ? sp("Team A", "Squadra A") : sp("Team B", "Squadra B")) {
            ForEach(participants.indices.filter { participants[$0].team == team }, id: \.self) { index in
                VStack(alignment: .leading, spacing: 8) {
                    Picker(sp("Player", "Giocatore") + " \(indexForTeam(index) + 1)", selection: $participants[index].playerID) {
                        Text(sp("Guest / unidentified", "Ospite / non identificato")).tag(UUID?.none)
                        ForEach(library.activePlayers) { player in Text(player.displayName).tag(Optional(player.id)) }
                        if let id = participants[index].playerID, !library.activePlayers.contains(where: { $0.id == id }), let player = library.players.first(where: { $0.id == id }) {
                            Text(player.displayName + " · " + sp("Archived", "Archiviato")).tag(Optional(id))
                        }
                    }
                    .onChange(of: participants[index].playerID) { _, id in
                        if let player = library.players.first(where: { $0.id == id }) {
                            participants[index].name = player.displayName
                            participants[index].side = player.preferredSide
                        }
                    }
                    if participants[index].playerID == nil {
                        TextField(sp("Guest name (optional)", "Nome ospite (facoltativo)"), text: $participants[index].name)
                    }
                    Picker(sp("Actual side", "Lato effettivo"), selection: $participants[index].side) {
                        ForEach([PlayingSide.unknown, .left, .right, .both], id: \.self) { Text($0.localizedName).tag($0) }
                    }.font(.subheadline)
                }
            }
        }
    }
    private func indexForTeam(_ index: Int) -> Int { participants[..<index].filter { $0.team == participants[index].team }.count }

    @ViewBuilder private var resultSection: some View {
        Section(sp("Result", "Risultato")) {
            if preservesRecording {
                Label(hasPointHistory ? sp("Point history preserved", "Cronologia punti conservata") : sp("Historical result preserved", "Risultato storico conservato"), systemImage: "checkmark.shield")
                Button(sp("Correct result manually…", "Correggi il risultato manualmente…"), role: .destructive) { confirmsConversion = true }
            } else {
                Toggle(sp("Enter set scores", "Inserisci i risultati dei set"), isOn: $detailed)
                if detailed {
                    ForEach($sets) { $set in
                        HStack {
                            Text(sp("Set", "Set") + " \((sets.firstIndex(where: { $0.id == set.id }) ?? 0) + 1)").font(.subheadline.weight(.semibold))
                            Spacer()
                            Stepper("A: \(set.teamAGames)", value: $set.teamAGames, in: 0...30).labelsHidden()
                            Text("\(set.teamAGames)–\(set.teamBGames)").monospacedDigit().frame(minWidth: 50)
                            Stepper("B: \(set.teamBGames)", value: $set.teamBGames, in: 0...30).labelsHidden()
                        }
                        .accessibilityElement(children: .contain)
                    }.onDelete { sets.remove(atOffsets: $0) }
                    Button { sets.append(SetResult(teamAGames: 0, teamBGames: 0)) } label: { Label(sp("Add set", "Aggiungi set"), systemImage: "plus.circle") }.disabled(sets.count >= 5)
                    if status == .complete {
                        Toggle(sp("Explicit / nonstandard result", "Esito esplicito / formato amatoriale"), isOn: $nonstandard)
                    }
                }
                if status == .complete && (!detailed || nonstandard) {
                    Picker(sp("Outcome", "Esito"), selection: $outcome) {
                        Text(sp("Team A wins", "Vince squadra A")).tag(MatchOutcome.teamA)
                        Text(sp("Team B wins", "Vince squadra B")).tag(MatchOutcome.teamB)
                        Text(sp("Draw", "Pareggio")).tag(MatchOutcome.draw)
                        Text(sp("Unknown / not recorded", "Sconosciuto / non registrato")).tag(MatchOutcome.unknown)
                    }
                }
                if status == .interrupted {
                    Text(sp("An interrupted match has no winner. Recorded sets still contribute to activity statistics.", "Una partita interrotta non ha vincitore. I set registrati contribuiscono alle statistiche di attività.")).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func save() {
        if !durationMinutes.isEmpty && (parsedDurationMinutes == nil || (parsedDurationMinutes ?? -1) < 0) {
            validationMessage = sp("Enter a valid duration in minutes.", "Inserisci una durata valida in minuti."); return
        }
        var match = existing ?? CompletedMatch(teamAName: "Team A", teamBName: "Team B", teamASets: 0, teamBSets: 0, teamAGames: 0, teamBGames: 0, scoringMode: scoringMode)
        match.completedAt = date
        if existing == nil || durationMinutes != initialDurationText {
            match.duration = parsedDurationMinutes.map { $0 * 60 }
            match.startedAt = match.duration.map { date.addingTimeInterval(-$0) }
        } else if date != existing?.completedAt {
            match.startedAt = match.duration.map { date.addingTimeInterval(-$0) }
        }
        match.venue = venue.trimmingCharacters(in: .whitespacesAndNewlines)
        match.notes = notes
        match.participants = participants
        match.scoringMode = scoringMode
        match.rules = rules
        match.status = status
        let a = participants.filter { $0.team == .teamA }.map(\.name)
        let b = participants.filter { $0.team == .teamB }.map(\.name)
        match.teamAPlayers = TeamPlayers(playerOneName: a.first ?? "", playerTwoName: a.dropFirst().first ?? "")
        match.teamBPlayers = TeamPlayers(playerOneName: b.first ?? "", playerTwoName: b.dropFirst().first ?? "")
        if existing == nil || participants != initialParticipants {
            match.teamAName = match.teamAPlayers.displayName(fallback: sp("Team A", "Squadra A"))
            match.teamBName = match.teamBPlayers.displayName(fallback: sp("Team B", "Squadra B"))
        }
        if canEditScore {
            let recordedSets = detailed ? sets : []
            match.sets = recordedSets
            let selectedOutcome: MatchOutcome = status == .complete ? (detailed && !nonstandard ? match.inferredOutcome : outcome) : .unknown
            if status == .complete && detailed && !nonstandard && selectedOutcome == .unknown {
                validationMessage = sp("Complete the set scores, or choose an explicit result for a nonstandard match.", "Completa i risultati dei set oppure scegli un esito esplicito per una partita amatoriale.")
                return
            }
            match.applyManualResult(sets: recordedSets, outcome: selectedOutcome, status: status, explicitOutcome: !detailed || nonstandard)
            if replaceLegacy, match.importMetadata != nil { match.importMetadata?.scoringModeKnown = true }
        }
        match.updatedAt = Date()
        let errors = match.validationErrors
        guard errors.isEmpty else { validationMessage = errors.map(localizedValidation).joined(separator: "\n"); return }
        if library.saveMatch(match) {
            if sendToWatch && status == .planned { library.configureWatch(match) }
            dismiss()
        }
    }
}
