import XCTest

final class StatisticsEngineTests: XCTestCase {
    private let owner = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private let partner = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    private let opponent = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!

    private func record(outcome: MatchOutcome = .teamA, status: MatchStatus = .complete, date: Date = Date(timeIntervalSince1970: 1_000), sets: [SetResult] = [], events: [PointEvent] = [], ownTeam: Team = .teamA) -> CompletedMatch {
        CompletedMatch(completedAt: date, teamAName: "A", teamBName: "B", teamASets: sets.filter { $0.winner == .teamA }.count, teamBSets: sets.filter { $0.winner == .teamB }.count, teamAGames: 0, teamBGames: 0, scoringMode: .starPoint,
            participants: [MatchParticipant(playerID: owner, name: "Owner", team: ownTeam), MatchParticipant(playerID: partner, name: "Partner", team: ownTeam), MatchParticipant(playerID: opponent, name: "Opponent", team: ownTeam == .teamA ? .teamB : .teamA)],
            status: status, outcome: outcome, outcomeIsExplicit: true, source: events.isEmpty ? .manual : .watch, granularity: !events.isEmpty ? .points : sets.isEmpty ? .outcome : .sets, sets: sets, events: events)
    }

    func testEmptyDenominatorsRemainUnknown() {
        let stats = StatisticsEngine.summary(playerID: owner, matches: [])
        XCTAssertEqual(stats.played, 0)
        XCTAssertNil(stats.winRate)
        XCTAssertNil(stats.pointWinRate)
        XCTAssertNil(stats.averageDuration)
        XCTAssertNil(stats.winLossRatio)
    }

    func testInterruptedUnknownAndPlannedDoNotInventOutcomes() {
        let records = [record(), record(outcome: .teamB), record(outcome: .draw), record(outcome: .unknown), record(outcome: .teamA, status: .interrupted), record(status: .planned), record(status: .cancelled)]
        let stats = StatisticsEngine.summary(playerID: owner, matches: records)
        XCTAssertEqual(stats.played, 5)
        XCTAssertEqual(stats.wins, 1)
        XCTAssertEqual(stats.losses, 1)
        XCTAssertEqual(stats.draws, 1)
        XCTAssertEqual(stats.decided, 3)
        XCTAssertEqual(stats.winRate!, 1.0 / 3.0, accuracy: 0.00001)
        XCTAssertEqual(stats.interrupted, 1)
    }

    func testTeamBPlayerPerspectiveIsReversed() {
        let stats = StatisticsEngine.summary(playerID: owner, matches: [record(outcome: .teamB, ownTeam: .teamB)])
        XCTAssertEqual(stats.wins, 1)
        XCTAssertEqual(stats.recentForm, [.teamA])
    }

    func testMissingIdentityIsNotInferredFromNames() {
        var match = record()
        match.participants = []
        XCTAssertEqual(StatisticsEngine.summary(playerID: owner, matches: [match]).played, 0)
    }

    func testAmbiguousIdentityIsExcluded() {
        var match = record()
        match.participants.append(MatchParticipant(playerID: owner, name: "Same", team: .teamB))
        XCTAssertEqual(StatisticsEngine.summary(playerID: owner, matches: [match]).played, 0)
    }

    func testOutcomeOnlyRecordsDoNotContributeMissingScores() {
        var match = record()
        match.teamASets = 2
        match.teamAGames = 6
        let stats = StatisticsEngine.summary(playerID: owner, matches: [match])
        XCTAssertEqual(stats.wins, 1)
        XCTAssertEqual(stats.setMatchCount, 0)
        XCTAssertEqual(stats.gameMatchCount, 0)
        XCTAssertEqual(stats.pointMatchCount, 0)
        XCTAssertNil(stats.setWinRate)
        XCTAssertNil(stats.gameWinRate)
    }

    func testActualSetsAndPointsHaveSeparateCoverage() {
        let match = record(sets: [SetResult(teamAGames: 6, teamBGames: 2), SetResult(teamAGames: 6, teamBGames: 4)], events: [
            PointEvent(sequence: 1, team: .teamA), PointEvent(sequence: 2, team: .teamB), PointEvent(sequence: 3, team: .teamA, isDecidingPoint: true)])
        let stats = StatisticsEngine.summary(playerID: owner, matches: [match, record()])
        XCTAssertEqual(stats.setsWon, 2)
        XCTAssertEqual(stats.gamesWon, 12)
        XCTAssertEqual(stats.gamesLost, 6)
        XCTAssertEqual(stats.gameMatchCount, 1)
        XCTAssertEqual(stats.pointsWon, 2)
        XCTAssertEqual(stats.pointsLost, 1)
        XCTAssertEqual(stats.pointMatchCount, 1)
        XCTAssertEqual(stats.decidingPointsWon, 1)
        XCTAssertEqual(stats.decidingPointsPlayed, 1)
    }

