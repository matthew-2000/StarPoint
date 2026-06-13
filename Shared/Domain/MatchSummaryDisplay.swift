import Foundation

struct MatchSummaryDisplay: Equatable {
    var title: String
    var statusText: String
    var pointsText: String
    var gamesText: String
    var setsText: String

    init(match: Match) {
        let display = ScoreDisplay(match: match)
        title = "\(match.teamAName) vs \(match.teamBName)"
        statusText = display.statusText
        pointsText = "\(ScoreEngine.pointText(for: match.teamA)) - \(ScoreEngine.pointText(for: match.teamB))"
        gamesText = "\(match.teamA.games)-\(match.teamB.games)"
        setsText = "\(match.teamA.sets)-\(match.teamB.sets)"
    }

    init(match: CompletedMatch) {
        title = "\(match.teamAName) vs \(match.teamBName)"
        statusText = "Complete - \(match.scoringMode.displayName)"
        pointsText = "-"
        gamesText = "\(match.teamAGames)-\(match.teamBGames)"
        setsText = "\(match.teamASets)-\(match.teamBSets)"
    }
}
