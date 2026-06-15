import Foundation

struct CompletedMatch: Codable, Equatable, Identifiable {
    var id: UUID
    var completedAt: Date
    var teamAName: String
    var teamBName: String
    var teamAPlayers: TeamPlayers
    var teamBPlayers: TeamPlayers
    var teamASets: Int
    var teamBSets: Int
    var teamAGames: Int
    var teamBGames: Int
    var scoringMode: ScoringMode

    init(
        id: UUID = UUID(),
        completedAt: Date = Date(),
        teamAName: String,
        teamBName: String,
        teamAPlayers: TeamPlayers = .empty,
        teamBPlayers: TeamPlayers = .empty,
        teamASets: Int,
        teamBSets: Int,
        teamAGames: Int,
        teamBGames: Int,
        scoringMode: ScoringMode
    ) {
        self.id = id
        self.completedAt = completedAt
        self.teamAName = teamAName
        self.teamBName = teamBName
        self.teamAPlayers = teamAPlayers.normalized
        self.teamBPlayers = teamBPlayers.normalized
        self.teamASets = teamASets
        self.teamBSets = teamBSets
        self.teamAGames = teamAGames
        self.teamBGames = teamBGames
        self.scoringMode = scoringMode
    }

    init(match: Match, completedAt: Date = Date()) {
        self.init(
            completedAt: completedAt,
            teamAName: match.teamAName,
            teamBName: match.teamBName,
            teamAPlayers: match.teamAPlayers,
            teamBPlayers: match.teamBPlayers,
            teamASets: match.teamA.sets,
            teamBSets: match.teamB.sets,
            teamAGames: match.teamA.games,
            teamBGames: match.teamB.games,
            scoringMode: match.scoringMode
        )
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case completedAt
        case teamAName
        case teamBName
        case teamAPlayers
        case teamBPlayers
        case teamASets
        case teamBSets
        case teamAGames
        case teamBGames
        case scoringMode
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            completedAt: try container.decodeIfPresent(Date.self, forKey: .completedAt) ?? Date(),
            teamAName: try container.decodeIfPresent(String.self, forKey: .teamAName) ?? "Team A",
            teamBName: try container.decodeIfPresent(String.self, forKey: .teamBName) ?? "Team B",
            teamAPlayers: try container.decodeIfPresent(TeamPlayers.self, forKey: .teamAPlayers) ?? .empty,
            teamBPlayers: try container.decodeIfPresent(TeamPlayers.self, forKey: .teamBPlayers) ?? .empty,
            teamASets: try container.decodeIfPresent(Int.self, forKey: .teamASets) ?? 0,
            teamBSets: try container.decodeIfPresent(Int.self, forKey: .teamBSets) ?? 0,
            teamAGames: try container.decodeIfPresent(Int.self, forKey: .teamAGames) ?? 0,
            teamBGames: try container.decodeIfPresent(Int.self, forKey: .teamBGames) ?? 0,
            scoringMode: try container.decodeIfPresent(ScoringMode.self, forKey: .scoringMode) ?? .starPoint
        )
    }
}
