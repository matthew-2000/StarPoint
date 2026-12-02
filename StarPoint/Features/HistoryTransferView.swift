import SwiftUI
import UniformTypeIdentifiers

/// The file remains user-selected; personal history is never an application resource.
struct HistoryTransferView: View {
    let library: LibraryModel
    @State private var importing = false
    @State private var exporting = false
    @State private var exportFormat: HistoryImportFormat = .json
    @State private var document = HistoryDocument(data: Data())
    @State private var preview: ImportPresentation?
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                Label(sp("Your history, on your device", "Il tuo storico, sul tuo dispositivo"), systemImage: "externaldrive.badge.person.crop")
                    .font(.headline).foregroundStyle(Theme.accent)
                Text(sp("Import a local file, review the results and associate each identity before saving. Existing matches and Watch scoring remain available.", "Importa un file locale, controlla i risultati e associa ogni identità prima di salvare. Archivio esistente e punteggio Watch restano disponibili."))
                    .font(.subheadline).foregroundStyle(.secondary)
                Button { importing = true } label: {
                    Label(sp("Choose JSON or CSV…", "Scegli JSON o CSV…"), systemImage: "square.and.arrow.down")
                }
            }
            Section(sp("Export history", "Esporta storico")) {
                Text(playerCount(library.players.count) + " · " + matchCount(library.matches.count))
                Picker(sp("File format", "Formato file"), selection: $exportFormat) {
                    Text("JSON").tag(HistoryImportFormat.json)
                    Text("CSV").tag(HistoryImportFormat.csv)
                }
                Button { exportHistory() } label: {
                    Label(sp("Export archive…", "Esporta archivio…"), systemImage: "square.and.arrow.up")
                }
                Text(sp("Both formats preserve identities, original scores and provenance. CSV contains typed records with JSON payloads; it can be opened in a spreadsheet. Full device recovery, including Watch settings, is available in Local backup.", "Entrambi i formati conservano identità, punteggi originali e provenienza. Il CSV contiene record tipizzati con contenuti JSON ed è apribile in un foglio di calcolo. Per recuperare anche le impostazioni Watch usa Backup locale."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(sp("Missing data stays missing", "I dati mancanti restano mancanti")) {
                Text(sp("Displayed booking times do not establish actual playing duration. External platform levels are provenance only. Assumed years and overlapping intervals remain flagged until reviewed.", "Gli orari mostrati di prenotazione non indicano la durata reale di gioco. I livelli esterni restano dati di provenienza. Anni assunti e intervalli sovrapposti restano segnalati fino alla verifica."))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .tint(Theme.accent)
        .navigationTitle(sp("Import & export", "Importa ed esporta"))
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .commaSeparatedText, .plainText, .data]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let format: HistoryImportFormat = url.pathExtension.lowercased() == "csv" ? .csv : .json
                preview = ImportPresentation(value: try HistoricalImport.preview(data: data, format: format))
            } catch { message = historyMessage(error.localizedDescription) }
        }
        .fileExporter(isPresented: $exporting, document: document,
                      contentType: exportFormat == .csv ? .commaSeparatedText : .json,
                      defaultFilename: "StarPoint-History") { result in
            if case .failure(let error) = result { message = historyMessage(error.localizedDescription) }
        }
        .sheet(item: $preview) { item in
            NavigationStack { HistoryImportPreviewView(library: library, preview: item.value) }
        }
        .alert(sp("Local history", "Storico locale"), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: { Text(message ?? "") }
    }

    private func exportHistory() {
        do {
            document = HistoryDocument(data: try HistoricalImport.export(players: library.players, matches: library.matches, format: exportFormat))
            exporting = true
        } catch { message = historyMessage(error.localizedDescription) }
    }
}

private struct ImportPresentation: Identifiable {
    let id = UUID()
    let value: HistoryImportPreview
}

struct HistoryDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText, .plainText] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

private struct HistoryImportPreviewView: View {
    let library: LibraryModel
    let preview: HistoryImportPreview
    @Environment(\.dismiss) private var dismiss
    @State private var mapping: [UUID: UUID] = [:]
    @State private var confirmsYear = false
    @State private var message: String?
    @State private var saved = false

