import Foundation

struct MatchDetailDisplay: Equatable {
    var title: String
    var dateText: String
    var winnerText: String
    var finalScoreText: String
    var setsText: String
    var gamesText: String
    var scoringModeText: String
    var teamAText: String
    var teamBText: String
    var teamAPlayersText: String
    var teamBPlayersText: String

    init(match: CompletedMatch, dateFormatter: DateFormatter = .matchDetailDisplay) {
        title = "\(match.teamAName) vs \(match.teamBName)"
        dateText = dateFormatter.string(from: match.completedAt)
        winnerText = Self.winnerText(for: match)
        finalScoreText = "\(match.teamASets)-\(match.teamBSets)"
        setsText = "\(match.teamASets)-\(match.teamBSets)"
        gamesText = "\(match.teamAGames)-\(match.teamBGames)"
        scoringModeText = match.scoringMode.displayName
        teamAText = match.teamAName
        teamBText = match.teamBName
        teamAPlayersText = match.teamAPlayers.displayName(fallback: match.teamAName)
        teamBPlayersText = match.teamBPlayers.displayName(fallback: match.teamBName)
    }

    private static func winnerText(for match: CompletedMatch) -> String {
        if match.source != .legacy {
            switch match.outcome {
            case .teamA: return match.teamAName
            case .teamB: return match.teamBName
            case .draw: return "Draw"
            case .unknown: return match.status.displayName
            }
        }
        if match.teamASets > match.teamBSets {
            return match.teamAName
        }

        if match.teamBSets > match.teamASets {
            return match.teamBName
        }

        if match.teamAGames > match.teamBGames {
            return match.teamAName
        }

        if match.teamBGames > match.teamAGames {
            return match.teamBName
        }

        return "Draw"
    }
}

private extension DateFormatter {
    static let matchDetailDisplay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = L10n.locale
        formatter.dateStyle = .long
        formatter.timeStyle = .short
        return formatter
    }()
}
