import XCTest

final class ScoreEngineTests: XCTestCase {
    func testCreatingNewMatchUsesDefaultState() {
        let match = Match.new()

        XCTAssertEqual(match.teamAName, "Team A")
        XCTAssertEqual(match.teamBName, "Team B")
        XCTAssertEqual(match.teamAPlayers, .empty)
        XCTAssertEqual(match.teamBPlayers, .empty)
        XCTAssertEqual(match.scoringMode, .starPoint)
        XCTAssertEqual(match.teamA, TeamScore())
        XCTAssertEqual(match.teamB, TeamScore())
        XCTAssertEqual(match.status, .active)
        XCTAssertTrue(match.history.isEmpty)
    }

    func testCreatingNewMatchWithPlayersUsesPlayerDisplayNames() {
        let match = Match.new(
            scoringMode: .advantage,
            teamAPlayers: TeamPlayers(playerOneName: " Alice ", playerTwoName: "Bob"),
            teamBPlayers: TeamPlayers(playerOneName: " Carol ", playerTwoName: " ")
        )

        XCTAssertEqual(match.teamAName, "Alice / Bob")
        XCTAssertEqual(match.teamBName, "Carol")
        XCTAssertEqual(match.teamAPlayers, TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"))
        XCTAssertEqual(match.teamBPlayers, TeamPlayers(playerOneName: "Carol"))
        XCTAssertEqual(match.scoringMode, .advantage)
    }

    func testEmptyPlayerNamesFallBackToTeamNames() {
        let match = Match.new(
            teamAPlayers: TeamPlayers(playerOneName: " ", playerTwoName: ""),
            teamBPlayers: TeamPlayers(playerOneName: "\n", playerTwoName: "\t")
        )

        XCTAssertEqual(match.teamAName, "Team A")
        XCTAssertEqual(match.teamBName, "Team B")
        XCTAssertEqual(match.teamAPlayers, .empty)
        XCTAssertEqual(match.teamBPlayers, .empty)
    }

    func testMatchSettingsDecodesLegacyTeamNamesAsPlayerSetup() throws {
        let json = """
        {
          "teamAName": "Blue",
          "teamBName": "Orange",
          "scoringMode": "goldenPoint"
        }
        """

        let settings = try JSONDecoder().decode(MatchSettings.self, from: Data(json.utf8))

        XCTAssertEqual(settings.teamAPlayers, TeamPlayers(playerOneName: "Blue"))
        XCTAssertEqual(settings.teamBPlayers, TeamPlayers(playerOneName: "Orange"))
        XCTAssertEqual(settings.normalizedTeamAName, "Blue")
        XCTAssertEqual(settings.normalizedTeamBName, "Orange")
        XCTAssertEqual(settings.scoringMode, .goldenPoint)
    }

    func testMatchDecodesLegacyStoredMatchWithoutPlayers() throws {
        let json = """
        {
          "teamAName": "Blue",
          "teamBName": "Orange",
          "scoringMode": "starPoint",
          "teamA": { "points": 1, "games": 0, "sets": 0 },
          "teamB": { "points": 0, "games": 0, "sets": 0 },
          "status": "active",
          "history": []
        }
        """

        let match = try JSONDecoder().decode(Match.self, from: Data(json.utf8))

        XCTAssertEqual(match.teamAName, "Blue")
        XCTAssertEqual(match.teamBName, "Orange")
        XCTAssertEqual(match.teamAPlayers, .empty)
        XCTAssertEqual(match.teamBPlayers, .empty)
        XCTAssertEqual(match.teamA.points, 1)
    }

    func testAddingPointUpdatesSelectedTeam() {
        var match = Match.new()

        ScoreEngine.addPoint(to: .teamA, in: &match)

        XCTAssertEqual(match.teamA.points, 1)
        XCTAssertEqual(match.teamB.points, 0)
        XCTAssertEqual(match.history.count, 1)
    }

    func testUndoingPointRestoresPreviousScore() {
        var match = Match.new()
        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamB, in: &match)

        ScoreEngine.undoLastPoint(in: &match)

        XCTAssertEqual(match.teamA.points, 1)
        XCTAssertEqual(match.teamB.points, 0)
        XCTAssertEqual(match.history.count, 1)
    }