    var body: some View {
        Form {
            Section {
                HStack {
                    MetricLine(value: "\(preview.players.count)", title: sp("Identities", "Identità"))
                    MetricLine(value: "\(preview.matches.count)", title: sp("Matches", "Partite"))
                }
                Text(sp("Review every identity. Equal names never merge profiles automatically. Saved results are deduplicated; corrections already in your archive take priority.", "Controlla ogni identità. Nomi uguali non uniscono automaticamente i profili. I risultati duplicati vengono ignorati; le correzioni già in archivio hanno priorità."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(sp("Associate players", "Associa giocatori")) {
                ForEach(preview.players) { player in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(player.name).font(.headline)
                        if player.isOwner { Label(sp("Owner from file", "Proprietario indicato nel file"), systemImage: "person.crop.circle.badge.checkmark").font(.caption).foregroundStyle(Theme.accent) }
                        Picker(sp("Save as", "Salva come"), selection: selection(for: player.id)) {
                            Text(library.players.contains(where: { $0.id == player.id }) ? sp("Keep this identity", "Mantieni questa identità") : sp("Create separate profile", "Crea profilo distinto")).tag(UUID?.none)
                            ForEach(library.players) { existing in
                                Text(existing.displayName + " · " + String(existing.id.uuidString.prefix(6))).tag(Optional(existing.id))
                            }
                        }
                    }
                }
            }
            if preview.matches.contains(where: { $0.importMetadata?.yearAssumed == true }) {
                Section(sp("Date review", "Verifica delle date")) {
                    Toggle(sp("I verified the year shown in every record", "Ho verificato l’anno indicato in ogni record"), isOn: $confirmsYear)
                    Text(sp("Leave this off if the year is uncertain. Results still contribute to current ratings, but uncertain chronology is excluded from rating timelines and historical prediction checks.", "Lascia disattivato se l’anno è incerto. I risultati contribuiscono al rating attuale, ma la cronologia incerta è esclusa dai grafici del rating e dalla verifica delle previsioni storiche."))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if !preview.warnings.isEmpty {
                Section(sp("Review flags", "Segnalazioni da verificare")) {
                    ForEach(Array(preview.warnings.enumerated()), id: \.offset) { _, warning in
                        Label(historyMessage(warning), systemImage: "exclamationmark.triangle").font(.subheadline)
                    }
                }
            }
            Section(sp("Original results", "Risultati originali")) {
                ForEach(preview.matches) { match in
                    NavigationLink { ImportedRecordView(match: match) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(match.completedAt, format: .dateTime.day().month(.abbreviated).year().locale(appLocale)).font(.caption).foregroundStyle(.secondary)
                            ForEach([Team.teamA, .teamB], id: \.self) { team in
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    TeamMarker(team: team, size: 8)
                                    TeamNameStack(names: match.playerNames(team), team: team, font: .subheadline.weight(.semibold))
                                }
                            }
                            Text(match.sets.map { "\($0.teamAGames)–\($0.teamBGames)" }.joined(separator: "  ")).monospacedDigit()
                            Text(match.outcome == .teamA ? sp("Team A wins", "Vince squadra A") : match.outcome == .teamB ? sp("Team B wins", "Vince squadra B") : sp("No recorded winner", "Nessun vincitore registrato")).font(.caption)
                        }
                    }
                }
            }
        }
        .tint(Theme.accent)
        .navigationTitle(sp("Import preview", "Anteprima importazione"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(sp("Cancel", "Annulla")) { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button(sp("Import", "Importa")) { apply() }.disabled(saved) }
        }
        .onAppear {
            for player in preview.players where library.players.contains(where: { $0.id == player.id }) { mapping[player.id] = player.id }
        }
        .alert(sp("Local history", "Storico locale"), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil; if saved { dismiss() } } })) {
            Button("OK") { message = nil; if saved { dismiss() } }
        } message: { Text(message ?? "") }
    }

    private func selection(for id: UUID) -> Binding<UUID?> {
        Binding(get: { mapping[id] }, set: { mapping[id] = $0 })
    }
    private func apply() {
        do {
            let batch = try HistoricalImport.resolve(preview, mapping: mapping, existingPlayers: library.players, confirmYear: confirmsYear)
            let result = try library.importHistory(batch)
            saved = true
            message = "\(result.inserted) " + sp("matches imported", "partite importate") + " · \(result.duplicates) " + sp("duplicates skipped", "duplicati ignorati")
        } catch { message = historyMessage(error.localizedDescription) }
    }
}

