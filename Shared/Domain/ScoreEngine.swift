import Foundation

enum ScoreEngine {
    static func addPoint(to team: Team, in match: inout Match) {
        guard match.status == .active else { return }

        match.history.append(
            MatchSnapshot(
                teamA: match.teamA,
                teamB: match.teamB,
                status: match.status
            )
        )

        switch team {
        case .teamA:
            match.teamA.points += 1
        case .teamB:
            match.teamB.points += 1
        }

        resolveGameIfNeeded(for: team, in: &match)
    }

    static func undoLastPoint(in match: inout Match) {
        guard let snapshot = match.history.popLast() else { return }
        match.teamA = snapshot.teamA
        match.teamB = snapshot.teamB
        match.status = snapshot.status
    }

    static func reset(_ match: inout Match) {
        match = .new(
            teamAName: match.teamAName,
            teamBName: match.teamBName,
            scoringMode: match.scoringMode,
            teamAPlayers: match.teamAPlayers,
            teamBPlayers: match.teamBPlayers
        )
    }

    static func pointText(for score: TeamScore) -> String {
        switch score.points {
        case 0:
            "0"
        case 1:
            "15"
        case 2:
            "30"
        default:
            "40"
        }
    }

    private static func resolveGameIfNeeded(for team: Team, in match: inout Match) {
        let winnerPoints = score(for: team, in: match).points
        let loserPoints = score(for: team.opponent, in: match).points

        guard didWinGame(
            winnerPoints: winnerPoints,
            loserPoints: loserPoints,
            scoringMode: match.scoringMode
        ) else {
            return
        }

        awardGame(to: team, in: &match)
    }

    private static func didWinGame(
        winnerPoints: Int,
        loserPoints: Int,
        scoringMode: ScoringMode
    ) -> Bool {
        switch scoringMode {
        case .advantage:
            winnerPoints >= 4 && winnerPoints - loserPoints >= 2
        case .starPoint, .goldenPoint:
            winnerPoints >= 4
        }
    }

    private static func awardGame(to team: Team, in match: inout Match) {
        switch team {
        case .teamA:
            match.teamA.games += 1
        case .teamB:
            match.teamB.games += 1
        }

        match.teamA.points = 0
        match.teamB.points = 0
        resolveSetIfNeeded(for: team, in: &match)
    }

    private static func resolveSetIfNeeded(for team: Team, in match: inout Match) {
        let winnerGames = score(for: team, in: match).games
        let loserGames = score(for: team.opponent, in: match).games

        guard winnerGames >= 6, winnerGames - loserGames >= 2 else { return }

        switch team {
        case .teamA:
            match.teamA.sets += 1
        case .teamB:
            match.teamB.sets += 1
        }

        match.teamA.games = 0
        match.teamB.games = 0
    }

    private static func score(for team: Team, in match: Match) -> TeamScore {
        switch team {
        case .teamA:
            match.teamA
        case .teamB:
            match.teamB
        }
    }
}

private extension Team {
    var opponent: Team {
        switch self {
        case .teamA:
            .teamB
        case .teamB:
            .teamA
        }
    }
}