    func testDuplicateDeliveryAndCorrectionRecalculate() {
        let original = record()
        var corrected = original
        corrected.outcome = .teamB
        corrected.updatedAt = original.updatedAt.addingTimeInterval(1)
        let stats = StatisticsEngine.summary(playerID: owner, matches: [original, corrected, original])
        XCTAssertEqual(stats.played, 1)
        XCTAssertEqual(stats.wins, 0)
        XCTAssertEqual(stats.losses, 1)
        XCTAssertEqual(StatisticsEngine.summary(playerID: owner, matches: []).played, 0)
    }

    func testDateFilterUsesCorrectedVersionBeforeFiltering() {
        var original = record(date: Date(timeIntervalSince1970: 1_000))
        original.updatedAt = Date(timeIntervalSince1970: 2_000)
        var corrected = original
        corrected.completedAt = Date(timeIntervalSince1970: 3_000)
        corrected.updatedAt = Date(timeIntervalSince1970: 4_000)
        let stats = StatisticsEngine.summary(playerID: owner, matches: [corrected, original], filter: StatisticsFilter(toDate: Date(timeIntervalSince1970: 2_000)))
        XCTAssertEqual(stats.played, 0)
    }

    func testPartnersAndOpponentsRemainDistinct() {
        let matches = [record(), record(outcome: .teamB)]
        let partners = StatisticsEngine.partners(playerID: owner, matches: matches)
        let opponents = StatisticsEngine.opponents(playerID: owner, matches: matches)
        XCTAssertEqual(partners.map(\.playerID), [partner])
        XCTAssertEqual(opponents.map(\.playerID), [opponent])
        XCTAssertEqual(partners.first?.played, 2)
        XCTAssertEqual(opponents.first?.winRate, 0.5)
        XCTAssertEqual(StatisticsEngine.summary(playerID: owner, matches: matches, filter: StatisticsFilter(partnerID: opponent)).played, 0)
    }

    func testPairAggregationCountsMatchesOnce() {
        let match = record()
        let pairs = StatisticsEngine.pairs(matches: [match, match])
        XCTAssertEqual(pairs.count, 1)
        XCTAssertEqual(pairs.first?.statistics.played, 1)
        XCTAssertEqual(Set(pairs.first?.playerIDs ?? []), Set([owner, partner]))
    }

    func testStreaksAndUnknownResultsBreakRuns() {
        let outcomes: [MatchOutcome] = [.teamA, .teamA, .teamB, .teamA, .unknown, .teamA, .teamA, .teamA]
        let matches = outcomes.enumerated().map { record(outcome: $0.element, date: Date(timeIntervalSince1970: Double($0.offset))) }
        let stats = StatisticsEngine.summary(playerID: owner, matches: matches)
        XCTAssertEqual(stats.bestWinStreak, 3)
        XCTAssertEqual(stats.currentWinStreak, 3)
        XCTAssertEqual(stats.bestLossStreak, 1)
    }

    func testDurationDenominatorExcludesMissingValues() {
        var known = record()
        known.duration = 3_600
        let stats = StatisticsEngine.summary(playerID: owner, matches: [known, record()])
        XCTAssertEqual(stats.totalDuration, 3_600)
        XCTAssertEqual(stats.averageDuration, 3_600)
        XCTAssertEqual(stats.durationMatchCount, 1)
    }

    func testMonthlyTrendUsesCalendarBoundaries() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let jan = calendar.date(from: DateComponents(year: 2026, month: 1, day: 31))!
        let feb = calendar.date(from: DateComponents(year: 2026, month: 2, day: 1))!
        let trend = StatisticsEngine.trend(playerID: owner, matches: [record(date: jan), record(outcome: .teamB, date: feb)], calendar: calendar)
        XCTAssertEqual(trend.count, 2)
        XCTAssertEqual(trend.map(\.wins), [1, 0])
        XCTAssertEqual(trend.map(\.played), [1, 1])
    }

    func testComebackRequiresAnActualFirstSetAndCompletedWin() {
        let match = record(sets: [SetResult(teamAGames: 2, teamBGames: 6), SetResult(teamAGames: 6, teamBGames: 4), SetResult(teamAGames: 7, teamBGames: 6, teamATieBreakPoints: 8, teamBTieBreakPoints: 6)])
        let stats = StatisticsEngine.summary(playerID: owner, matches: [match])
        XCTAssertEqual(stats.comebackWins, 1)
        XCTAssertEqual(stats.firstSetsWon, 0)
        XCTAssertEqual(stats.firstSetsPlayed, 1)
        XCTAssertEqual(stats.tieBreaksPlayed, 1)
        XCTAssertEqual(stats.tieBreaksWon, 1)
    }
}