func historyMessage(_ message: String) -> String {
    // Validation details are kept intact, including file-specific record keys.
    let translations: [String: String] = [
        "year_confirmation_required": "Anno assunto: da confermare. I risultati restano utilizzabili, la cronologia è provvisoria.",
        "overlapping_displayed_time": "Intervalli mostrati sovrapposti: verifica la cronologia.",
        "nonstandard_set_result": "Formato non standard: conserva e verifica il punteggio originale.",
        "scoring_mode_unknown": "Modalità di punteggio non registrata.",
        "displayed_start_unknown": "Orario iniziale non registrato: la data è un riferimento per l’ordinamento.",
        "outcome_score_disagreement": "Esito dichiarato diverso dalla maggioranza dei set: controlla la fonte e il formato.",
        "winner_disagrees_with_sets": "Vincitore diverso dai set: verifica la fonte.",
        "outcome_unknown": "Esito non registrato: escluso dal modello competitivo.",
        "Year 2026 assumed; not displayed.": "Anno 2026 assunto, non mostrato nella fonte.",
        "Displayed times are not verified actual play duration.": "Gli orari mostrati non indicano la durata effettiva verificata.",
        "Player levels are screenshot values, not verified pre/post-match ratings.": "I livelli sono valori delle schermate, non rating verificati prima o dopo la partita.",
        "Team order is screenshot order, not court side.": "L’ordine dei giocatori proviene dalla schermata, non indica il lato in campo.",
        "Winner copied from trophy.": "Il vincitore è riportato dal simbolo del trofeo.",
        "No Playtomic match IDs available.": "Identificativi delle partite Playtomic non disponibili.",
        "Only matches with all four participants identified in supplied roster included.": "Incluse solo partite con quattro partecipanti identificati nell’elenco fornito.",
        "File exceeds the 20 MB import limit.": "Il file supera il limite di importazione di 20 MB.",
        "Expected a JSON object.": "È richiesto un oggetto JSON.",
        "Unsupported history schema.": "Formato dello storico non supportato.",
        "A selected player no longer exists.": "Un giocatore selezionato non esiste più.",
        "Two imported identities cannot map to the same player.": "Due identità importate non possono essere associate allo stesso giocatore.",
        "Duplicate identities or invalid player registry.": "Identità duplicate o elenco giocatori non valido.",
        "A match refers to a player missing from the import registry.": "Una partita fa riferimento a un giocatore assente dall’elenco importato.",
        "Invalid Playtomic history schema.": "Formato dello storico Playtomic non valido.",
        "Invalid or repeated source player identity.": "Identità del giocatore di origine non valida o ripetuta.",
        "Invalid external level.": "Livello esterno non valido.",
        "Invalid actual duration.": "Durata reale non valida.",
        "CSV must be UTF-8.": "Il CSV deve usare la codifica UTF-8.",
        "Unsupported CSV columns. Use a StarPoint history CSV export.": "Colonne CSV non supportate. Usa un CSV esportato da StarPoint.",
        "CSV row has an incorrect column count.": "Una riga CSV contiene un numero di colonne errato."
    ]
    let english: [String: String] = [
        "year_confirmation_required": "Assumed year: confirmation required. Current ratings remain available; chronology is provisional.",
        "overlapping_displayed_time": "Overlapping displayed intervals: verify chronology.",
        "nonstandard_set_result": "Nonstandard format: preserve and review the original score.",
        "scoring_mode_unknown": "Scoring mode not recorded.",
        "displayed_start_unknown": "Start time not recorded: date is a sorting anchor.",
        "outcome_score_disagreement": "Reported outcome differs from the set majority: review source and format.",
        "winner_disagrees_with_sets": "Winner differs from set scores: review source.",
        "outcome_unknown": "Outcome not recorded: excluded from the competitive model."
    ]
    return sp(english[message] ?? message, translations[message] ?? localizedStorageMessage(message))
}

struct ImportedRecordView: View {
    let match: CompletedMatch
    var library: LibraryModel? = nil
    @State private var yearConfirmed = false
    @State private var overlapReviewed = false
    @State private var message: String?

