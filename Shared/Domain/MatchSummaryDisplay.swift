import Foundation

struct MatchSummaryDisplay: Equatable {
    var title: String
    var statusText: String
    var pointsText: String
    var gamesText: String
    var setsText: String

    init(match: Match) {
        title = "\(match.teamAName) vs \(match.teamBName)"
        statusText = "\(match.status.displayName) - \(match.scoringMode.displayName)"
        pointsText = "\(ScoreEngine.pointText(for: match.teamA)) - \(ScoreEngine.pointText(for: match.teamB))"
        gamesText = "\(match.teamA.games)-\(match.teamB.games)"
        setsText = "\(match.teamA.sets)-\(match.teamB.sets)"
    }
}
