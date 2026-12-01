import Foundation

enum ScoreEngine {
    enum GamePointState: Equatable {
        case regular
        case deuce
        case advantage(Team)
        case secondAdvantage(Team)
        case starPoint
    }

    /// A point that would close the current set or the whole match if won by `team`.
    enum PressurePoint: Equatable {
        case setPoint(Team)
        case matchPoint(Team)

        var team: Team {
            switch self {
            case let .setPoint(team), let .matchPoint(team): team
            }
        }
    }

    /// Derived only from the rules: simulates the next point for each team on a copy of the match.
    static func pressurePoint(for match: Match) -> PressurePoint? {
        guard match.status == .active else { return nil }
        for team in [Team.teamA, .teamB] {
            var next = match
            addPoint(to: team, in: &next)
            if next.status == .complete { return .matchPoint(team) }
            if next.setResults.count > match.setResults.count { return .setPoint(team) }
        }
        return nil
    }

    static func addPoint(to team: Team, in match: inout Match) {
        guard match.status == .active else { return }

        match.history.append(
            MatchSnapshot(
                teamA: match.teamA,
                teamB: match.teamB,
                status: match.status,
                setResults: match.setResults
            )
        )

        let tieBreak = isTieBreak(in: match)
        let deciding: Bool
        if tieBreak { deciding = false }
        else { deciding = gamePointState(for: match) == .starPoint }
        match.events.append(PointEvent(sequence: match.events.count + 1, team: team,
            setNumber: match.teamA.sets + match.teamB.sets + 1,
            gameNumber: match.teamA.games + match.teamB.games + 1,
            isTieBreak: tieBreak, isDecidingPoint: deciding))

        switch team {
        case .teamA:
            match.teamA.points += 1
        case .teamB:
            match.teamB.points += 1
        }

        if tieBreak {
            let winnerPoints = score(for: team, in: match).points
            let loserPoints = score(for: team.opponent, in: match).points
            if winnerPoints >= match.rules.tieBreakTarget, winnerPoints - loserPoints >= 2 {
                if team == .teamA { match.teamA.games += 1 } else { match.teamB.games += 1 }
                awardSet(to: team, in: &match, tieBreak: true)
            }
        } else {
            resolveGameIfNeeded(for: team, in: &match)
        }
    }

    static func undoLastPoint(in match: inout Match) {
        guard let snapshot = match.history.popLast() else { return }
        match.teamA = snapshot.teamA
        match.teamB = snapshot.teamB
        match.status = snapshot.status
        match.setResults = snapshot.setResults
        if !match.events.isEmpty { match.events.removeLast() }
    }

    static func reset(_ match: inout Match) {
        let identity = match.id
        let venue = match.venue
        let notes = match.notes
        match = .new(
            teamAName: match.teamAName,
            teamBName: match.teamBName,
            scoringMode: match.scoringMode,
            teamAPlayers: match.teamAPlayers,
            teamBPlayers: match.teamBPlayers,
            rules: match.rules,
            participants: match.participants
        )
        match.id = identity
        match.venue = venue
        match.notes = notes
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

    static func gamePointState(for match: Match) -> GamePointState {
        guard !isTieBreak(in: match) else { return .regular }
        let teamAPoints = match.teamA.points
        let teamBPoints = match.teamB.points

        guard teamAPoints >= 3, teamBPoints >= 3 else { return .regular }

        switch match.scoringMode {
        case .goldenPoint:
            return teamAPoints == teamBPoints ? .starPoint : .regular
        case .advantage:
            if teamAPoints == teamBPoints {
                return .deuce
            }

            return .advantage(teamAPoints > teamBPoints ? .teamA : .teamB)
        case .starPoint:
            if teamAPoints == teamBPoints {
                return teamAPoints >= 5 ? .starPoint : .deuce
            }

            let leadingTeam: Team = teamAPoints > teamBPoints ? .teamA : .teamB
            let leaderPoints = max(teamAPoints, teamBPoints)

            return leaderPoints >= 5 ? .secondAdvantage(leadingTeam) : .advantage(leadingTeam)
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
        case .goldenPoint:
            winnerPoints >= 4
        case .starPoint:
            didWinStarPointGame(winnerPoints: winnerPoints, loserPoints: loserPoints)
        }
    }

    private static func didWinStarPointGame(winnerPoints: Int, loserPoints: Int) -> Bool {
        guard winnerPoints >= 4 else { return false }

        if loserPoints <= 2 {
            return true
        }

        if winnerPoints - loserPoints >= 2 {
            return true
        }

        return winnerPoints >= 6 && loserPoints >= 5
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

        guard winnerGames >= match.rules.gamesPerSet, winnerGames - loserGames >= 2 else { return }
        awardSet(to: team, in: &match)
    }

    private static func awardSet(to team: Team, in match: inout Match, tieBreak: Bool = false) {
        match.setResults.append(SetResult(id: match.events.last?.id ?? UUID(), teamAGames: match.teamA.games, teamBGames: match.teamB.games,
            teamATieBreakPoints: tieBreak ? match.teamA.points : nil,
            teamBTieBreakPoints: tieBreak ? match.teamB.points : nil))
        switch team {
        case .teamA:
            match.teamA.sets += 1
        case .teamB:
            match.teamB.sets += 1
        }

        match.teamA.games = 0
        match.teamB.games = 0
        match.teamA.points = 0
        match.teamB.points = 0
        if score(for: team, in: match).sets >= match.rules.setsToWin { match.status = .complete }
    }

    static func isTieBreak(in match: Match) -> Bool {
        match.teamA.games == match.rules.tieBreakAt && match.teamB.games == match.rules.tieBreakAt
    }

    /// Rebuild score and undo snapshots from accepted events, preserving their stable identity and timestamps.
    static func replay(_ recording: Match) -> Match {
        guard recording.eventHistoryComplete else { return recording }
        var rebuilt = Match.new(teamAName: recording.teamAName, teamBName: recording.teamBName,
            scoringMode: recording.scoringMode, teamAPlayers: recording.teamAPlayers,
            teamBPlayers: recording.teamBPlayers, rules: recording.rules, participants: recording.participants)
        rebuilt.id = recording.id
        rebuilt.startedAt = recording.startedAt
        rebuilt.venue = recording.venue
        rebuilt.notes = recording.notes
        for event in recording.events {
            guard rebuilt.status == .active else { break }
            let previousSetCount = rebuilt.setResults.count
            addPoint(to: event.team, in: &rebuilt)
            if rebuilt.setResults.count > previousSetCount { rebuilt.setResults[rebuilt.setResults.count - 1].id = event.id }
            rebuilt.events[rebuilt.events.count - 1].id = event.id
            rebuilt.events[rebuilt.events.count - 1].timestamp = event.timestamp
        }
        // A saved interruption is a lifecycle decision rather than a scoring event.
        if recording.status == .interrupted || recording.status == .cancelled { rebuilt.status = recording.status }
        return rebuilt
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