    var body: some View {
        Form {
            if let metadata = match.importMetadata {
                Section(sp("Provenance", "Provenienza")) {
                    LabeledContent(sp("Source", "Fonte"), value: metadata.source)
                    if let key = metadata.importKey { LabeledContent(sp("Source key", "Chiave origine"), value: key).textSelection(.enabled) }
                    LabeledContent(sp("Scoring mode", "Modalità punteggio"), value: metadata.scoringModeKnown ? match.scoringMode.displayName : sp("Not recorded", "Non registrata"))
                    LabeledContent(sp("Actual duration", "Durata reale"), value: match.duration.map(minutesText) ?? sp("Not recorded", "Non registrata"))
                    if !metadata.sourceImages.isEmpty {
                        Text(sp("Source images", "Immagini di origine") + ": " + metadata.sourceImages.joined(separator: ", ")).font(.caption)
                    }
                }
                Section(sp("Dates and review", "Date e verifica")) {
                    Text(match.completedAt, format: .dateTime.day().month(.wide).year().locale(appLocale))
                    if let start = metadata.displayedStart {
                        LabeledContent(sp("Displayed interval", "Intervallo mostrato"), value: start + "–" + (metadata.displayedEnd ?? "?"))
                    }
                    if let zone = metadata.timezone { LabeledContent(sp("Assumed timezone", "Fuso orario assunto"), value: zone) }
                    Text(sp("Displayed times are source assertions, not measured playing times. The archive date is a sorting anchor. Correct the date in Edit when necessary.", "Gli orari mostrati provengono dalla fonte, non misurano il tempo giocato. La data in archivio serve per l’ordinamento. Correggila in Modifica se necessario."))
                        .font(.caption).foregroundStyle(.secondary)
                    if metadata.yearAssumed {
                        Toggle(sp("Year verified", "Anno verificato"), isOn: $yearConfirmed).disabled(library == nil)
                    }
                    if metadata.reviewFlags.contains("overlapping_displayed_time") {
                        Toggle(sp("I verified the conflicting chronology", "Ho verificato la cronologia in conflitto"), isOn: $overlapReviewed).disabled(library == nil)
                        Text(sp("Confirm only after checking the original evidence and correcting dates or times as needed. No order is inferred from overlapping bookings.", "Conferma dopo aver controllato le fonti e corretto date o orari se necessario. Le prenotazioni sovrapposte non determinano un ordine certo."))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(Array(metadata.reviewFlags.filter { $0 != "overlap_reviewed" }.enumerated()), id: \.offset) { _, flag in
                        Label(historyMessage(flag), systemImage: "flag").font(.caption)
                    }
                    if let library {
                        Button(sp("Save verification", "Salva verifica")) {
                            var updated = match
                            updated.importMetadata?.yearConfirmed = yearConfirmed
                            updated.importMetadata?.reviewFlags.removeAll { $0 == "overlap_reviewed" }
                            if overlapReviewed { updated.importMetadata?.reviewFlags.append("overlap_reviewed") }
                            updated.updatedAt = Date()
                            if library.saveMatch(updated) { message = sp("Verification saved. Analysis updated.", "Verifica salvata. Analisi aggiornata.") }
                        }
                    }
                }
                if !metadata.externalLevels.isEmpty {
                    Section(sp("External levels", "Livelli esterni")) {
                        ForEach(metadata.externalLevels.keys.sorted(), id: \.self) { key in
                            LabeledContent(key, value: metadata.externalLevels[key]!.formatted())
                        }
                        Text(sp("Playtomic screenshot values. They are never used as StarPoint skill ratings or as a prior.", "Valori riportati nelle schermate Playtomic. Non vengono usati come rating StarPoint né come distribuzione iniziale."))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section(sp("Original source record", "Record originale della fonte")) {
                    Text(metadata.rawRecordJSON).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    Text(sp("The original record is retained even after local corrections.", "Il record originale viene conservato anche dopo le correzioni locali.")).font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Section { Text(sp("No external provenance recorded.", "Nessuna provenienza esterna registrata.")) }
            }
        }
        .tint(Theme.accent)
        .navigationTitle(sp("Source & verification", "Fonte e verifica"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            yearConfirmed = match.importMetadata?.yearConfirmed ?? false
            overlapReviewed = match.importMetadata?.reviewFlags.contains("overlap_reviewed") ?? false
        }
        .alert(sp("Local history", "Storico locale"), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: { Text(message ?? "") }
    }
}
