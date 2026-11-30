import Foundation

protocol ActiveMatchStorage {
    func loadActiveMatch() -> Match?
    func saveActiveMatch(_ match: Match)
    func clearActiveMatch()
    func loadCompletedMatches() -> [CompletedMatch]
    func saveCompletedMatch(_ match: CompletedMatch)
    func clearCompletedMatches()
    func persistActiveMatch(_ match: Match) -> Bool
    func persistCompletedMatch(_ match: CompletedMatch) -> Bool
    func persistClearActiveMatch() -> Bool
}

extension ActiveMatchStorage {
    func persistActiveMatch(_ match: Match) -> Bool { saveActiveMatch(match); return true }
    func persistCompletedMatch(_ match: CompletedMatch) -> Bool { saveCompletedMatch(match); return true }
    func persistClearActiveMatch() -> Bool { clearActiveMatch(); return true }
}

/// All mutations are made on the app's main actor; each JSON replacement is atomic.
/// Corrupt inputs are moved to Recovery before a new file may be written.
final class LocalMatchStore: ActiveMatchStorage, MatchSettingsStorage {
    static let shared = LocalMatchStore()
    private static let schemaVersion = 1
    let directoryURL: URL
    private let fileManager: FileManager
    private let legacyDefaults: UserDefaults?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private(set) var lastError: String?
    private var blockedFiles: Set<String> = []
    func clearError() { lastError = nil }

    private struct Envelope<Value: Codable>: Codable {
        var schemaVersion: Int = 1
        var value: Value
    }

    private struct HistoryArchive: Codable {
        var matches: [CompletedMatch] = []
        var deletedIDs: Set<UUID> = []
        var importedDeletionKeys: Set<String> = []
        init(matches: [CompletedMatch] = [], deletedIDs: Set<UUID> = [], importedDeletionKeys: Set<String> = []) {
            self.matches = matches
            self.deletedIDs = deletedIDs
            self.importedDeletionKeys = importedDeletionKeys
        }
        private enum CodingKeys: String, CodingKey { case matches, deletedIDs, importedDeletionKeys }
        init(from decoder: Decoder) throws {
            if let array = try? decoder.singleValueContainer().decode([CompletedMatch].self) {
                matches = array; deletedIDs = []; importedDeletionKeys = []; return
            }
            let container = try decoder.container(keyedBy: CodingKeys.self)
            matches = try container.decode([CompletedMatch].self, forKey: .matches)
            deletedIDs = try container.decodeIfPresent(Set<UUID>.self, forKey: .deletedIDs) ?? []
            importedDeletionKeys = try container.decodeIfPresent(Set<String>.self, forKey: .importedDeletionKeys) ?? []
        }
    }

    struct TransferLedger: Codable {
        var pending: [CompletedMatch] = []
        var acknowledged: Set<UUID> = []
        var receivedConfigurationRevision: Date?
    }

    private struct Backup: Codable {
        var schemaVersion = 1
        var exportedAt = Date()
        var activeMatch: Match?
        var history: HistoryArchive
        var players: [Player]
        var settings: MatchSettings
        var configuredMatch: CompletedMatch?
    }

    enum StoreError: LocalizedError {
        case unsupportedVersion, invalidBackup, writeFailed
        var errorDescription: String? {
            switch self {
            case .unsupportedVersion: return "This data was saved by a newer version of StarPoint."
            case .invalidBackup: return "The backup contains inconsistent or duplicate data."
            case .writeFailed: return "StarPoint could not save the data. Your previous data is preserved."
            }
        }
    }

    init(directoryURL: URL? = nil, fileManager: FileManager = .default, legacyDefaults: UserDefaults? = .standard) {
        self.fileManager = fileManager
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fileManager.temporaryDirectory
        self.directoryURL = directoryURL ?? base.appendingPathComponent("StarPoint", isDirectory: true)
        self.legacyDefaults = legacyDefaults
        recoverInterruptedImport()
    }

