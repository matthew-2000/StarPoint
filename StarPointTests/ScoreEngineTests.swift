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

        XCTAssertEqual(display.statusText, "Active - Star Point")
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
        XCTAssertEqual(summary.statusText, "Active - Star Point")
        XCTAssertEqual(summary.pointsText, "15 - 0")
        XCTAssertEqual(summary.gamesText, "0-0")
        XCTAssertEqual(summary.setsText, "0-0")
    }
}
