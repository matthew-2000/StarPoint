import Foundation
import WatchConnectivity

protocol AppSyncTransport: AnyObject {
    var onSettingsReceived: ((MatchSettings) -> Void)? { get set }
    var onCompletedMatchReceived: ((CompletedMatch) -> Void)? { get set }

    func activate()
    func sendSettings(_ settings: MatchSettings)
    func sendCompletedMatch(_ match: CompletedMatch)
}

final class WatchConnectivitySyncTransport: NSObject, AppSyncTransport {
    private enum PayloadKind: String {
        case settings
        case completedMatch
    }

    private enum Key {
        static let kind = "kind"
        static let payload = "payload"
    }

    var onSettingsReceived: ((MatchSettings) -> Void)?
    var onCompletedMatchReceived: ((CompletedMatch) -> Void)?

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var session: WCSession? {
        WCSession.isSupported() ? .default : nil
    }

    override init() {
        super.init()
        activate()
    }

    func activate() {
        guard let session else { return }
        session.delegate = self
        session.activate()
    }

    func sendSettings(_ settings: MatchSettings) {
        guard let userInfo = makeUserInfo(kind: .settings, value: settings),
              let session
        else { return }

        try? session.updateApplicationContext(userInfo)

        if session.isReachable {
            session.sendMessage(userInfo, replyHandler: nil)
        }
    }

    func sendCompletedMatch(_ match: CompletedMatch) {
        guard let userInfo = makeUserInfo(kind: .completedMatch, value: match),
              let session
        else { return }

        session.transferUserInfo(userInfo)

        if session.isReachable {
            session.sendMessage(userInfo, replyHandler: nil)
        }
    }

    private func makeUserInfo<T: Encodable>(kind: PayloadKind, value: T) -> [String: Any]? {
        guard let payload = try? encoder.encode(value) else { return nil }

        return [
            Key.kind: kind.rawValue,
            Key.payload: payload
        ]
    }

    private func handleUserInfo(_ userInfo: [String: Any]) {
        guard let kindValue = userInfo[Key.kind] as? String,
              let kind = PayloadKind(rawValue: kindValue),
              let payload = userInfo[Key.payload] as? Data
        else { return }

        switch kind {
        case .settings:
            guard let settings = try? decoder.decode(MatchSettings.self, from: payload) else { return }
            DispatchQueue.main.async { [weak self] in
                self?.onSettingsReceived?(settings)
            }
        case .completedMatch:
            guard let match = try? decoder.decode(CompletedMatch.self, from: payload) else { return }
            DispatchQueue.main.async { [weak self] in
                self?.onCompletedMatchReceived?(match)
            }
        }
    }
}

extension WatchConnectivitySyncTransport: WCSessionDelegate {
    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) { }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handleUserInfo(applicationContext)
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        handleUserInfo(userInfo)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handleUserInfo(message)
    }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) { }

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif
}
