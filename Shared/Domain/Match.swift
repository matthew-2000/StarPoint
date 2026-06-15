import Foundation

struct Match: Codable, Equatable {
    var teamAName: String
    var teamBName: String
    var teamAPlayers: TeamPlayers
    var teamBPlayers: TeamPlayers
    var scoringMode: ScoringMode
    var teamA: TeamScore
    var teamB: TeamScore
    var status: MatchStatus
    var history: [MatchSnapshot]

    init(
        teamAName: String,
        teamBName: String,
        teamAPlayers: TeamPlayers = .empty,
        teamBPlayers: TeamPlayers = .empty,
        scoringMode: ScoringMode,
        teamA: TeamScore = TeamScore(),
        teamB: TeamScore = TeamScore(),
        status: MatchStatus = .active,
        history: [MatchSnapshot] = []
    ) {
        self.teamAName = teamAName
        self.teamBName = teamBName
        self.teamAPlayers = teamAPlayers.normalized
        self.teamBPlayers = teamBPlayers.normalized
        self.scoringMode = scoringMode
        self.teamA = teamA
        self.teamB = teamB
        self.status = status
        self.history = history
    }

    static func new(
        teamAName: String = "Team A",
        teamBName: String = "Team B",
        scoringMode: ScoringMode = .starPoint,
        teamAPlayers: TeamPlayers = .empty,
        teamBPlayers: TeamPlayers = .empty
    ) -> Match {
        Match(
            teamAName: teamAPlayers.displayName(fallback: teamAName),
            teamBName: teamBPlayers.displayName(fallback: teamBName),
            teamAPlayers: teamAPlayers,
            teamBPlayers: teamBPlayers,
            scoringMode: scoringMode,
            teamA: TeamScore(),
            teamB: TeamScore(),
            status: .active,
            history: []
        )
    }

    private enum CodingKeys: String, CodingKey {
        case teamAName
        case teamBName
        case teamAPlayers
        case teamBPlayers
        case scoringMode
        case teamA
        case teamB
        case status
        case history
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let teamAName = try container.decodeIfPresent(String.self, forKey: .teamAName) ?? "Team A"
        let teamBName = try container.decodeIfPresent(String.self, forKey: .teamBName) ?? "Team B"
        let teamAPlayers = try container.decodeIfPresent(TeamPlayers.self, forKey: .teamAPlayers) ?? .empty
        let teamBPlayers = try container.decodeIfPresent(TeamPlayers.self, forKey: .teamBPlayers) ?? .empty

        self.init(
            teamAName: teamAName,
            teamBName: teamBName,
            teamAPlayers: teamAPlayers,
            teamBPlayers: teamBPlayers,
            scoringMode: try container.decodeIfPresent(ScoringMode.self, forKey: .scoringMode) ?? .starPoint,
            teamA: try container.decodeIfPresent(TeamScore.self, forKey: .teamA) ?? TeamScore(),
            teamB: try container.decodeIfPresent(TeamScore.self, forKey: .teamB) ?? TeamScore(),
            status: try container.decodeIfPresent(MatchStatus.self, forKey: .status) ?? .active,
            history: try container.decodeIfPresent([MatchSnapshot].self, forKey: .history) ?? []
        )
    }
}

struct TeamScore: Codable, Equatable {
    var points: Int = 0
    var games: Int = 0
    var sets: Int = 0
}

enum MatchStatus: String, Codable, Equatable {
    case active
    case complete
}

struct MatchSnapshot: Codable, Equatable {
    var teamA: TeamScore
    var teamB: TeamScore
    var status: MatchStatus
}
