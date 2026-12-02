import Foundation
@preconcurrency import WatchConnectivity

@MainActor
protocol AppSyncTransport: AnyObject {
    var onSettingsReceived: ((MatchSettings) -> Void)? { get set }
    var onCompletedMatchReceived: ((CompletedMatch) -> Void)? { get set }
    func activate()
    func sendSettings(_ settings: MatchSettings)
    func sendCompletedMatch(_ match: CompletedMatch)
}

extension Notification.Name {
    static let starPointSyncChanged = Notification.Name("StarPoint.syncChanged")
}

/// Durable receipt rules are independent of WCSession, so disconnect/retry behavior can be tested.
final class MatchTransferQueue {
    private let store: LocalMatchStore
    init(store: LocalMatchStore) { self.store = store }
    var pending: [CompletedMatch] { store.loadTransferLedger().pending }

    @discardableResult func enqueue(_ match: CompletedMatch) -> Bool {
        var ledger = store.loadTransferLedger()
        guard !ledger.acknowledged.contains(match.id) else { return true }
        guard !ledger.pending.contains(where: { $0.id == match.id }) else { return true }
        ledger.pending.append(match)
        return store.saveTransferLedger(ledger)
    }

    @discardableResult func acknowledge(id: UUID) -> Bool {
        var ledger = store.loadTransferLedger()
        // An unsolicited ACK must not suppress a match we have never queued.
        guard ledger.pending.contains(where: { $0.id == id }) || ledger.acknowledged.contains(id) else { return false }
        ledger.acknowledged.insert(id)
        ledger.pending.removeAll { $0.id == id }
        return store.saveTransferLedger(ledger)
    }

    func reconcileSavedMatches() {
        for match in store.loadCompletedMatches() where match.status != .planned && match.status != .cancelled {
            _ = enqueue(match)
        }
    }

    /// True means the receiver has either durably saved the match or a durable deletion tombstone.
    func receive(_ match: CompletedMatch) -> Bool { store.persistCompletedMatch(match) }
}

@MainActor
final class WatchConnectivitySyncTransport: NSObject, AppSyncTransport {
    var onSettingsReceived: ((MatchSettings) -> Void)?
    var onCompletedMatchReceived: ((CompletedMatch) -> Void)?
    var onPlayersReceived: (([Player]) -> Void)?
    var onConfiguredMatchReceived: ((CompletedMatch) -> Void)?
    /// Display-only score of the match being played on Watch; never archived.
    var onLiveMatchReceived: ((LiveMatchSnapshot) -> Void)?
    var pendingTransferCount: Int { queue.pending.count }

    private let store: LocalMatchStore
    private let queue: MatchTransferQueue
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var latestRevision = Date()
    private var session: WCSession? { WCSession.isSupported() ? .default : nil }

    override convenience init() { self.init(store: .shared) }
    init(store: LocalMatchStore) {
        self.store = store
        self.queue = MatchTransferQueue(store: store)
        super.init()
        activate()
    }

    func activate() {
        #if os(watchOS)
        queue.reconcileSavedMatches()
        #endif
        guard let session else { return }
        session.delegate = self
        if session.activationState == .activated { flush() }
        else { session.activate() }
    }

    func sendSettings(_ settings: MatchSettings) {
        guard store.persistMatchSettings(settings) else { return }
        publishConfiguration()
    }
    func sendPlayers(_ players: [Player]) {
        guard store.savePlayers(players) else { return }
        publishConfiguration()
    }
    func sendConfiguredMatch(_ match: CompletedMatch) {
        guard store.saveConfiguredMatch(match) else { return }
        publishConfiguration()
    }
    func sendCompletedMatch(_ match: CompletedMatch) {
        guard queue.enqueue(match) else { changed(); return }
        flush()
        changed()
    }

    /// Best effort: the latest live score replaces any undelivered one. Losing it
    /// never affects the archive, which travels through the durable result queue.
    func sendLiveMatch(_ snapshot: LiveMatchSnapshot) {
        guard let session, session.activationState == .activated,
              let payload = try? encoder.encode(snapshot) else { return }
        let message: [String: Any] = ["version": 1, "kind": "liveMatch", "payload": payload]
        if session.isReachable { session.sendMessage(message, replyHandler: nil, errorHandler: { _ in }) }
        #if os(watchOS)
        // Watch sends no other application context, so this only carries the latest live score.
        try? session.updateApplicationContext(message)
        #endif
    }

