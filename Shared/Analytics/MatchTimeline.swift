import Foundation

struct MatchTimelineEntry: Identifiable {
    var id: UUID
    var timestamp: Date
    var team: Team
    var setNumber: Int
    var gameNumber: Int
    var pointsA: String
    var pointsB: String
    var gamesA: Int
    var gamesB: Int
    var setsA: Int
    var setsB: Int
    var pointBalance: Int
    var isTieBreak: Bool
    var isDecidingPoint: Bool
    var gameWinner: Team?
    var setWinner: Team?
}

enum MatchTimeline {
    /// The score shown at a game boundary is the new game/set score, matching the Watch.
    /// Partial legacy histories cannot be reconstructed and intentionally return no timeline.
    static func entries(for recording: CompletedMatch) -> [MatchTimelineEntry] {
        guard recording.granularity == .points, recording.source == .watch else { return [] }
        var match = Match.new(teamAName: recording.teamAName, teamBName: recording.teamBName,
            scoringMode: recording.scoringMode, rules: recording.rules, participants: recording.participants)
        var balance = 0
        var entries: [MatchTimelineEntry] = []
        for event in recording.events {
            guard match.status == .active else { break }
            let oldGames = match.teamA.games + match.teamB.games
            let oldSets = match.teamA.sets + match.teamB.sets
            ScoreEngine.addPoint(to: event.team, in: &match)
            balance += event.team == .teamA ? 1 : -1
            let wonSet = match.teamA.sets + match.teamB.sets > oldSets
            let wonGame = wonSet || match.teamA.games + match.teamB.games > oldGames
            let display = ScoreDisplay(match: match)
            entries.append(MatchTimelineEntry(id: event.id, timestamp: event.timestamp, team: event.team,
                setNumber: event.setNumber, gameNumber: event.gameNumber,
                pointsA: display.teamA.pointsText, pointsB: display.teamB.pointsText,
                gamesA: match.teamA.games, gamesB: match.teamB.games, setsA: match.teamA.sets, setsB: match.teamB.sets,
                pointBalance: balance, isTieBreak: event.isTieBreak, isDecidingPoint: event.isDecidingPoint,
                gameWinner: wonGame ? event.team : nil, setWinner: wonSet ? event.team : nil))
        }
        return entries
    }
}
