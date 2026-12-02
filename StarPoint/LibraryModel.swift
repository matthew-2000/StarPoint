import Foundation
import Observation

@MainActor @Observable
final class LibraryModel {
    var players: [Player] = []
    var matches: [CompletedMatch] = []
    var competitive = CompetitiveEngine.analyze(players: [], matches: [])
    var settings = MatchSettings.default
    var error: String?
    var notice: String?
    private let storage: LocalMatchStore
    let transport: WatchConnectivitySyncTransport

    init(storage: LocalMatchStore? = nil) {
        let storage = storage ?? LocalMatchStore.shared
        self.storage = storage
        transport = WatchConnectivitySyncTransport(store: storage)
        reload()
        transport.onCompletedMatchReceived = { [weak self] _ in self?.reload() }
        transport.onLiveMatchReceived = { snapshot in LiveMatchPresenter.shared.receive(snapshot) }
        transport.activate()
        sendConfiguration()
    }

    var owner: Player? { players.first(where: { $0.isOwner }) }
    var activePlayers: [Player] { players.filter { !$0.isArchived }.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending } }
    var sortedMatches: [CompletedMatch] { matches.sorted { $0.completedAt > $1.completedAt } }

    func reload() {
        players = storage.loadPlayers()
        matches = storage.loadCompletedMatches()
        settings = storage.loadMatchSettings()
        competitive = CompetitiveEngine.analyze(players: players, matches: matches)
        if let message = storage.lastError { error = localizedStorageMessage(message) }
    }

    @discardableResult func savePlayer(_ player: Player) -> Bool {
        var updated = players
        if player.isOwner {
            for index in updated.indices { updated[index].isOwner = false }
        }
        if let index = updated.firstIndex(where: { $0.id == player.id }) { updated[index] = player }
        else { updated.append(player) }
        guard storage.savePlayers(updated) else { error = storage.lastError.map(localizedStorageMessage); return false }
        reload()
        transport.sendPlayers(players)
        return true
    }

    @discardableResult func saveMatch(_ match: CompletedMatch) -> Bool {
        guard storage.upsertCompletedMatch(match) else { error = storage.lastError.map(localizedStorageMessage); return false }
        reload()
        sendConfiguration()
        return true
    }

    @discardableResult func deleteMatch(_ match: CompletedMatch) -> Bool {
        guard storage.deleteCompletedMatch(id: match.id) else { error = storage.lastError.map(localizedStorageMessage); return false }
        reload()
        sendConfiguration()
        return true
    }

    func configureWatch(_ match: CompletedMatch) {
        settings.participants = match.participants
        settings.scoringMode = match.scoringMode
        settings.rules = match.rules
        settings.teamAPlayers = match.teamAPlayers
        settings.teamBPlayers = match.teamBPlayers
        guard storage.persistMatchSettings(settings) else { error = storage.lastError.map(localizedStorageMessage); return }
        guard sendConfiguration(), storage.saveConfiguredMatch(match) else { error = storage.lastError.map(localizedStorageMessage); return }
        transport.sendConfiguredMatch(match)
        notice = sp("Configuration saved. Transfer to Apple Watch is queued until a connection is available.", "Configurazione salvata. Il trasferimento ad Apple Watch è in attesa di connessione.")
    }

    func saveSettings() {
        guard storage.persistMatchSettings(settings) else { error = storage.lastError.map(localizedStorageMessage); return }
        sendConfiguration()
    }

    func dismissError() {
        storage.clearError()
        error = nil
    }

    @discardableResult func sendConfiguration() -> Bool {
        guard storage.persistMatchSettings(settings), storage.savePlayers(players) else { error = storage.lastError.map(localizedStorageMessage); return false }
        transport.sendSettings(settings)
        transport.sendPlayers(players)
        return true
    }

    @discardableResult func importHistory(_ batch: HistoryImportBatch) throws -> HistoryImportResult {
        let result = try storage.importHistory(batch)
        reload()
        sendConfiguration()
        return result
    }

    func backup() throws -> Data { try storage.exportBackup() }
    func restore(_ data: Data) throws {
        try storage.importBackup(data)
        reload()
        sendConfiguration()
    }
}
