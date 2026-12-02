import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

/// A display-only copy of the match being scored on Watch, for the iPhone
/// widget and Live Activity. It is never authoritative and never enters the archive.
nonisolated struct LiveMatchSnapshot: Codable, Hashable {
    enum Phase: String, Codable, Hashable {
        /// Points are being scored.
        case playing
        /// The rules decided the match; it is still open on Watch (undo is possible).
        case decided
        /// The match left the Watch scoring screen (saved or discarded).
        case ended
    }

    struct SetGames: Codable, Hashable {
        var teamA: Int
        var teamB: Int
    }

    var matchID: UUID
    var startedAt: Date
    var updatedAt: Date
    var phase: Phase
    var scoringMode: ScoringMode
    var teamAName: String
    var teamBName: String
    var teamAPoints: String
    var teamBPoints: String
    var teamAGames: Int
    var teamBGames: Int
    var teamASets: Int
    var teamBSets: Int
    var completedSets: [SetGames]
    var isTieBreak: Bool
    /// Only set when the scoring rules decided the match.
    var winner: Team?

    /// A snapshot older than this is not shown as "in progress": the Watch may
    /// have lost contact, and the widget must not pretend the score is current.
    static let freshness: TimeInterval = 3 * 60 * 60

    /// The players of one side, one entry each; empty when no name was recorded.
    func playerNames(_ team: Team) -> [String] {
        switch team {
        case .teamA: TeamNames.split(teamAName)
        case .teamB: TeamNames.split(teamBName)
        }
    }

    func isCurrent(at date: Date = .now) -> Bool {
        phase != .ended && date.timeIntervalSince(updatedAt) < Self.freshness
    }
}

/// Latest snapshot shared between the iPhone app and its widget extension.
nonisolated enum LiveMatchShare {
    static let appGroup = "group.com.matthew.StarPoint"
    private static let key = "StarPoint.liveMatch"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func load() -> LiveMatchSnapshot? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(LiveMatchSnapshot.self, from: data)
    }

    /// Stores the snapshot unless an equal-or-newer one for the same match is already stored.
    @discardableResult static func save(_ snapshot: LiveMatchSnapshot) -> Bool {
        if let current = load(), current.matchID == snapshot.matchID, current.updatedAt > snapshot.updatedAt { return false }
        guard let data = try? JSONEncoder().encode(snapshot) else { return false }
        defaults?.set(data, forKey: key)
        return true
    }
}

#if canImport(ActivityKit) && os(iOS)
nonisolated struct StarPointMatchAttributes: ActivityAttributes {
    typealias ContentState = LiveMatchSnapshot
    var matchID: UUID
}
#endif
