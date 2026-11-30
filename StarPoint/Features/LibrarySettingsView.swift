import SwiftUI
import UniformTypeIdentifiers

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct LibrarySettingsView: View {
    @Bindable var library: LibraryModel
    @Environment(\.dismiss) private var dismiss
    @State private var exporting = false
    @State private var importing = false
    @State private var document = BackupDocument(data: Data())
    @State private var pendingImport: Data?
    @State private var confirmsRestore = false
    @State private var message: String?

    var body: some View {
        Form {
            Section(sp("Default match rules", "Regole predefinite")) {
                Picker(sp("Scoring", "Punteggio"), selection: $library.settings.scoringMode) {
                    ForEach(ScoringMode.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                Stepper(sp("Sets to win", "Set per vincere") + ": \(library.settings.rules.setsToWin)", value: $library.settings.rules.setsToWin, in: 1...3)
                Stepper(sp("Games per set", "Game per set") + ": \(library.settings.rules.gamesPerSet)", value: $library.settings.rules.gamesPerSet, in: 4...6, step: 2)
                    .onChange(of: library.settings.rules.gamesPerSet) { _, value in library.settings.rules.tieBreakAt = value }
            }
            Section {
                Button { if library.sendConfiguration() { message = sp("Settings and player registry are queued for Apple Watch.", "Impostazioni e giocatori sono in coda per Apple Watch.") } } label: { Label(sp("Send settings to Apple Watch", "Invia impostazioni ad Apple Watch"), systemImage: "applewatch") }
            } footer: { Text(sp("The watch always saves points locally and can play offline. Transfers resume automatically when devices connect.", "Il Watch salva sempre i punti localmente e funziona offline. I trasferimenti riprendono quando i dispositivi si collegano.")) }
            Section(sp("Local files", "File locali")) {
                NavigationLink { HistoryTransferView(library: library) } label: {
                    Label(sp("Import & export history", "Importa ed esporta storico"), systemImage: "arrow.up.arrow.down.document")
                }
            }
            Section(sp("Local backup", "Backup locale")) {
                Button { exportBackup() } label: { Label(sp("Export backup", "Esporta backup"), systemImage: "square.and.arrow.up") }
                Button { importing = true } label: { Label(sp("Import backup…", "Importa backup…"), systemImage: "square.and.arrow.down") }
                Text(sp("Keep a copy of your players, settings and match archive in a location you choose. No cloud service is required by StarPoint.", "Conserva giocatori, impostazioni e archivio in un file nella posizione che scegli. StarPoint non richiede servizi cloud.")).font(.caption).foregroundStyle(.secondary)
            }
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("StarPoint").font(.system(.title, design: .rounded, weight: .bold))
                    Text(sp("Effortless during play. Insightful after play.", "Semplice in campo. Ricco di significato dopo.")).font(.subheadline).foregroundStyle(.secondary)
                    Text(sp("Personal. Offline. Yours.", "Personale. Offline. Tuo.")).font(.caption.weight(.semibold)).foregroundStyle(CourtStyle.teal)
                }.padding(.vertical, 8)
            }
        }
        .navigationTitle(sp("Settings", "Impostazioni"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(sp("Done", "Fine")) { library.saveSettings(); dismiss() } } }
        .onChange(of: library.settings) { _, _ in library.saveSettings() }
        .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "StarPoint-Backup") { result in
            if case .failure(let error) = result { message = localizedStorageMessage(error.localizedDescription) }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let hasAccess = url.startAccessingSecurityScopedResource()
                defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                pendingImport = try Data(contentsOf: url)
                confirmsRestore = true
            } catch { message = localizedStorageMessage(error.localizedDescription) }
        }
        .confirmationDialog(sp("Restore this backup?", "Ripristinare questo backup?"), isPresented: $confirmsRestore, titleVisibility: .visible) {
            Button(sp("Restore backup", "Ripristina backup"), role: .destructive) { restoreBackup() }
            Button(sp("Cancel", "Annulla"), role: .cancel) { pendingImport = nil }
        } message: { Text(sp("The backup will be validated before applying it. A recovery copy of existing data is retained locally.", "Il backup verrà validato prima del ripristino. Una copia recuperabile dei dati esistenti viene conservata localmente.")) }
        .alert(sp("StarPoint", "StarPoint"), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") { message = nil } } message: { Text(message ?? "") }
    }
    private func exportBackup() {
        do { document = BackupDocument(data: try library.backup()); exporting = true }
        catch { message = localizedStorageMessage(error.localizedDescription) }
    }
    private func restoreBackup() {
        guard let data = pendingImport else { return }
        do { try library.restore(data); message = sp("Backup restored.", "Backup ripristinato.") }
        catch { message = localizedStorageMessage(error.localizedDescription) }
        pendingImport = nil
    }
}
