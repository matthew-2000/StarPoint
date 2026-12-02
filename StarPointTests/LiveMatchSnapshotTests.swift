import XCTest

final class LiveMatchSnapshotTests: XCTestCase {
    func testSnapshotFollowsScoreAndUndo() {
        var match = Match.new(teamAName: "A", teamBName: "B", scoringMode: .goldenPoint)
        ScoreEngine.addPoint(to: .teamA, in: &match)
        var snapshot = LiveMatchSnapshot(match: match)
        XCTAssertEqual(snapshot.phase, .playing)
        XCTAssertEqual(snapshot.teamAPoints, "15")
        XCTAssertEqual(snapshot.teamBPoints, "0")
        XCTAssertNil(snapshot.winner)
        ScoreEngine.undoLastPoint(in: &match)
        snapshot = LiveMatchSnapshot(match: match)
        XCTAssertEqual(snapshot.teamAPoints, "0")
    }

    func testDecidedMatchHasRulesWinnerAndEndedHasNone() {
        var match = Match.new(teamAName: "A", teamBName: "B", scoringMode: .goldenPoint, rules: MatchRules(gamesPerSet: 4, setsToWin: 1, tieBreakAt: 4, tieBreakTarget: 7))
        for _ in 0..<16 { ScoreEngine.addPoint(to: .teamB, in: &match) }
        XCTAssertEqual(match.status, .complete)
        let decided = LiveMatchSnapshot(match: match)
        XCTAssertEqual(decided.phase, .decided)
        XCTAssertEqual(decided.winner, .teamB)
        XCTAssertEqual(decided.teamBSets, 1)
        XCTAssertFalse(decided.isTieBreak)
        let ended = LiveMatchSnapshot(match: match, ended: true)
        XCTAssertEqual(ended.phase, .ended)
        XCTAssertFalse(ended.isCurrent())
    }

    func testStaleSnapshotIsNotCurrent() {
        let match = Match.new()
        let snapshot = LiveMatchSnapshot(match: match, at: Date(timeIntervalSinceNow: -LiveMatchSnapshot.freshness - 1))
        XCTAssertFalse(snapshot.isCurrent())
        XCTAssertTrue(LiveMatchSnapshot(match: match).isCurrent())
    }
}
