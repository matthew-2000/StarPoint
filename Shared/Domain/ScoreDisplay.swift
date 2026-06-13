import Foundation

struct ScoreDisplay: Equatable {
    var statusText: String
    var teamA: TeamScoreDisplay
    var teamB: TeamScoreDisplay
    var gamesText: String
    var setsText: String
    var canUndo: Bool

    init(match: Match) {
        statusText = "\(match.status.displayName) - \(match.scoringMode.displayName)"
        teamA = TeamScoreDisplay(name: match.teamAName, pointsText: ScoreEngine.pointText(for: match.teamA))
        teamB = TeamScoreDisplay(name: match.teamBName, pointsText: ScoreEngine.pointText(for: match.teamB))
        gamesText = "\(match.teamA.games)-\(match.teamB.games)"
        setsText = "\(match.teamA.sets)-\(match.teamB.sets)"
        canUndo = !match.history.isEmpty
    }
}

struct TeamScoreDisplay: Equatable {
    var name: String
    var pointsText: String
}

private extension MatchStatus {
    var displayName: String {
        switch self {
        case .active:
            "Active"
        case .complete:
            "Complete"
        }
    }
}
