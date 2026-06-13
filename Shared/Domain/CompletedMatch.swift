import Foundation

struct CompletedMatch: Codable, Equatable, Identifiable {
    var id: UUID
    var completedAt: Date
    var teamAName: String
    var teamBName: String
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
            teamASets: match.teamA.sets,
            teamBSets: match.teamB.sets,
            teamAGames: match.teamA.games,
            teamBGames: match.teamB.games,
            scoringMode: match.scoringMode
        )
    }
}