    private func publishConfiguration() {
        latestRevision = Date()
        guard let session, session.activationState == .activated else { return }
        var context: [String: Any] = ["version": 1, "revision": latestRevision.timeIntervalSince1970]
        if let settings = try? encoder.encode(store.loadMatchSettings()) {
            context["settings"] = settings
            // Legacy peers still understand the settings subset.
            context["kind"] = "settings"; context["payload"] = settings
        }
        context["players"] = try? encoder.encode(store.loadPlayers())
        if let configured = store.loadConfiguredMatch() { context["configuredMatch"] = try? encoder.encode(configured) }
        else { context["configuredMatchCleared"] = true }
        do { try session.updateApplicationContext(context) }
        catch { return } // The local source remains saved and will be retried on next activation.
        if session.isReachable { session.sendMessage(context, replyHandler: nil, errorHandler: { _ in }) }
    }

    private func flush() {
        guard let session, session.activationState == .activated else { return }
        #if os(iOS)
        publishConfiguration()
        #endif
        let outstanding = Set(session.outstandingUserInfoTransfers.compactMap { $0.userInfo["matchID"] as? String })
        for match in queue.pending {
            guard let payload = try? encoder.encode(match) else { continue }
            let message: [String: Any] = ["version": 1, "kind": "completedMatch", "matchID": match.id.uuidString, "payload": payload]
            if !outstanding.contains(match.id.uuidString) { session.transferUserInfo(message) }
            if session.isReachable { session.sendMessage(message, replyHandler: nil, errorHandler: { _ in }) }
        }
    }

    private func changed() { NotificationCenter.default.post(name: .starPointSyncChanged, object: self) }

    private func handle(_ message: [String: Any]) {
        // Unknown future transport versions must never be acknowledged as safely processed.
        if let version = message["version"] as? Int, version > 1 { return }
        if message["settings"] != nil || message["players"] != nil {
            receiveConfiguration(message)
            return
        }
        switch message["kind"] as? String {
        case "settings":
            guard let payload = message["payload"] as? Data,
                  let settings = try? decoder.decode(MatchSettings.self, from: payload),
                  store.persistMatchSettings(settings) else { return }
            onSettingsReceived?(settings)
            changed()
        case "completedMatch":
            guard let payload = message["payload"] as? Data,
                  let match = try? decoder.decode(CompletedMatch.self, from: payload), queue.receive(match) else { return }
            onCompletedMatchReceived?(match)
            sendAcknowledgement(id: match.id)
            changed()
        case "liveMatch":
            guard let payload = message["payload"] as? Data,
                  let snapshot = try? decoder.decode(LiveMatchSnapshot.self, from: payload) else { return }
            onLiveMatchReceived?(snapshot)
        case "ack":
            guard let raw = message["matchID"] as? String, let id = UUID(uuidString: raw), queue.acknowledge(id: id) else { return }
            changed()
        default: break
        }
    }

    private func receiveConfiguration(_ context: [String: Any]) {
        #if os(iOS)
        // iPhone owns roster and setup. Watch must not replace them with a stale context.
        return
        #else
        let revision = Date(timeIntervalSince1970: context["revision"] as? TimeInterval ?? 0)
        var ledger = store.loadTransferLedger()
        if let previous = ledger.receivedConfigurationRevision, revision <= previous { return }
        guard let settingsData = context["settings"] as? Data,
              let settings = try? decoder.decode(MatchSettings.self, from: settingsData),
              let playersData = context["players"] as? Data,
              let players = try? decoder.decode([Player].self, from: playersData) else { return }
        guard store.savePlayers(players), store.persistMatchSettings(settings) else { return }
        var configuredMatch: CompletedMatch?
        if let payload = context["configuredMatch"] as? Data {
            guard let match = try? decoder.decode(CompletedMatch.self, from: payload), store.saveConfiguredMatch(match) else { return }
            configuredMatch = store.loadConfiguredMatch().flatMap { $0.id == match.id ? $0 : nil }
        }
        if context["configuredMatchCleared"] as? Bool == true, !store.clearConfiguredMatch(markConsumed: false) { return }
        ledger.receivedConfigurationRevision = revision
        guard store.saveTransferLedger(ledger) else { return }
        onPlayersReceived?(players)
        onSettingsReceived?(settings)
        if let configuredMatch { onConfiguredMatchReceived?(configuredMatch) }
        changed()
        #endif
    }

    private func sendAcknowledgement(id: UUID) {
        guard let session else { return }
        let message: [String: Any] = ["version": 1, "kind": "ack", "matchID": id.uuidString]
        session.transferUserInfo(message)
        if session.isReachable { session.sendMessage(message, replyHandler: nil, errorHandler: { _ in }) }
    }
}

extension WatchConnectivitySyncTransport: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async { [weak self] in
            guard error == nil, activationState == .activated else { return }
            self?.handle(self?.session?.receivedApplicationContext ?? [:])
            self?.flush()
            self?.changed()
        }
    }
    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async { [weak self] in self?.flush() }
    }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        DispatchQueue.main.async { [weak self] in self?.handle(applicationContext) }
    }
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        DispatchQueue.main.async { [weak self] in self?.handle(userInfo) }
    }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async { [weak self] in self?.handle(message) }
    }
    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) { }
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #endif
}