    func testWinningBasicGameResetsPointsAndAddsGame() {
        var match = Match.new()

        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamA, in: &match)

        XCTAssertEqual(match.teamA.points, 0)
        XCTAssertEqual(match.teamB.points, 0)
        XCTAssertEqual(match.teamA.games, 1)
        XCTAssertEqual(match.teamB.games, 0)
    }

    func testWinningSetResetsGamesAndAddsSet() {
        var match = Match.new()

        winGames(6, for: .teamA, in: &match)

        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(match.teamB.games, 0)
        XCTAssertEqual(match.teamA.sets, 1)
        XCTAssertEqual(match.teamB.sets, 0)
    }

    func testGoldenPointWinsGameAtFortyAll() {
        var match = Match.new(scoringMode: .goldenPoint)
        addPoints(3, to: .teamA, in: &match)
        addPoints(3, to: .teamB, in: &match)

        ScoreEngine.addPoint(to: .teamA, in: &match)

        XCTAssertEqual(match.teamA.games, 1)
        XCTAssertEqual(match.teamB.games, 0)
        XCTAssertEqual(match.teamA.points, 0)
        XCTAssertEqual(match.teamB.points, 0)
    }

    func testScoringModeDisplayNamesAreClear() {
        XCTAssertEqual(ScoringMode.starPoint.displayName, "Star Point")
        XCTAssertEqual(ScoringMode.advantage.displayName, "Advantage")
        XCTAssertEqual(ScoringMode.goldenPoint.displayName, "Golden Point")
    }

    func testStarPointIsNotGoldenPointAtFortyAll() {
        var starPointMatch = Match.new(scoringMode: .starPoint)
        addPoints(3, to: .teamA, in: &starPointMatch)
        addPoints(3, to: .teamB, in: &starPointMatch)

        ScoreEngine.addPoint(to: .teamA, in: &starPointMatch)

        XCTAssertEqual(starPointMatch.teamA.games, 0)
        XCTAssertEqual(starPointMatch.teamA.points, 4)
        XCTAssertEqual(starPointMatch.teamB.points, 3)
        XCTAssertEqual(ScoreDisplay(match: starPointMatch).statusText, "Advantage Team A")

        var goldenPointMatch = Match.new(scoringMode: .goldenPoint)
        addPoints(3, to: .teamA, in: &goldenPointMatch)
        addPoints(3, to: .teamB, in: &goldenPointMatch)

        ScoreEngine.addPoint(to: .teamA, in: &goldenPointMatch)

        XCTAssertEqual(goldenPointMatch.teamA.games, 1)
        XCTAssertEqual(goldenPointMatch.teamA.points, 0)
        XCTAssertEqual(goldenPointMatch.teamB.points, 0)
    }

    func testStarPointUsesTwoAdvantagesThenNextPointWins() {
        var match = Match.new(scoringMode: .starPoint)
        addPoints(3, to: .teamA, in: &match)
        addPoints(3, to: .teamB, in: &match)

        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Deuce")

        ScoreEngine.addPoint(to: .teamA, in: &match)
        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Advantage Team A")

        ScoreEngine.addPoint(to: .teamB, in: &match)
        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Deuce")

        ScoreEngine.addPoint(to: .teamB, in: &match)
        XCTAssertEqual(match.teamB.games, 0)
        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Second Advantage Team B")

        ScoreEngine.addPoint(to: .teamA, in: &match)
        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(match.teamB.games, 0)
        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Star Point")

        ScoreEngine.addPoint(to: .teamB, in: &match)
        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(match.teamB.games, 1)
        XCTAssertEqual(match.teamA.points, 0)
        XCTAssertEqual(match.teamB.points, 0)
    }

    func testStarPointSecondAdvantageCanWinGame() {
        var match = Match.new(scoringMode: .starPoint)
        addPoints(3, to: .teamA, in: &match)
        addPoints(3, to: .teamB, in: &match)

        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamB, in: &match)
        ScoreEngine.addPoint(to: .teamA, in: &match)

        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Second Advantage Team A")

        ScoreEngine.addPoint(to: .teamA, in: &match)

        XCTAssertEqual(match.teamA.games, 1)
        XCTAssertEqual(match.teamB.games, 0)
        XCTAssertEqual(match.teamA.points, 0)
        XCTAssertEqual(match.teamB.points, 0)
    }

    func testAdvantageRequiresTwoPointLeadAfterDeuce() {
        var match = Match.new(scoringMode: .advantage)
        addPoints(3, to: .teamA, in: &match)
        addPoints(3, to: .teamB, in: &match)

        ScoreEngine.addPoint(to: .teamA, in: &match)

        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Advantage Team A")

        ScoreEngine.addPoint(to: .teamA, in: &match)

        XCTAssertEqual(match.teamA.games, 1)
        XCTAssertEqual(match.teamA.points, 0)
        XCTAssertEqual(match.teamB.points, 0)
    }

    func testAdvantageCanContinueBeyondTwoDeuces() {
        var match = Match.new(scoringMode: .advantage)
        addPoints(3, to: .teamA, in: &match)
        addPoints(3, to: .teamB, in: &match)

        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamB, in: &match)
        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(match.teamB.games, 0)
        XCTAssertEqual(match.teamA.points, 4)
        XCTAssertEqual(match.teamB.points, 4)
        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Deuce")

        ScoreEngine.addPoint(to: .teamB, in: &match)
        ScoreEngine.addPoint(to: .teamA, in: &match)
        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(match.teamB.games, 0)
        XCTAssertEqual(match.teamA.points, 5)
        XCTAssertEqual(match.teamB.points, 5)
        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Deuce")

        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamB, in: &match)
        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(match.teamB.games, 0)
        XCTAssertEqual(match.teamA.points, 6)
        XCTAssertEqual(match.teamB.points, 6)
        XCTAssertEqual(ScoreDisplay(match: match).statusText, "Deuce")

        ScoreEngine.addPoint(to: .teamB, in: &match)
        ScoreEngine.addPoint(to: .teamB, in: &match)

        XCTAssertEqual(match.teamA.games, 0)
        XCTAssertEqual(match.teamB.games, 1)
        XCTAssertEqual(match.teamA.points, 0)
        XCTAssertEqual(match.teamB.points, 0)
    }

    func testResettingMatchKeepsSetupAndClearsScore() {
        var match = Match.new(
            teamAName: "Left",
            teamBName: "Right",
            scoringMode: .goldenPoint,
            teamAPlayers: TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob")
        )
        ScoreEngine.addPoint(to: .teamA, in: &match)

        ScoreEngine.reset(&match)

        XCTAssertEqual(match.teamAName, "Alice / Bob")
        XCTAssertEqual(match.teamBName, "Right")
        XCTAssertEqual(match.teamAPlayers, TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"))
        XCTAssertEqual(match.scoringMode, .goldenPoint)
        XCTAssertEqual(match.teamA, TeamScore())
        XCTAssertEqual(match.teamB, TeamScore())
        XCTAssertTrue(match.history.isEmpty)
    }

    func testScoreDisplayFormatsMatchForViews() {
        var match = Match.new(teamAName: "Blue", teamBName: "Orange")
        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamB, in: &match)
        ScoreEngine.addPoint(to: .teamB, in: &match)

        let display = ScoreDisplay(match: match)

        XCTAssertEqual(display.statusText, "Star Point")
        XCTAssertEqual(display.teamA.name, "Blue")
        XCTAssertEqual(display.teamA.pointsText, "15")
        XCTAssertEqual(display.teamB.name, "Orange")
        XCTAssertEqual(display.teamB.pointsText, "30")
        XCTAssertEqual(display.gamesText, "0-0")
        XCTAssertEqual(display.setsText, "0-0")
        XCTAssertTrue(display.canUndo)
    }

    func testMatchSummaryDisplayFormatsCompanionSummary() {
        var match = Match.new(teamAName: "Blue", teamBName: "Orange")
        ScoreEngine.addPoint(to: .teamA, in: &match)

        let summary = MatchSummaryDisplay(match: match)

        XCTAssertEqual(summary.title, "Blue vs Orange")
        XCTAssertEqual(summary.statusText, "Star Point")
        XCTAssertEqual(summary.pointsText, "15 - 0")
        XCTAssertEqual(summary.gamesText, "0-0")
        XCTAssertEqual(summary.setsText, "0-0")
    }

    func testCompletedMatchDisplayFormatsHistoryRow() {
        let completedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let completedMatch = CompletedMatch(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            completedAt: completedAt,
            teamAName: "Blue",
            teamBName: "Orange",
            teamASets: 2,
            teamBSets: 1,
            teamAGames: 6,
            teamBGames: 4,
            scoringMode: .advantage
        )
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)

        let display = CompletedMatchDisplay(match: completedMatch, dateFormatter: formatter)

        XCTAssertEqual(display.dateText, "2027-01-15 08:00")
        XCTAssertEqual(display.teamsText, "Blue vs Orange")
        XCTAssertEqual(display.setsText, "2-1")
        XCTAssertEqual(display.gamesText, "6-4")
        XCTAssertEqual(display.scoringModeText, "Advantage")
    }

    func testMatchDetailDisplayFormatsCompletedMatchDetail() {
        let completedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let completedMatch = CompletedMatch(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
            completedAt: completedAt,
            teamAName: "Alice / Bob",
            teamBName: "Carol / Dana",
            teamAPlayers: TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"),
            teamBPlayers: TeamPlayers(playerOneName: "Carol", playerTwoName: "Dana"),
            teamASets: 2,
            teamBSets: 0,
            teamAGames: 6,
            teamBGames: 2,
            scoringMode: .goldenPoint
        )
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)

        let display = MatchDetailDisplay(match: completedMatch, dateFormatter: formatter)

        XCTAssertEqual(display.title, "Alice / Bob vs Carol / Dana")
        XCTAssertEqual(display.dateText, "2027-01-15 08:00")
        XCTAssertEqual(display.winnerText, "Alice / Bob")
        XCTAssertEqual(display.finalScoreText, "2-0")
        XCTAssertEqual(display.setsText, "2-0")
        XCTAssertEqual(display.gamesText, "6-2")
        XCTAssertEqual(display.scoringModeText, "Golden Point")
        XCTAssertEqual(display.teamAText, "Alice / Bob")
        XCTAssertEqual(display.teamBText, "Carol / Dana")
        XCTAssertEqual(display.teamAPlayersText, "Alice / Bob")
        XCTAssertEqual(display.teamBPlayersText, "Carol / Dana")
    }

    func testMatchDetailDisplayFallsBackToGamesWinnerWhenSetsAreTied() {
        let completedMatch = CompletedMatch(
            teamAName: "Blue",
            teamBName: "Orange",
            teamASets: 0,
            teamBSets: 0,
            teamAGames: 3,
            teamBGames: 5,
            scoringMode: .starPoint
        )

        let display = MatchDetailDisplay(match: completedMatch)

        XCTAssertEqual(display.winnerText, "Orange")
    }

    func testCompletedMatchStoresPlayerNamesFromMatch() {
        let match = Match.new(
            scoringMode: .goldenPoint,
            teamAPlayers: TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"),
            teamBPlayers: TeamPlayers(playerOneName: "Carol", playerTwoName: "Dana")
        )

        let completedMatch = CompletedMatch(match: match)

        XCTAssertEqual(completedMatch.teamAName, "Alice / Bob")
        XCTAssertEqual(completedMatch.teamBName, "Carol / Dana")
        XCTAssertEqual(completedMatch.teamAPlayers, TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"))
        XCTAssertEqual(completedMatch.teamBPlayers, TeamPlayers(playerOneName: "Carol", playerTwoName: "Dana"))
        XCTAssertEqual(completedMatch.scoringMode, .goldenPoint)
    }

    private func addPoints(_ count: Int, to team: Team, in match: inout Match) {
        for _ in 0..<count {
            ScoreEngine.addPoint(to: team, in: &match)
        }
    }

    private func winGames(_ count: Int, for team: Team, in match: inout Match) {
        for _ in 0..<count {
            addPoints(4, to: team, in: &match)
        }
    }
}

