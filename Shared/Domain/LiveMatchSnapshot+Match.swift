import Foundation

extension LiveMatchSnapshot {
    init(match: Match, ended: Bool = false, at date: Date = .now) {
        let display = ScoreDisplay(match: match)
        let decided = match.status == .complete
        self.init(
            matchID: match.id,
            startedAt: match.startedAt,
            updatedAt: date,
            phase: ended ? .ended : decided ? .decided : .playing,
            scoringMode: match.scoringMode,
            teamAName: match.teamAName,
            teamBName: match.teamBName,
            teamAPoints: decided ? "" : display.teamA.pointsText,
            teamBPoints: decided ? "" : display.teamB.pointsText,
            teamAGames: match.teamA.games,
            teamBGames: match.teamB.games,
            teamASets: match.teamA.sets,
            teamBSets: match.teamB.sets,
            completedSets: match.setResults.map { SetGames(teamA: $0.teamAGames, teamB: $0.teamBGames) },
            isTieBreak: !decided && ScoreEngine.isTieBreak(in: match),
            winner: decided ? (match.teamA.sets > match.teamB.sets ? .teamA : match.teamB.sets > match.teamA.sets ? .teamB : nil) : nil
        )
    }
}
