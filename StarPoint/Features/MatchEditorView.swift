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
    @Environment(\.dynamicTypeSize) private var typeSize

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
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.section - 4) {
                EditorSection(title: sp("Match status", "Stato partita"),
                              footer: preservesRecording ? sp("The status of a recorded result changes only after a manual correction.", "Lo stato di un risultato registrato cambia solo dopo una correzione manuale.") : nil) {
                    EditorChoiceGrid(title: sp("Match status", "Stato partita"), selection: $status,
                                     options: [MatchStatus.complete, .planned, .interrupted, .cancelled].map { (value: $0, label: $0.localizedName) },
                                     isEnabled: !preservesRecording)
                }
                lineup
                if status == .planned, let prediction = currentPrediction {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeading(title: sp("Match prediction", "Previsione partita"))
                        PredictionSummary(prediction: prediction)
                    }
                }
                if existing == nil {
                    NavigationLink { MatchBalanceView(library: library) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "sportscourt").font(.headline).foregroundStyle(Theme.accent)
                            Text(sp("Find balanced teams", "Trova squadre equilibrate")).font(.subheadline.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        .frame(minHeight: 28)
                        .surfaceCard(padding: 14)
                    }
                    .buttonStyle(.plain)
                }
                EditorSection(title: sp("When and where", "Quando e dove")) {
                    EditorRow(title: sp("Date and time", "Data e ora")) {
                        DatePicker(sp("Date and time", "Data e ora"), selection: $date).labelsHidden().tint(Theme.accent)
                    }
                    EditorDivider()
                    EditorTextField(title: sp("Court or location", "Campo o luogo"), text: $venue, prompt: sp("Optional", "Facoltativo"))
                    if status == .complete || status == .interrupted {
                        EditorDivider()
                        EditorTextField(title: sp("Duration in minutes", "Durata in minuti"), text: $durationMinutes, prompt: sp("Optional", "Facoltativa"), keyboard: .decimalPad)
                    }
                }
                if status == .complete || status == .interrupted { resultSection }
                rulesSection
                EditorSection(title: sp("Notes", "Note")) {
                    EditorTextField(title: sp("Your match notes", "Le tue note"), text: $notes, prompt: sp("Optional", "Facoltative"), multiline: true)
                }
                if status == .planned {
                    EditorSection(title: "Apple Watch",
                                  footer: sp("Apple Watch keeps the active match safe. New configurations are used for future matches.", "Apple Watch protegge la partita attiva. Le configurazioni vengono usate per le nuove partite.")) {
                        EditorToggle(title: sp("Send configuration to Apple Watch", "Invia configurazione ad Apple Watch"), isOn: $sendToWatch)
                    }
                }
            }
            .padding(Theme.Spacing.page)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
        .navigationTitle(existing == nil ? sp("New match", "Nuova partita") : sp("Edit match", "Modifica partita"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(sp("Cancel", "Annulla")) { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button(sp("Save", "Salva")) { save() }.fontWeight(.bold) }
        }
        .tint(Theme.accent)
        .confirmationDialog(sp("Replace recorded result?", "Sostituire il risultato registrato?"), isPresented: $confirmsConversion, titleVisibility: .visible) {
            Button(sp("Convert to manual result", "Converti in risultato manuale"), role: .destructive) { convertPoints = true; replaceLegacy = true }
            Button(sp("Cancel", "Annulla"), role: .cancel) { }
        } message: { Text(sp("Saving a manual correction replaces the original result and removes any point timeline. Player and date edits do not require conversion.", "Salvare una correzione manuale sostituisce il risultato originale e rimuove l’eventuale cronologia punti. Modificare giocatori e data non richiede la conversione.")) }
        .alert(sp("Check the match", "Controlla la partita"), isPresented: Binding(get: { validationMessage != nil }, set: { if !$0 { validationMessage = nil } })) {
            Button("OK") { validationMessage = nil }
        } message: { Text(validationMessage ?? "") }
    }

    // MARK: Line-up

    /// Both teams on a night court: each slot is a menu for the player and their actual side.
    private var lineup: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(sp("On court", "In campo"))
                .font(.scoreboard(.subheadline, weight: .bold)).foregroundStyle(.secondary)
                .padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 14) {
                teamLineup(.teamA)
                HStack(spacing: 10) {
                    Rectangle().fill(Theme.lime.opacity(0.35)).frame(height: 1.5)
                    Text("VS").font(.scoreboard(.caption, weight: .black)).foregroundStyle(Theme.lime)
                    Rectangle().fill(Theme.lime.opacity(0.35)).frame(height: 1.5)
                }
                .accessibilityHidden(true)
                teamLineup(.teamB)
            }
            .nightPanel(padding: 16)
        }
    }

    private func teamLineup(_ team: Team) -> some View {
        let indices = participants.indices.filter { participants[$0].team == team }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TeamMarker(team: team, size: 10)
                Text(team.localizedName).font(.caption.weight(.heavy)).foregroundStyle(Theme.team(team))
            }
            .accessibilityAddTraits(.isHeader)
            if typeSize.isAccessibilitySize {
                VStack(spacing: 10) { ForEach(indices, id: \.self) { slot($0) } }
            } else {
                HStack(alignment: .top, spacing: 10) { ForEach(indices, id: \.self) { slot($0) } }
            }
        }
    }

    private func slot(_ index: Int) -> some View {
        let participant = participants[index]
        let player = participant.playerID.flatMap { id in library.players.first(where: { $0.id == id }) }
        let title = participant.team.localizedName + " · " + sp("Player", "Giocatore") + " \(indexForTeam(index) + 1)"
        let name: String? = player?.displayName ?? (participant.name.isEmpty ? nil : participant.name)
        let shownName: String = name ?? sp("Guest", "Ospite")
        let value: String = shownName + ", " + sp("side", "lato") + " " + participant.side.localizedName
        let guestLabel: String = title + " · " + sp("guest name", "nome ospite")
        let isArchived = participant.playerID.map { id in !library.activePlayers.contains(where: { $0.id == id }) } ?? false
        let archivedLabel: String? = isArchived ? player.map { $0.displayName + " · " + sp("Archived", "Archiviato") } : nil
        return VStack(alignment: .leading, spacing: 8) {
            Menu {
                Picker(sp("Player", "Giocatore"), selection: $participants[index].playerID) {
                    Text(sp("Guest / unidentified", "Ospite / non identificato")).tag(UUID?.none)
                    ForEach(availablePlayers(for: index)) { player in Text(player.displayName).tag(Optional(player.id)) }
                    if let archivedLabel, let id = participant.playerID {
                        Text(archivedLabel).tag(Optional(id))
                    }
                }
                Picker(sp("Actual side", "Lato effettivo"), selection: $participants[index].side) {
                    ForEach([PlayingSide.unknown, .left, .right, .both], id: \.self) { Text($0.localizedName).tag($0) }
                }
                .pickerStyle(.menu)
            } label: {
                SlotLabel(player: player, name: name, side: participant.side, team: participant.team)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(value)
            .onChange(of: participants[index].playerID) { _, id in
                if let player = library.players.first(where: { $0.id == id }) {
                    participants[index].name = player.displayName
                    participants[index].side = player.preferredSide
                } else if id == nil {
                    participants[index].name = ""
                }
            }
            if participant.playerID == nil {
                TextField(sp("Guest name (optional)", "Nome ospite (facoltativo)"), text: $participants[index].name)
                    .font(.subheadline)
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(Theme.chalk.opacity(0.06), in: RoundedRectangle(cornerRadius: Theme.Radius.chip + 2, style: .continuous))
                    .accessibilityLabel(guestLabel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Players not already placed in another slot, so nobody appears twice.
    private func availablePlayers(for index: Int) -> [Player] {
        let taken = Set(participants.indices.filter { $0 != index }.compactMap { participants[$0].playerID })
        return library.activePlayers.filter { !taken.contains($0.id) }
    }

    private func indexForTeam(_ index: Int) -> Int { participants[..<index].filter { $0.team == participants[index].team }.count }

    // MARK: Rules

    private var rulesSection: some View {
        EditorSection(title: sp("Match rules", "Regole partita"),
                      footer: preservesRecording && existing?.importMetadata != nil
                        ? sp("Original set scores and explicit outcome are preserved, including nonstandard formats.", "Risultati dei set ed esito originale sono conservati, anche nei formati non standard.")
                        : preservesRecording && existing?.importMetadata?.scoringModeKnown == false
                        ? sp("Rule defaults are not evidence of the original match format.", "Le regole predefinite non descrivono il formato originale.") : nil) {
            if preservesRecording && existing?.importMetadata?.scoringModeKnown == false {
                EditorRow(title: sp("Scoring", "Punteggio")) { Text(sp("Not recorded", "Non registrato")).font(.subheadline).foregroundStyle(.secondary) }
            } else {
                EditorMenuRow(title: sp("Scoring", "Punteggio"), selection: $scoringMode, options: ScoringMode.allCases.map { (value: $0, label: $0.displayName) })
                    .disabled(preservesRecording)
            }
            if !(preservesRecording && existing?.importMetadata != nil) {
                EditorDivider()
                EditorRow(title: sp("Sets to win", "Set per vincere")) {
                    EditorCounter(title: sp("Sets to win", "Set per vincere"), value: $rules.setsToWin, range: 1...3)
                }
                .disabled(preservesRecording)
                EditorDivider()
                EditorRow(title: sp("Games per set", "Game per set")) {
                    EditorCounter(title: sp("Games per set", "Game per set"), value: $rules.gamesPerSet, range: 4...6, step: 2)
                }
                .onChange(of: rules.gamesPerSet) { _, value in rules.tieBreakAt = value }
                .disabled(preservesRecording)
            }
        }
    }

    // MARK: Result

    private var resultSection: some View {
        EditorSection(title: sp("Result", "Risultato"),
                      footer: status == .interrupted && !preservesRecording ? sp("An interrupted match has no winner. Recorded sets still contribute to activity statistics.", "Una partita interrotta non ha vincitore. I set registrati contribuiscono alle statistiche di attività.") : nil) {
            if preservesRecording {
                Label(hasPointHistory ? sp("Point history preserved", "Cronologia punti conservata") : sp("Historical result preserved", "Risultato storico conservato"), systemImage: "checkmark.shield.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                    .padding(.horizontal, 16).frame(minHeight: 52)
                EditorDivider()
                Button(role: .destructive) { confirmsConversion = true } label: {
                    Text(sp("Correct result manually…", "Correggi il risultato manualmente…")).font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                }
            } else {
                EditorToggle(title: sp("Enter set scores", "Inserisci i risultati dei set"), isOn: $detailed)
                if detailed {
                    ForEach($sets) { $set in
                        EditorDivider()
                        setRow($set)
                    }
                    EditorDivider()
                    Button { withAnimation(.snappy) { sets.append(SetResult(teamAGames: 0, teamBGames: 0)) } } label: {
                        Label(sp("Add set", "Aggiungi set"), systemImage: "plus.circle.fill").font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                    }
                    .disabled(sets.count >= 5)
                    if status == .complete {
                        EditorDivider()
                        EditorToggle(title: sp("Explicit / nonstandard result", "Esito esplicito / formato amatoriale"), isOn: $nonstandard)
                    }
                }
                if status == .complete && (!detailed || nonstandard) {
                    EditorDivider()
                    VStack(alignment: .leading, spacing: 0) {
                        Text(sp("Outcome", "Esito")).font(.subheadline.weight(.semibold)).padding(.horizontal, 16).padding(.top, 12)
                        EditorChoiceGrid(title: sp("Outcome", "Esito"), selection: $outcome, options: [
                            (MatchOutcome.teamA, sp("Team A wins", "Vince squadra A")),
                            (.teamB, sp("Team B wins", "Vince squadra B")),
                            (.draw, sp("Draw", "Pareggio")),
                            (.unknown, sp("Not recorded", "Non registrato"))
                        ])
                    }
                }
            }
        }
    }

    /// One set: games for each team with their colours, and a delete button.
    private func setRow(_ set: Binding<SetResult>) -> some View {
        let number = (sets.firstIndex(where: { $0.id == set.wrappedValue.id }) ?? 0) + 1
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(sp("Set", "Set") + " \(number)").font(.scoreboard(.subheadline, weight: .heavy))
                Spacer()
                Button(role: .destructive) { withAnimation(.snappy) { sets.removeAll { $0.id == set.wrappedValue.id } } } label: {
                    Image(systemName: "trash").font(.subheadline).frame(width: 44, height: 44)
                }
                .accessibilityLabel(sp("Delete set", "Elimina set") + " \(number)")
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { gameCounter(.teamA, set: set, number: number); Spacer(minLength: 0); gameCounter(.teamB, set: set, number: number) }
                VStack(alignment: .leading, spacing: 4) { gameCounter(.teamA, set: set, number: number); gameCounter(.teamB, set: set, number: number) }
            }
        }
        .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 6)
    }

    private func gameCounter(_ team: Team, set: Binding<SetResult>, number: Int) -> some View {
        HStack(spacing: 4) {
            TeamMarker(team: team, size: 9)
            Text(team == .teamA ? "A" : "B").font(.caption.weight(.heavy)).foregroundStyle(Theme.team(team)).accessibilityHidden(true)
            EditorCounter(title: sp("Set", "Set") + " \(number) · " + team.localizedName,
                          value: team == .teamA ? set.teamAGames : set.teamBGames, range: 0...30, tint: Theme.team(team))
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

/// The face of one line-up slot: avatar or guest mark, name and actual side.
private struct SlotLabel: View {
    let player: Player?
    let name: String?
    let side: PlayingSide
    let team: Team

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
        // Avatar above the name: the name gets the whole slot width, so long surnames don't break.
        VStack(alignment: .leading, spacing: 8) {
            avatar
            VStack(alignment: .leading, spacing: 2) {
                Text(name ?? sp("Guest", "Ospite"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(name == nil ? Color.secondary : Color.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(sp("Side", "Lato") + ": " + side.localizedName)
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
        .background(Theme.chalk.opacity(0.06), in: shape)
        .overlay(shape.strokeBorder(Theme.team(team).opacity(0.35), lineWidth: 1))
        .contentShape(Rectangle())
    }

    @ViewBuilder private var avatar: some View {
        if let player {
            PlayerAvatar(player: player, size: 36)
        } else {
            Image(systemName: "person.fill.questionmark")
                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                .frame(width: 36, height: 36)
                .background(Theme.chalk.opacity(0.08), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .accessibilityHidden(true)
        }
    }
}