final class PressurePointTests: XCTestCase {
    private func play(_ team: Team, _ count: Int, in match: inout Match) {
        for _ in 0..<count { ScoreEngine.addPoint(to: team, in: &match) }
    }

    func testNoPressurePointAtStartOfMatch() {
        XCTAssertNil(ScoreEngine.pressurePoint(for: Match.new()))
    }

    func testSetPointAtFortyWhenLeadingFiveGamesToFour() {
        var match = Match.new(scoringMode: .goldenPoint)
        play(.teamA, 4 * 5, in: &match)
        play(.teamB, 4 * 4, in: &match)
        XCTAssertEqual(match.teamA.games, 5)
        XCTAssertEqual(match.teamB.games, 4)
        XCTAssertNil(ScoreEngine.pressurePoint(for: match))
        play(.teamA, 3, in: &match)
        XCTAssertEqual(ScoreEngine.pressurePoint(for: match), .setPoint(.teamA))
        XCTAssertEqual(ScoreDisplay(match: match).pressurePoint, .setPoint(.teamA))
    }

    func testMatchPointInFinalSetAndClearedAfterMatchEnds() {
        var match = Match.new(scoringMode: .goldenPoint, rules: MatchRules(gamesPerSet: 4, setsToWin: 1, tieBreakAt: 4))
        play(.teamB, 4 * 3, in: &match)
        play(.teamB, 3, in: &match)
        XCTAssertEqual(ScoreEngine.pressurePoint(for: match), .matchPoint(.teamB))
        play(.teamB, 1, in: &match)
        XCTAssertEqual(match.status, .complete)
        XCTAssertNil(ScoreEngine.pressurePoint(for: match))
    }

