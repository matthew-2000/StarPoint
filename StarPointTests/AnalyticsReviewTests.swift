import XCTest

final class AnalyticsReviewTests: XCTestCase {
    private let a = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private let b = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    private let c = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!
    private let d = UUID(uuidString: "00000000-0000-0000-0000-000000000004")!
    private let e = UUID(uuidString: "00000000-0000-0000-0000-000000000005")!

    func testExactPairsHeadToHeadSeparatesPartnersAndOpponents() {
        let fixtures = [record([a,b], [c,d], winner: .teamA), record([d,c], [b,a], winner: .teamA), record([a,c], [b,d], winner: .teamA), record([a,b], [c,e], winner: .teamA)]
        let h2h = StatisticsEngine.pairHeadToHead(playerIDs: [b,a], opponentIDs: [d,c], matches: fixtures)
        XCTAssertEqual(h2h.played, 2)
        XCTAssertEqual(h2h.wins, 1)
        XCTAssertEqual(h2h.losses, 1)
        XCTAssertEqual(h2h.winRate, 0.5)
        XCTAssertEqual(StatisticsEngine.headToHead(playerID: a, opponentID: c, matches: fixtures).played, 3)
        XCTAssertEqual(StatisticsEngine.summary(playerID: a, matches: fixtures, filter: StatisticsFilter(partnerID: c)).played, 1)
    }

    func testPairsRejectMalformedExtraSlotsAndHonorPartnerFilter() {
        var malformed = record([a,b], [c,d])
        malformed.participants.append(MatchParticipant(name: "Unknown extra", team: .teamA))
        let valid = record([a,c], [b,d])
        let exact = StatisticsEngine.pairHeadToHead(playerIDs: [a,b], opponentIDs: [c,d], matches: [malformed])
        XCTAssertEqual(exact.played, 0)
        XCTAssertEqual(StatisticsEngine.pairHeadToHead(playerIDs: [a,b,b], opponentIDs: [c,d], matches: [record([a,b], [c,d])]).played, 0)
        let pairs = StatisticsEngine.pairs(matches: [malformed,valid], filter: StatisticsFilter(partnerID: a))
        XCTAssertEqual(pairs.count, 1)
        XCTAssertEqual(Set(pairs[0].playerIDs), Set([a,c]))
    }

    func testPartialSetDoesNotCreateFirstSetOrStraightSetsRecord() {
        var fixture = record([a,b], [c,d])
        fixture.applyManualResult(sets: [SetResult(teamAGames: 4, teamBGames: 2)], outcome: .teamA, status: .complete, explicitOutcome: true)
        let stats = StatisticsEngine.summary(playerID: a, matches: [fixture])
        XCTAssertEqual(stats.gamesWon, 4)
        XCTAssertEqual(stats.firstSetsPlayed, 0)
        XCTAssertEqual(stats.firstSetsWon, 0)
        XCTAssertEqual(stats.straightSetWins, 0)
    }

    func testSetOnlyTieBreakDoesNotRequireUnknownPointTotals() {
        var fixture = record([a,b], [c,d])
        fixture.applyManualResult(sets: [SetResult(teamAGames: 7, teamBGames: 6), SetResult(teamAGames: 6, teamBGames: 1)], outcome: .teamA, status: .complete, explicitOutcome: false)
        XCTAssertTrue(fixture.validationErrors.isEmpty)
        let stats = StatisticsEngine.summary(playerID: a, matches: [fixture])
        XCTAssertEqual(stats.tieBreaksPlayed, 1)
        XCTAssertEqual(stats.tieBreaksWon, 1)
        XCTAssertEqual(stats.pointMatchCount, 0)
        XCTAssertNil(stats.pointWinRate)
        XCTAssertEqual(stats.straightSetWins, 1)
    }