    func loadActiveMatch() -> Match? {
        if let match = load(Match.self, name: "activeMatch.json") {
            // Keep a scored match whose final point completed the match: it still needs review/save.
            guard match.status == .active || (match.status == .complete && !match.history.isEmpty) else {
                quarantineFile(name: "activeMatch.json")
                return nil
            }
            return match
        }
        guard let data = legacyDefaults?.data(forKey: "activeMatch") else { return nil }
        guard let match = try? decoder.decode(Match.self, from: data), match.status == .active else {
            quarantineLegacy(data, key: "activeMatch"); return nil
        }
        if persistActiveMatch(match) { legacyDefaults?.removeObject(forKey: "activeMatch") }
        return match
    }

    func saveActiveMatch(_ match: Match) { _ = persistActiveMatch(match) }
    @discardableResult func persistActiveMatch(_ match: Match) -> Bool {
        guard validActive(match), save(match, name: "activeMatch.json") else { return false }
        legacyDefaults?.removeObject(forKey: "activeMatch")
        return true
    }
    func clearActiveMatch() { _ = persistClearActiveMatch() }
    @discardableResult func persistClearActiveMatch() -> Bool {
        guard remove(name: "activeMatch.json") else { return false }
        legacyDefaults?.removeObject(forKey: "activeMatch")
        return true
    }

