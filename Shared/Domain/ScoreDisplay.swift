import Foundation

struct ScoreDisplay: Equatable {
    var statusText: String
    var teamA: TeamScoreDisplay
    var teamB: TeamScoreDisplay
    var gamesText: String
    var setsText: String
    var canUndo: Bool

    init(match: Match) {
        statusText = Self.statusText(for: match)
        teamA = TeamScoreDisplay(name: match.teamAName, pointsText: ScoreEngine.pointText(for: match.teamA))
        teamB = TeamScoreDisplay(name: match.teamBName, pointsText: ScoreEngine.pointText(for: match.teamB))
        gamesText = "\(match.teamA.games)-\(match.teamB.games)"
        setsText = "\(match.teamA.sets)-\(match.teamB.sets)"
        canUndo = !match.history.isEmpty
    }

    private static func statusText(for match: Match) -> String {
        guard match.status == .active else {
            return "\(match.status.displayName) - \(match.scoringMode.displayName)"
        }

        switch match.scoringMode {
        case .starPoint, .goldenPoint:
            return match.scoringMode.displayName
        case .advantage:
            if match.teamA.points >= 3, match.teamB.points >= 3 {
                if match.teamA.points == match.teamB.points {
                    return "Deuce"
                }

                if match.teamA.points > match.teamB.points {
                    return "Advantage \(match.teamAName)"
                }

                return "Advantage \(match.teamBName)"
            }

            return match.scoringMode.displayName
        }
    }
}

struct TeamScoreDisplay: Equatable {
    var name: String
    var pointsText: String
}

extension MatchStatus {
    var displayName: String {
        switch self {
        case .active:
            "Active"
        case .complete:
            "Complete"
        }
    }
}
