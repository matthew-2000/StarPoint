import Foundation

struct ScoreDisplay: Equatable {
    var statusText: String
    var teamA: TeamScoreDisplay
    var teamB: TeamScoreDisplay
    var gamesText: String
    var setsText: String
    var canUndo: Bool
    var pressurePoint: ScoreEngine.PressurePoint?

    init(match: Match) {
        pressurePoint = ScoreEngine.pressurePoint(for: match)
        statusText = Self.statusText(for: match)
        teamA = TeamScoreDisplay(name: match.teamAName, pointsText: ScoreEngine.isTieBreak(in: match) ? String(match.teamA.points) : ScoreEngine.pointText(for: match.teamA))
        teamB = TeamScoreDisplay(name: match.teamBName, pointsText: ScoreEngine.isTieBreak(in: match) ? String(match.teamB.points) : ScoreEngine.pointText(for: match.teamB))
        gamesText = "\(match.teamA.games)-\(match.teamB.games)"
        setsText = "\(match.teamA.sets)-\(match.teamB.sets)"
        canUndo = !match.history.isEmpty
    }

    private static func statusText(for match: Match) -> String {
        guard match.status == .active else {
            return "\(match.status.displayName) - \(match.scoringMode.displayName)"
        }

        if ScoreEngine.isTieBreak(in: match) { return "Tie-break" }
        switch match.scoringMode {
        case .starPoint:
            switch ScoreEngine.gamePointState(for: match) {
            case .regular:
                return match.scoringMode.displayName
            case .deuce:
                return "Deuce"
            case let .advantage(team):
                return "Advantage \(name(for: team, in: match))"
            case let .secondAdvantage(team):
                return "Second Advantage \(name(for: team, in: match))"
            case .starPoint:
                return "Star Point"
            }
        case .advantage:
            switch ScoreEngine.gamePointState(for: match) {
            case .regular:
                return match.scoringMode.displayName
            case .deuce:
                return "Deuce"
            case let .advantage(team):
                return "Advantage \(name(for: team, in: match))"
            case let .secondAdvantage(team):
                return "Advantage \(name(for: team, in: match))"
            case .starPoint:
                return match.scoringMode.displayName
            }
        case .goldenPoint:
            return match.scoringMode.displayName
        }
    }

    private static func name(for team: Team, in match: Match) -> String {
        switch team {
        case .teamA:
            match.teamAName
        case .teamB:
            match.teamBName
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
        case .planned:
            "Planned"
        case .interrupted:
            "Interrupted"
        case .cancelled:
            "Cancelled"
        }
    }
}
