import XCTest

final class HistoricalStatisticsTests: XCTestCase {
    private func sourceMatch() throws -> (CompletedMatch, UUID) {
        let data = Data(#"""
        {"schema_version":1,"format":"starpoint_legacy_import_proposal",
        "players":[{"id":"a","name":"Alpha"},{"id":"b","name":"Beta"},{"id":"c","name":"Gamma"},{"id":"d","name":"Delta"}],
        "matches":[{"date":"2024-04-01","timezone_assumed":"Europe/Rome","displayed_start":"18:00","displayed_end":"19:00",
        "local_import_key":"synthetic-nonstandard","team_a":[{"player_id":"a"},{"player_id":"b"}],"team_b":[{"player_id":"c"},{"player_id":"d"}],
        "sets":[{"team_a_games":4,"team_b_games":1},{"team_a_games":7,"team_b_games":6}],"winner":"A","scoring_mode":null}]}
        """#.utf8)
        let preview = try HistoricalImport.preview(data: data)
        let match = try XCTUnwrap(preview.matches.first)
        return (match, try XCTUnwrap(match.participants.first?.playerID))
    }

    func testReportedNonstandardSetsContributeWithoutInventingRulesOrTieBreaks() throws {
        let (match, player) = try sourceMatch()
        XCTAssertTrue(match.validationErrors.isEmpty)
        let stats = StatisticsEngine.summary(playerID: player, matches: [match])
        XCTAssertEqual(stats.setsWon, 2)
        XCTAssertEqual(stats.gamesWon, 11)
        XCTAssertEqual(stats.gamesLost, 7)
        XCTAssertEqual(stats.firstSetsWon, 1)
        XCTAssertEqual(stats.tieBreaksPlayed, 0, "7-6 in an unknown source format does not establish a recorded tie-break")
        XCTAssertEqual(stats.straightSetWins, 0, "No standard match format is inferred")
        XCTAssertEqual(stats.pointMatchCount, 0)
        XCTAssertEqual(stats.durationMatchCount, 0)
    }

    func testUnknownImportedScoringDoesNotMasqueradeAsDefaultMode() throws {
        let (match, player) = try sourceMatch()
        let all = StatisticsEngine.summary(playerID: player, matches: [match])
        XCTAssertEqual(all.played, 1)
        let starPointOnly = StatisticsEngine.summary(playerID: player, matches: [match], filter: StatisticsFilter(scoringMode: .starPoint))
        XCTAssertEqual(starPointOnly.played, 0)
        let imports = StatisticsEngine.summary(playerID: player, matches: [match], filter: StatisticsFilter(source: .imported))
        XCTAssertEqual(imports.played, 1)
    }
    func testCalendarEvidenceExcludesUnreviewedDatesButKeepsObservedTotals() throws {
        var (match, player) = try sourceMatch()
        match.importMetadata?.yearAssumed = true
        match.importMetadata?.yearConfirmed = false
        XCTAssertEqual(StatisticsEngine.summary(playerID: player, matches: [match]).played, 1)
        XCTAssertTrue(StatisticsEngine.confirmedTrend(playerID: player, matches: [match]).isEmpty)
        match.importMetadata?.yearConfirmed = true
        XCTAssertEqual(StatisticsEngine.confirmedTrend(playerID: player, matches: [match]).first?.played, 1)
        match.importMetadata?.reviewFlags.append("overlapping_displayed_time")
        XCTAssertTrue(StatisticsEngine.confirmedTrend(playerID: player, matches: [match]).isEmpty)
        match.importMetadata?.reviewFlags.append("overlap_reviewed")
        XCTAssertEqual(StatisticsEngine.confirmedTrend(playerID: player, matches: [match]).first?.played, 1)
        XCTAssertTrue(StatisticsEngine.confirmedTrend(playerID: player, matches: [match], filter: StatisticsFilter(source: .watch)).isEmpty)
    }

    func testUncertainCorrectedDateCannotResurrectConfirmedDuplicateInTrend() throws {
        let (original, player) = try sourceMatch()
        var corrected = original
        corrected.updatedAt = original.updatedAt.addingTimeInterval(1)
        corrected.importMetadata?.yearAssumed = true
        corrected.importMetadata?.yearConfirmed = false
        XCTAssertTrue(StatisticsEngine.confirmedTrend(playerID: player, matches: [corrected, original]).isEmpty)
        XCTAssertEqual(StatisticsEngine.summary(playerID: player, matches: [corrected, original]).played, 1)
    }

}