    func testLegacyAggregateSetsAreKnownButOutcomeAndFullGamesAreNot() {
        var fixture = record([a,b], [c,d])
        fixture.source = .legacy
        fixture.outcome = .unknown
        fixture.outcomeIsExplicit = false
        fixture.teamASets = 1
        fixture.teamBSets = 0
        fixture.teamAGames = 3
        fixture.teamBGames = 2
        let stats = StatisticsEngine.summary(playerID: a, matches: [fixture])
        XCTAssertEqual(stats.setsWon, 1)
        XCTAssertEqual(stats.setMatchCount, 1)
        XCTAssertEqual(stats.gameMatchCount, 0)
        XCTAssertEqual(stats.decided, 0)
        XCTAssertNil(stats.winRate)
        XCTAssertNil(stats.gameWinRate)
    }

    func testTimelineGameSetAndFinalBoundaries() {
        var match = Match.new(rules: MatchRules(gamesPerSet: 4, setsToWin: 1, tieBreakAt: 4))
        match.participants = [MatchParticipant(playerID: a, name: "A", team: .teamA)]
        for _ in 0..<16 { ScoreEngine.addPoint(to: .teamA, in: &match) }
        let entries = MatchTimeline.entries(for: CompletedMatch(match: match))
        XCTAssertEqual(entries.count, 16)
        XCTAssertNil(entries[2].gameWinner)
        XCTAssertEqual(entries[3].gameWinner, .teamA)
        XCTAssertEqual(entries[3].gamesA, 1)
        XCTAssertEqual(entries[3].pointsA, "0")
        XCTAssertEqual(entries.last?.gameWinner, .teamA)
        XCTAssertEqual(entries.last?.setWinner, .teamA)
        XCTAssertEqual(entries.last?.setsA, 1)
        XCTAssertEqual(entries.last?.gamesA, 0)
        XCTAssertEqual(entries.last?.pointBalance, 16)
    }

    func testTimelineTieBreakIsNumericAndPartialGamesContributeOnce() {
        var match = Match.new()
        match.participants = [MatchParticipant(playerID: a, name: "A", team: .teamA)]
        for _ in 0..<6 {
            for _ in 0..<4 { ScoreEngine.addPoint(to: .teamA, in: &match) }
            for _ in 0..<4 { ScoreEngine.addPoint(to: .teamB, in: &match) }
        }
        for _ in 0..<6 { ScoreEngine.addPoint(to: .teamA, in: &match); ScoreEngine.addPoint(to: .teamB, in: &match) }
        let ongoing = CompletedMatch(match: match)
        let entries = MatchTimeline.entries(for: ongoing)
        XCTAssertEqual(entries.last?.pointsA, "6")
        XCTAssertEqual(entries.last?.pointsB, "6")
        XCTAssertEqual(entries.last?.isTieBreak, true)
        XCTAssertNil(entries.last?.gameWinner)
        let partial = StatisticsEngine.summary(playerID: a, matches: [ongoing])
        XCTAssertEqual(partial.gamesWon, 6)
        XCTAssertEqual(partial.gamesLost, 6)
        XCTAssertEqual(partial.tieBreaksPlayed, 0)
        XCTAssertEqual(partial.decided, 0)
        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamA, in: &match)
        let finishedSet = CompletedMatch(match: match)
        let after = StatisticsEngine.summary(playerID: a, matches: [finishedSet])
        XCTAssertEqual(after.gamesWon, 7)
        XCTAssertEqual(after.gamesLost, 6)
        XCTAssertEqual(after.tieBreaksPlayed, 1)
        XCTAssertEqual(after.pointsWon, 32)
        XCTAssertEqual(after.pointsLost, 30)
        XCTAssertEqual(MatchTimeline.entries(for: finishedSet).last?.setWinner, .teamA)
    }

    private func record(_ teamA: [UUID], _ teamB: [UUID], winner: MatchOutcome = .teamA) -> CompletedMatch {
        let participants = teamA.map { MatchParticipant(playerID: $0, name: $0.uuidString, team: .teamA) }
            + teamB.map { MatchParticipant(playerID: $0, name: $0.uuidString, team: .teamB) }
        return CompletedMatch(teamAName: "A", teamBName: "B", teamASets: 0, teamBSets: 0, teamAGames: 0, teamBGames: 0,
            scoringMode: .starPoint, participants: participants, outcome: winner, outcomeIsExplicit: true, source: .manual)
    }
}
