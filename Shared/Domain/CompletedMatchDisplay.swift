import Foundation

struct CompletedMatchDisplay: Equatable, Identifiable {
    var id: UUID
    var dateText: String
    var teamsText: String
    var setsText: String
    var gamesText: String
    var scoringModeText: String

    init(match: CompletedMatch, dateFormatter: DateFormatter = .completedMatchDisplay) {
        id = match.id
        dateText = dateFormatter.string(from: match.completedAt)
        teamsText = "\(match.teamAName) vs \(match.teamBName)"
        setsText = "\(match.teamASets)-\(match.teamBSets)"
        gamesText = "\(match.teamAGames)-\(match.teamBGames)"
        scoringModeText = match.scoringMode.displayName
    }
}

private extension DateFormatter {
    static let completedMatchDisplay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = L10n.locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}