    private func loadHistory() -> HistoryArchive {
        if var history = load(HistoryArchive.self, name: "completedMatches.json") {
            history.deletedIDs.formUnion(load(Set<UUID>.self, name: "deletedMatches.json") ?? [])
            return history
        }
        guard let data = legacyDefaults?.data(forKey: "completedMatches") else {
            return HistoryArchive(deletedIDs: load(Set<UUID>.self, name: "deletedMatches.json") ?? [])
        }
        let matches: [CompletedMatch]
        // Match and CompletedMatch have permissive legacy decoders: inspect the shape first.
        if let object = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]], object.first?["teamA"] != nil,
           let old = try? decoder.decode([Match].self, from: data) {
            matches = old.map { active in
                var record = CompletedMatch(match: active)
                record.source = .legacy
                record.granularity = .outcome
                record.status = .complete
                record.outcome = .unknown
                record.startedAt = nil
                record.duration = nil
                record.events = []
                record.sets = []
                return record
            }
        } else if let old = try? decoder.decode([CompletedMatch].self, from: data) {
            matches = old
        } else {
            quarantineLegacy(data, key: "completedMatches"); return HistoryArchive()
        }
        let history = HistoryArchive(matches: deduplicated(matches))
        if save(history, name: "completedMatches.json") { legacyDefaults?.removeObject(forKey: "completedMatches") }
        return history
    }

    func loadCompletedMatches() -> [CompletedMatch] {
        let history = loadHistory()
        return deduplicated(history.matches).filter { !history.deletedIDs.contains($0.id) }
    }
    func saveCompletedMatch(_ match: CompletedMatch) { _ = persistCompletedMatch(match) }

    /// Import from Watch is append-only. A retransmission cannot overwrite iPhone corrections.
    @discardableResult func persistCompletedMatch(_ match: CompletedMatch) -> Bool {
        var history = loadHistory()
        guard !history.deletedIDs.contains(match.id) else { return true }
        if let index = history.matches.firstIndex(where: { $0.id == match.id }) {
            let previous = history.matches[index]
            guard previous.status == .planned && match.source == .watch &&
                    (match.status == .complete || match.status == .interrupted) else { return true }
            guard valid(match) else { lastError = StoreError.invalidBackup.localizedDescription; return false }
            history.matches[index] = match
        } else {
            guard valid(match) else { lastError = StoreError.invalidBackup.localizedDescription; return false }
            history.matches.append(match)
        }
        guard save(history, name: "completedMatches.json") else { return false }
        legacyDefaults?.removeObject(forKey: "completedMatches")
        return true
    }

    @discardableResult func upsertCompletedMatch(_ match: CompletedMatch) -> Bool {
        guard valid(match) else { lastError = StoreError.invalidBackup.localizedDescription; return false }
        var history = loadHistory()
        guard !history.deletedIDs.contains(match.id) else {
            lastError = "This match has already been deleted."; return false
        }
        if let index = history.matches.firstIndex(where: { $0.id == match.id }) {
            history.matches[index] = match
        } else { history.matches.append(match) }
        guard save(history, name: "completedMatches.json") else { return false }
        if match.status != .planned, loadConfiguredMatch()?.id == match.id, !clearConfiguredMatch(markConsumed: false) { return false }
        return true
    }

    @discardableResult func deleteCompletedMatch(id: UUID) -> Bool {
        var history = loadHistory()
        history.deletedIDs.insert(id)
        if let match = history.matches.first(where: { $0.id == id }) {
            history.importedDeletionKeys.formUnion(match.importMetadata?.duplicateKeys ?? [])
            history.importedDeletionKeys.insert("content:\(HistoricalImport.fingerprint(match))")
        }
        history.matches.removeAll { $0.id == id }
        guard save(history, name: "completedMatches.json") else { return false }
        if loadConfiguredMatch()?.id == id, !clearConfiguredMatch(markConsumed: false) { return false }
        return true
    }

    func clearCompletedMatches() {
        // Keep the legacy deletion sidecar, and retain UUID/content keys in the atomic history envelope.
        let history = loadHistory()
        let deleted = history.deletedIDs.union(history.matches.map(\.id)).union(load(Set<UUID>.self, name: "deletedMatches.json") ?? [])
        guard save(deleted, name: "deletedMatches.json") else { return }
        var cleared = HistoryArchive(deletedIDs: deleted, importedDeletionKeys: history.importedDeletionKeys)
        for match in history.matches {
            cleared.importedDeletionKeys.formUnion(match.importMetadata?.duplicateKeys ?? [])
            cleared.importedDeletionKeys.insert("content:\(HistoricalImport.fingerprint(match))")
        }
        if save(cleared, name: "completedMatches.json") { legacyDefaults?.removeObject(forKey: "completedMatches") }
    }

    func loadPlayers() -> [Player] { load([Player].self, name: "players.json") ?? [] }
    @discardableResult func savePlayers(_ players: [Player]) -> Bool {
        guard Set(players.map(\.id)).count == players.count, players.filter(\.isOwner).count <= 1,
              players.allSatisfy({ !$0.firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            lastError = StoreError.invalidBackup.localizedDescription; return false
        }
        return save(players, name: "players.json")
    }

    func loadMatchSettings() -> MatchSettings {
        if let settings = load(MatchSettings.self, name: "matchSettings.json") { return settings.normalized }
        guard let data = legacyDefaults?.data(forKey: "matchSettings") else { return .default }
        guard let settings = try? decoder.decode(MatchSettings.self, from: data) else {
            quarantineLegacy(data, key: "matchSettings"); return .default
        }
        if persistMatchSettings(settings) { legacyDefaults?.removeObject(forKey: "matchSettings") }
        return settings.normalized
    }
    func saveMatchSettings(_ settings: MatchSettings) { _ = persistMatchSettings(settings) }
    @discardableResult func persistMatchSettings(_ settings: MatchSettings) -> Bool {
        guard validSettings(settings), save(settings.normalized, name: "matchSettings.json") else { return false }
        legacyDefaults?.removeObject(forKey: "matchSettings")
        return true
    }

    func loadConfiguredMatch() -> CompletedMatch? { load(CompletedMatch.self, name: "configuredMatch.json") }
    @discardableResult func saveConfiguredMatch(_ match: CompletedMatch) -> Bool {
        guard match.status == .planned, valid(match) else { lastError = StoreError.invalidBackup.localizedDescription; return false }
        let consumed = load(Set<UUID>.self, name: "consumedConfigurations.json") ?? []
        guard !consumed.contains(match.id) else { return true }
        return save(match, name: "configuredMatch.json")
    }
    @discardableResult func clearConfiguredMatch(markConsumed: Bool = true) -> Bool {
        if markConsumed, let match = loadConfiguredMatch() {
            var consumed = load(Set<UUID>.self, name: "consumedConfigurations.json") ?? []
            consumed.insert(match.id)
            guard save(consumed, name: "consumedConfigurations.json") else { return false }
        }
        return remove(name: "configuredMatch.json")
    }

    func loadTransferLedger() -> TransferLedger { load(TransferLedger.self, name: "transfers.json") ?? TransferLedger() }
    @discardableResult func saveTransferLedger(_ ledger: TransferLedger) -> Bool { save(ledger, name: "transfers.json") }

    func exportBackup() throws -> Data {
        let backup = Backup(activeMatch: loadActiveMatch(), history: loadHistory(), players: loadPlayers(), settings: loadMatchSettings(), configuredMatch: loadConfiguredMatch())
        guard blockedFiles.isEmpty else { throw StoreError.unsupportedVersion }
        try validate(backup)
        return try encoder.encode(backup)
    }

    /// Merges a reviewed history using the existing full-library import journal.
    /// No participant names are used for matching. Durable deletions survive reimports.
    func importHistory(_ batch: HistoryImportBatch) throws -> HistoryImportResult {
        var backup = try decoder.decode(Backup.self, from: exportBackup())
        guard Set(batch.players.map(\.id)).count == batch.players.count else { throw StoreError.invalidBackup }
        let knownPlayers = Set(batch.players.map(\.id))
        guard batch.matches.allSatisfy({ $0.participants.compactMap(\.playerID).allSatisfy(knownPlayers.contains) }) else { throw StoreError.invalidBackup }
        var seenIDs = Set(backup.history.matches.map(\.id)).union(backup.history.deletedIDs)
        var seenKeys = backup.history.importedDeletionKeys
        for match in backup.history.matches {
            seenKeys.formUnion(match.importMetadata?.duplicateKeys ?? [])
            seenKeys.insert("content:\(HistoricalImport.fingerprint(match))")
        }
        var inserted = 0
        var duplicates = 0
        for var match in batch.matches {
            guard valid(match) else { throw StoreError.invalidBackup }
            if match.importMetadata == nil {
                match.importMetadata = MatchImportMetadata(source: "starpoint_history", importKey: match.id.uuidString,
                    fingerprint: HistoricalImport.fingerprint(match), rawRecordJSON: String(decoding: try encoder.encode(match), as: UTF8.self),
                    yearAssumed: false, yearConfirmed: true, displayedStart: nil, displayedEnd: nil, timezone: nil,
                    sourceImages: [], reviewFlags: [], externalLevels: [:], scoringModeKnown: true, importedAt: Date())
            }
            let keys = (match.importMetadata?.duplicateKeys ?? []).union(["content:\(HistoricalImport.fingerprint(match))"])
            if seenIDs.contains(match.id) || !seenKeys.isDisjoint(with: keys) { duplicates += 1; continue }
            backup.history.matches.append(match)
            seenIDs.insert(match.id); seenKeys.formUnion(keys); inserted += 1
        }
        // The reviewed roster is part of the import, including unused/archived profiles.
        let newlyReferenced = Set(backup.history.matches.flatMap { $0.participants.compactMap(\.playerID) })
        let previousIDs = Set(backup.players.map(\.id))
        let ownerID = batch.players.first(where: \.isOwner)?.id
        for player in batch.players where batch.preservesUnreferencedPlayers || previousIDs.contains(player.id) || newlyReferenced.contains(player.id) {
            if !previousIDs.contains(player.id) { backup.players.append(player) }
        }
        if let ownerID, backup.players.contains(where: { $0.id == ownerID }) {
            for i in backup.players.indices { backup.players[i].isOwner = backup.players[i].id == ownerID }
        }
        try validate(backup)
        try importBackup(encoder.encode(backup))
        return HistoryImportResult(inserted: inserted, duplicates: duplicates)
    }

    /// Validates first, then journals the full replacement. A restart completes interrupted imports.
    func importBackup(_ data: Data) throws {
        let backup = try decoder.decode(Backup.self, from: data)
        try validate(backup)
        try fileManager.createDirectory(at: directoryURL.appendingPathComponent("Recovery"), withIntermediateDirectories: true)
        let original = try exportBackup()
        try original.write(to: directoryURL.appendingPathComponent("Recovery/before-import-\(UUID().uuidString).json"), options: .atomic)
        try data.write(to: directoryURL.appendingPathComponent("pendingImport.json"), options: .atomic)
        guard apply(backup) else { throw StoreError.writeFailed }
        _ = remove(name: "pendingImport.json")
    }

    private func validate(_ backup: Backup) throws {
        guard backup.schemaVersion == Self.schemaVersion else { throw StoreError.unsupportedVersion }
        guard Set(backup.players.map(\.id)).count == backup.players.count,
              backup.players.filter(\.isOwner).count <= 1,
              backup.players.allSatisfy({ !$0.firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }),
              Set(backup.history.matches.map(\.id)).count == backup.history.matches.count,
              backup.history.matches.allSatisfy(valid), validSettings(backup.settings),
              backup.activeMatch.map({ ($0.status == .active || $0.status == .complete) && validActive($0) }) ?? true,
              backup.configuredMatch.map({ $0.status == .planned && valid($0) }) ?? true else { throw StoreError.invalidBackup }
    }

    private func apply(_ backup: Backup) -> Bool {
        // Restoring an explicitly selected snapshot also restores that snapshot's deletion state.
        // The import journal makes this replacement recoverable if the process is interrupted.
        guard remove(name: "deletedMatches.json") else { return false }
        guard save(backup.history, name: "completedMatches.json"), save(backup.players, name: "players.json"),
              save(backup.settings, name: "matchSettings.json") else { return false }
        if let active = backup.activeMatch {
            guard save(active, name: "activeMatch.json") else { return false }
        } else if !remove(name: "activeMatch.json") { return false }
        if let configured = backup.configuredMatch {
            guard save(configured, name: "configuredMatch.json") else { return false }
        } else if !remove(name: "configuredMatch.json") { return false }
        return true
    }

    private func recoverInterruptedImport() {
        let url = directoryURL.appendingPathComponent("pendingImport.json")
        guard fileManager.fileExists(atPath: url.path) else { return }
        do {
            let backup = try decoder.decode(Backup.self, from: Data(contentsOf: url))
            try validate(backup)
            if apply(backup) { _ = remove(name: "pendingImport.json") }
        } catch { lastError = error.localizedDescription }
    }

    private func validSettings(_ settings: MatchSettings) -> Bool {
        let ids = settings.participants.compactMap(\.playerID)
        let valid = settings.rules.isValid && Set(ids).count == ids.count && settings.participants.count <= 4 &&
            settings.participants.filter { $0.team == .teamA }.count <= 2 && settings.participants.filter { $0.team == .teamB }.count <= 2
        if !valid { lastError = StoreError.invalidBackup.localizedDescription }
        return valid
    }

    private func validActive(_ match: Match) -> Bool {
        guard match.rules.isValid, [match.teamA.points, match.teamA.games, match.teamA.sets,
                                    match.teamB.points, match.teamB.games, match.teamB.sets].allSatisfy({ $0 >= 0 }),
              let encoded = try? encoder.encode(match), (try? decoder.decode(Match.self, from: encoded)) != nil else {
            lastError = StoreError.invalidBackup.localizedDescription; return false
        }
        return true
    }

    private func valid(_ match: CompletedMatch) -> Bool {
        let knownIDs = match.participants.compactMap(\.playerID)
        return match.validationErrors.isEmpty && match.teamASets >= 0 && match.teamBSets >= 0 && match.teamAGames >= 0 && match.teamBGames >= 0 &&
            match.sets.allSatisfy { $0.teamAGames >= 0 && $0.teamBGames >= 0 } &&
            Set(knownIDs).count == knownIDs.count && match.participants.count <= 4
    }

    private func deduplicated(_ matches: [CompletedMatch]) -> [CompletedMatch] {
        var seen = Set<UUID>()
        return matches.filter { seen.insert($0.id).inserted }
    }

    private func load<Value: Codable>(_ type: Value.Type, name: String) -> Value? {
        let url = directoryURL.appendingPathComponent(name)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        do {
            let data = try Data(contentsOf: url)
            if let object = try JSONSerialization.jsonObject(with: data) as? [String: Any], object["schemaVersion"] != nil {
                guard (object["schemaVersion"] as? Int) == Self.schemaVersion else {
                    blockedFiles.insert(name)
                    lastError = StoreError.unsupportedVersion.localizedDescription
                    return nil
                }
                return try decoder.decode(Envelope<Value>.self, from: data).value
            }
            let value = try decoder.decode(Value.self, from: data)
            // Persist synthesized legacy defaults once, so absent legacy IDs never change on reload.
            let recovery = directoryURL.appendingPathComponent("Recovery", isDirectory: true)
            try fileManager.createDirectory(at: recovery, withIntermediateDirectories: true)
            try data.write(to: recovery.appendingPathComponent("migration-\(UUID().uuidString)-\(name)"), options: .atomic)
            _ = save(value, name: name)
            return value
        } catch {
            lastError = "\(name): \(error.localizedDescription)"
            quarantineFile(name: name)
            return nil
        }
    }

    @discardableResult private func save<Value: Codable>(_ value: Value, name: String) -> Bool {
        guard !blockedFiles.contains(name) else { return false }
        do {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            let destination = directoryURL.appendingPathComponent(name)
            if fileManager.fileExists(atPath: destination.path) {
                let previousData = try Data(contentsOf: destination)
                if let previousObject = try? JSONSerialization.jsonObject(with: previousData) {
                    if let object = previousObject as? [String: Any], let version = object["schemaVersion"] as? Int,
                       version != Self.schemaVersion {
                        blockedFiles.insert(name)
                        lastError = StoreError.unsupportedVersion.localizedDescription
                        return false
                    }
                } else {
                    quarantineFile(name: name)
                    guard !blockedFiles.contains(name) else { return false }
                }
            }
            // Preserve clear-all tombstones for compatibility with the legacy clear API.
            if name == "completedMatches.json", let archive = value as? HistoryArchive {
                var merged = archive
                merged.deletedIDs.formUnion(load(Set<UUID>.self, name: "deletedMatches.json") ?? [])
                try encoder.encode(Envelope(value: merged)).write(to: directoryURL.appendingPathComponent(name), options: .atomic)
            } else {
                try encoder.encode(Envelope(value: value)).write(to: directoryURL.appendingPathComponent(name), options: .atomic)
            }
            return true
        } catch { lastError = error.localizedDescription; return false }
    }

    @discardableResult private func remove(name: String) -> Bool {
        let url = directoryURL.appendingPathComponent(name)
        guard fileManager.fileExists(atPath: url.path) else { return true }
        do { try fileManager.removeItem(at: url); return true }
        catch { lastError = error.localizedDescription; return false }
    }

    private func quarantineFile(name: String) {
        let url = directoryURL.appendingPathComponent(name)
        guard fileManager.fileExists(atPath: url.path) else { return }
        do {
            let recovery = directoryURL.appendingPathComponent("Recovery", isDirectory: true)
            try fileManager.createDirectory(at: recovery, withIntermediateDirectories: true)
            try fileManager.moveItem(at: url, to: recovery.appendingPathComponent("\(UUID().uuidString)-\(name)"))
        } catch {
            blockedFiles.insert(name)
            lastError = error.localizedDescription
        }
    }

    private func quarantineLegacy(_ data: Data, key: String) {
        do {
            let recovery = directoryURL.appendingPathComponent("Recovery", isDirectory: true)
            try fileManager.createDirectory(at: recovery, withIntermediateDirectories: true)
            try data.write(to: recovery.appendingPathComponent("\(UUID().uuidString)-legacy-\(key).json"), options: .atomic)
            legacyDefaults?.removeObject(forKey: key)
            lastError = "Some older data could not be read. The original is preserved in Recovery."
        } catch { lastError = error.localizedDescription }
    }
}
