import Foundation

struct Match: Codable, Equatable, Identifiable {
    var id: UUID
    var startedAt: Date
    var teamAName: String
    var teamBName: String
    var teamAPlayers: TeamPlayers
    var teamBPlayers: TeamPlayers
    var scoringMode: ScoringMode
    var teamA: TeamScore
    var teamB: TeamScore
    var status: MatchStatus
    var history: [MatchSnapshot]
    var rules: MatchRules
    var participants: [MatchParticipant]
    var events: [PointEvent]
    var setResults: [SetResult]
    /// False for legacy scores whose point winners were never persisted.
    var eventHistoryComplete: Bool
    var venue: String
    var notes: String

    init(teamAName: String, teamBName: String, teamAPlayers: TeamPlayers = .empty, teamBPlayers: TeamPlayers = .empty, scoringMode: ScoringMode, teamA: TeamScore = TeamScore(), teamB: TeamScore = TeamScore(), status: MatchStatus = .active, history: [MatchSnapshot] = [], id: UUID = UUID(), startedAt: Date = Date(), rules: MatchRules = .standard, participants: [MatchParticipant] = [], events: [PointEvent] = [], setResults: [SetResult] = [], eventHistoryComplete: Bool = true, venue: String = "", notes: String = "") {
        self.id = id
        self.startedAt = startedAt
        self.teamAName = teamAName
        self.teamBName = teamBName
        self.teamAPlayers = teamAPlayers.normalized
        self.teamBPlayers = teamBPlayers.normalized
        self.scoringMode = scoringMode
        self.teamA = teamA
        self.teamB = teamB
        self.status = status
        self.history = history
        self.rules = rules
        self.participants = participants
        self.events = events
        self.setResults = setResults
        self.eventHistoryComplete = eventHistoryComplete
        self.venue = venue
        self.notes = notes
    }

    static func new(teamAName: String = "Team A", teamBName: String = "Team B", scoringMode: ScoringMode = .starPoint, teamAPlayers: TeamPlayers = .empty, teamBPlayers: TeamPlayers = .empty, rules: MatchRules = .standard, participants: [MatchParticipant] = []) -> Match {
        Match(teamAName: teamAPlayers.displayName(fallback: teamAName), teamBName: teamBPlayers.displayName(fallback: teamBName), teamAPlayers: teamAPlayers, teamBPlayers: teamBPlayers, scoringMode: scoringMode, rules: rules, participants: participants)
    }

    private enum CodingKeys: String, CodingKey {
        case id, startedAt, teamAName, teamBName, teamAPlayers, teamBPlayers, scoringMode
        case teamA, teamB, status, history, rules, participants, events, setResults, eventHistoryComplete, venue, notes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            teamAName: try c.decodeIfPresent(String.self, forKey: .teamAName) ?? "Team A",
            teamBName: try c.decodeIfPresent(String.self, forKey: .teamBName) ?? "Team B",
            teamAPlayers: try c.decodeIfPresent(TeamPlayers.self, forKey: .teamAPlayers) ?? .empty,
            teamBPlayers: try c.decodeIfPresent(TeamPlayers.self, forKey: .teamBPlayers) ?? .empty,
            scoringMode: try c.decodeIfPresent(ScoringMode.self, forKey: .scoringMode) ?? .starPoint,
            teamA: try c.decodeIfPresent(TeamScore.self, forKey: .teamA) ?? TeamScore(),
            teamB: try c.decodeIfPresent(TeamScore.self, forKey: .teamB) ?? TeamScore(),
            status: try c.decodeIfPresent(MatchStatus.self, forKey: .status) ?? .active,
            history: try c.decodeIfPresent([MatchSnapshot].self, forKey: .history) ?? [],
            id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            startedAt: try c.decodeIfPresent(Date.self, forKey: .startedAt) ?? Date(),
            rules: try c.decodeIfPresent(MatchRules.self, forKey: .rules) ?? .standard,
            participants: try c.decodeIfPresent([MatchParticipant].self, forKey: .participants) ?? [],
            events: try c.decodeIfPresent([PointEvent].self, forKey: .events) ?? [],
            setResults: try c.decodeIfPresent([SetResult].self, forKey: .setResults) ?? [],
            eventHistoryComplete: try c.decodeIfPresent(Bool.self, forKey: .eventHistoryComplete) ?? false,
            venue: try c.decodeIfPresent(String.self, forKey: .venue) ?? "",
            notes: try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        )
        guard rules.isValid, [teamA.points, teamA.games, teamA.sets, teamB.points, teamB.games, teamB.sets].allSatisfy({ $0 >= 0 }) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid match score or rules"))
        }
        // A new event-based recording cannot have score or undo state without authoritative events.
        // Reject the inconsistency so persistence retains a recoverable copy rather than accepting phantom points.
        if eventHistoryComplete, events.isEmpty,
           teamA != TeamScore() || teamB != TeamScore() || !history.isEmpty || !setResults.isEmpty {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "A score cannot exist without its authoritative point events"))
        }
        // New recordings are event authoritative. Snapshots are reconstructed as an undo cache.
        if !events.isEmpty {
            guard Set(events.map(\.id)).count == events.count, events.map(\.sequence) == Array(1...events.count) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid point event identities or sequence"))
            }
        }
        if eventHistoryComplete, !events.isEmpty {
            let rebuilt = ScoreEngine.replay(self)
            guard rebuilt.events == events else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Point event context is inconsistent with match rules"))
            }
            self = rebuilt
        }
    }
}

struct TeamScore: Codable, Equatable {
    var points: Int = 0
    var games: Int = 0
    var sets: Int = 0
}

enum MatchStatus: String, Codable, Equatable, CaseIterable {
    case active, complete, planned, interrupted, cancelled
}

struct MatchSnapshot: Codable, Equatable {
    var teamA: TeamScore
    var teamB: TeamScore
    var status: MatchStatus
    var setResults: [SetResult] = []

    private enum CodingKeys: String, CodingKey { case teamA, teamB, status, setResults }
    init(teamA: TeamScore, teamB: TeamScore, status: MatchStatus, setResults: [SetResult] = []) {
        self.teamA = teamA; self.teamB = teamB; self.status = status; self.setResults = setResults
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        teamA = try c.decode(TeamScore.self, forKey: .teamA)
        teamB = try c.decode(TeamScore.self, forKey: .teamB)
        status = try c.decode(MatchStatus.self, forKey: .status)
        setResults = try c.decodeIfPresent([SetResult].self, forKey: .setResults) ?? []
    }
}