    func testGoldenPointAtFortyAllCanBeMatchPointForTheLeaderOnly() {
        var match = Match.new(scoringMode: .goldenPoint, rules: MatchRules(gamesPerSet: 4, setsToWin: 1, tieBreakAt: 4))
        play(.teamA, 4 * 3, in: &match)
        play(.teamB, 4 * 3, in: &match)
        play(.teamA, 3, in: &match)
        play(.teamB, 3, in: &match)
        XCTAssertNil(ScoreEngine.pressurePoint(for: match), "3-3 at 40-40: winning the game does not close the set")
        play(.teamA, 1, in: &match)
        play(.teamA, 3, in: &match)
        play(.teamB, 3, in: &match)
        XCTAssertEqual(ScoreEngine.pressurePoint(for: match), .matchPoint(.teamA))
    }

    func testTieBreakSetPointRequiresTargetAndMargin() {
        var match = Match.new(scoringMode: .goldenPoint)
        for _ in 0..<6 { play(.teamA, 4, in: &match); play(.teamB, 4, in: &match) }
        XCTAssertTrue(ScoreEngine.isTieBreak(in: match))
        play(.teamA, 6, in: &match)
        play(.teamB, 5, in: &match)
        XCTAssertEqual(ScoreEngine.pressurePoint(for: match), .setPoint(.teamA))
        play(.teamB, 1, in: &match)
        XCTAssertNil(ScoreEngine.pressurePoint(for: match))
    }

    func testPressurePointDoesNotMutateMatch() {
        var match = Match.new(scoringMode: .goldenPoint, rules: MatchRules(gamesPerSet: 4, setsToWin: 1, tieBreakAt: 4))
        play(.teamA, 4 * 3 + 3, in: &match)
        let before = match
        _ = ScoreEngine.pressurePoint(for: match)
        XCTAssertEqual(match.events.count, before.events.count)
        XCTAssertEqual(match.teamA, before.teamA)
        XCTAssertEqual(match.history.count, before.history.count)
    }
}
