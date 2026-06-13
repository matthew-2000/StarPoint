import XCTest

final class ScoreEngineTests: XCTestCase {
    func testCreatingNewMatchUsesDefaultState() {
        let match = Match.new()

        XCTAssertEqual(match.teamAName, "Team A")
        XCTAssertEqual(match.teamBName, "Team B")
        XCTAssertEqual(match.scoringMode, .starPoint)
        XCTAssertEqual(match.teamA, TeamScore())
        XCTAssertEqual(match.teamB, TeamScore())
        XCTAssertEqual(match.status, .active)
        XCTAssertTrue(match.history.isEmpty)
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

    func testResettingMatchKeepsSetupAndClearsScore() {
        var match = Match.new(teamAName: "Left", teamBName: "Right", scoringMode: .goldenPoint)
        ScoreEngine.addPoint(to: .teamA, in: &match)

        ScoreEngine.reset(&match)

        XCTAssertEqual(match.teamAName, "Left")
        XCTAssertEqual(match.teamBName, "Right")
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
