import Foundation

struct Match: Codable, Equatable {
    var teamAName: String
    var teamBName: String
    var scoringMode: ScoringMode
    var teamA: TeamScore
    var teamB: TeamScore
    var status: MatchStatus
    var history: [MatchSnapshot]

    static func new(
        teamAName: String = "Team A",
        teamBName: String = "Team B",
        scoringMode: ScoringMode = .starPoint
    ) -> Match {
        Match(
            teamAName: teamAName,
            teamBName: teamBName,
            scoringMode: scoringMode,
            teamA: TeamScore(),
            teamB: TeamScore(),
            status: .active,
            history: []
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
