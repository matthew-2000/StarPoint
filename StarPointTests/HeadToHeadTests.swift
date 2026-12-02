import XCTest

final class HeadToHeadTests: XCTestCase {
    private let first = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    private let second = UUID(uuidString: "00000000-0000-0000-0000-0000000000B2")!
    private let third = UUID(uuidString: "00000000-0000-0000-0000-0000000000C3")!
    private let fourth = UUID(uuidString: "00000000-0000-0000-0000-0000000000D4")!

    /// `firstTeam` is the first player's team; `secondTeam` the second player's.
    private func record(_ outcome: MatchOutcome, firstTeam: Team = .teamA, secondTeam: Team = .teamB, status: MatchStatus = .complete, at seconds: TimeInterval, secondName: String = "Second") -> CompletedMatch {
        let others: [(UUID, Team)] = firstTeam == secondTeam
            ? [(third, firstTeam == .teamA ? .teamB : .teamA), (fourth, firstTeam == .teamA ? .teamB : .teamA)]
            : [(third, firstTeam), (fourth, secondTeam)]
        var participants = [MatchParticipant(playerID: first, name: "First", team: firstTeam), MatchParticipant(playerID: second, name: secondName, team: secondTeam)]
        participants += others.map { MatchParticipant(playerID: $0.0, name: "Other", team: $0.1) }
        return CompletedMatch(completedAt: Date(timeIntervalSince1970: seconds), teamAName: "A", teamBName: "B", teamASets: 0, teamBSets: 0, teamAGames: 0, teamBGames: 0, scoringMode: .starPoint,
            participants: participants, status: status, outcome: status == .complete ? outcome : .unknown, outcomeIsExplicit: true, source: .manual, granularity: .outcome)
    }

    func testRecordIsSplitBetweenAgainstAndTogether() {
        let matches = [
            record(.teamA, at: 1),                                  // first beats second
            record(.teamB, at: 2),                                  // second beats first
            record(.teamB, firstTeam: .teamB, secondTeam: .teamA, at: 3), // first beats second from team B
            record(.teamA, firstTeam: .teamA, secondTeam: .teamA, at: 4), // together, win
            record(.teamB, firstTeam: .teamB, secondTeam: .teamB, at: 5)  // together, win as team B
        ]
        let summary = StatisticsEngine.headToHeadSummary(firstID: first, secondID: second, matches: matches)
        XCTAssertEqual(summary.against.played, 3)
        XCTAssertEqual(summary.firstWins, 2)
        XCTAssertEqual(summary.secondWins, 1)
        XCTAssertEqual(summary.together.played, 2)
        XCTAssertEqual(summary.together.wins, 2)
        XCTAssertTrue(summary.hasMet)
    }

    func testPerspectiveIsSymmetric() {
        let matches = [record(.teamA, at: 1), record(.teamA, at: 2), record(.teamB, at: 3)]
        let forward = StatisticsEngine.headToHeadSummary(firstID: first, secondID: second, matches: matches)
        let reverse = StatisticsEngine.headToHeadSummary(firstID: second, secondID: first, matches: matches)
        XCTAssertEqual(forward.firstWins, reverse.secondWins)
        XCTAssertEqual(forward.secondWins, reverse.firstWins)
        XCTAssertEqual(forward.recentAgainstIDs, reverse.recentAgainstIDs)
    }

    func testRecentMatchesAreNewestFirstAndLimited() {
        let matches = (1...7).map { record(.teamA, at: TimeInterval($0)) }
        let summary = StatisticsEngine.headToHeadSummary(firstID: first, secondID: second, matches: matches, recentLimit: 5)
        let expected = matches.sorted { $0.completedAt > $1.completedAt }.prefix(5).map(\.id)
        XCTAssertEqual(summary.recentAgainstIDs, Array(expected))
    }

    func testInterruptedMeetingsCountAsPlayedWithoutWinner() {
        let matches = [record(.teamA, at: 1), record(.teamA, status: .interrupted, at: 2), record(.teamA, status: .planned, at: 3)]
        let summary = StatisticsEngine.headToHeadSummary(firstID: first, secondID: second, matches: matches)
        XCTAssertEqual(summary.against.played, 2)
        XCTAssertEqual(summary.against.decided, 1)
        XCTAssertEqual(summary.firstWins, 1)
        XCTAssertEqual(summary.secondWins, 0)
    }

    func testIdentityComesFromIDsNotNames() {
        var renamed = record(.teamA, at: 1, secondName: "First")
        renamed.participants[1].name = "First"
        let summary = StatisticsEngine.headToHeadSummary(firstID: first, secondID: second, matches: [renamed])
        XCTAssertEqual(summary.against.played, 1)
        let stranger = StatisticsEngine.headToHeadSummary(firstID: first, secondID: UUID(), matches: [renamed])
        XCTAssertFalse(stranger.hasMet)
    }

    func testSamePlayerYieldsEmptySummary() {
        let summary = StatisticsEngine.headToHeadSummary(firstID: first, secondID: first, matches: [record(.teamA, at: 1)])
        XCTAssertFalse(summary.hasMet)
    }
}
