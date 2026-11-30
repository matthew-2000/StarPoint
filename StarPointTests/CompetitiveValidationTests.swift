import XCTest

/// Independent validation fixtures contain synthetic identities and outcomes only.
final class CompetitiveValidationTests: XCTestCase {
    private let ids = (1...4).map { UUID(uuidString: String(format: "10000000-0000-0000-0000-%012d", $0))! }
    private var players: [Player] { ids.enumerated().map { Player(id: $0.element, firstName: "Synthetic \($0.offset)") } }

    private func match(a: [Int], b: [Int], winner: MatchOutcome, time: Double) -> CompletedMatch {
        let entries = a.map { MatchParticipant(playerID: ids[$0], name: "Synthetic \($0)", team: .teamA) }
            + b.map { MatchParticipant(playerID: ids[$0], name: "Synthetic \($0)", team: .teamB) }
        return CompletedMatch(completedAt: Date(timeIntervalSince1970: time), teamAName: "A", teamBName: "B",
            teamASets: 0, teamBSets: 0, teamAGames: 0, teamBGames: 0, scoringMode: .starPoint,
            participants: entries, outcome: winner, outcomeIsExplicit: true, source: .manual)
    }

    func testHeldOutPredictionsUseTheTrainingPosteriorAndRecoverSpecifiedStrengthOrder() throws {
        // Specified individual latent abilities: [1.5, 0.5, -0.5, -1.5].
        // With pair-average Bradley–Terry contrasts, these three configurations have
        // true win probabilities logistic(2), logistic(1), logistic(0).
        // Stratified quantile outcomes avoid a flaky Monte Carlo threshold. This is
        // a recovery / leakage check, not an empirical calibration certificate.
        let configurations = [([0, 1], [2, 3], 2.0), ([0, 2], [1, 3], 1.0), ([0, 3], [1, 2], 0.0)]
        var training: [CompletedMatch] = []
        for (a, b, eta) in configurations {
            let probability = 1 / (1 + exp(-eta))
            for index in 0..<24 {
                let winner: MatchOutcome = (Double(index) + 0.5) / 24 < probability ? .teamA : .teamB
                training.append(match(a: a, b: b, winner: winner, time: 1))
            }
        }
        let fit = CompetitiveEngine.analyze(players: players, matches: training)
        let predictions = try configurations.map { a, b, _ in
            try XCTUnwrap(fit.predict(teamA: a.map { ids[$0] }, teamB: b.map { ids[$0] }))
        }
        XCTAssertGreaterThan(predictions[0].probability, predictions[1].probability)
        XCTAssertGreaterThan(predictions[1].probability, predictions[2].probability)
        XCTAssertEqual(predictions[2].probability, 0.5, accuracy: 1e-8)
        XCTAssertGreaterThan(fit.player(ids[0])!.rating, fit.player(ids[1])!.rating)
        XCTAssertGreaterThan(fit.player(ids[1])!.rating, fit.player(ids[2])!.rating)
        XCTAssertGreaterThan(fit.player(ids[2])!.rating, fit.player(ids[3])!.rating)
        for (index, configuration) in configurations.enumerated() {
            let truth = 1 / (1 + exp(-configuration.2))
            XCTAssertLessThan(predictions[index].lower, truth)
            XCTAssertGreaterThan(predictions[index].upper, truth)
        }

        // All held-out records share a timestamp: no held-out outcome may train
        // another. Deliberately contrary outcomes expose accidental future leakage.
        let heldOut = configurations.enumerated().map { index, configuration in
            match(a: configuration.0, b: configuration.1, winner: index == 1 ? .teamA : .teamB, time: 2)
        }
        let full = CompetitiveEngine.analyze(players: players, matches: training + heldOut)
        var expectedSquaredError = Double(training.count) * 0.25
        var expectedLogLoss = Double(training.count) * log(2)
        for index in heldOut.indices {
            let y = heldOut[index].outcome == .teamA ? 1.0 : 0.0
            let p = predictions[index].probability
            expectedSquaredError += (p - y) * (p - y)
            expectedLogLoss -= y * log(p) + (1 - y) * log(1 - p)
        }
        let count = Double(training.count + heldOut.count)
        XCTAssertEqual(try XCTUnwrap(full.validation.brierScore), expectedSquaredError / count, accuracy: 1e-10)
        XCTAssertEqual(try XCTUnwrap(full.validation.logLoss), expectedLogLoss / count, accuracy: 1e-10)
        XCTAssertEqual(full.validation.matches, Int(count))
    }

    func testPortableHistoryRestoresUnreferencedAndArchivedPlayerIdentities() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("PortableRoster-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory) }
        var archived = players[0]
        archived.isArchived = true
        archived.isOwner = true
        let roster = [archived, players[1]]
        for format in [HistoryImportFormat.json, .csv] {
            let store = LocalMatchStore(directoryURL: directory.appendingPathComponent(format == .json ? "json" : "csv"), legacyDefaults: nil)
            let file = try HistoricalImport.export(players: roster, matches: [], format: format)
            let preview = try HistoricalImport.preview(data: file, format: format)
            let batch = try HistoricalImport.resolve(preview, existingPlayers: [])
            _ = try store.importHistory(batch)
            XCTAssertEqual(store.loadPlayers(), roster, "Roster-only and archived identities must survive a portable history import.")
        }
    }

    func testReportedNonstandardSetsRetainTotalsWithoutInventingScoringOrTieBreaks() {
        var record = match(a: [0, 1], b: [2, 3], winner: .teamA, time: 1)
        record.source = .imported
        record.granularity = .sets
        record.sets = [SetResult(teamAGames: 4, teamBGames: 2), SetResult(teamAGames: 7, teamBGames: 6)]
        record.teamASets = 2
        record.importMetadata = MatchImportMetadata(source: "synthetic_source", importKey: "synthetic_key",
            fingerprint: "synthetic_fingerprint", rawRecordJSON: "{}", yearAssumed: true, yearConfirmed: false,
            displayedStart: nil, displayedEnd: nil, timezone: "UTC", sourceImages: [], reviewFlags: ["nonstandard_set_result"],
            externalLevels: [:], scoringModeKnown: false, importedAt: Date(), preservesSourceScores: true)
        XCTAssertTrue(record.validationErrors.isEmpty)
        let statistics = StatisticsEngine.summary(playerID: ids[0], matches: [record])
        XCTAssertEqual(statistics.setsWon, 2)
        XCTAssertEqual(statistics.gamesWon, 11)
        XCTAssertEqual(statistics.gamesLost, 8)
        XCTAssertEqual(statistics.firstSetsWon, 1)
        XCTAssertEqual(statistics.tieBreaksPlayed, 0, "A 7–6 source row alone does not establish unknown match rules.")
        XCTAssertEqual(statistics.straightSetWins, 0, "No standard best-of format was recorded.")
        XCTAssertEqual(statistics.durationMatchCount, 0)
        XCTAssertEqual(statistics.pointMatchCount, 0)
        let filtered = StatisticsEngine.summary(playerID: ids[0], matches: [record], filter: StatisticsFilter(scoringMode: .starPoint))
        XCTAssertEqual(filtered.played, 0, "Compatibility defaults must not claim an actual scoring mode.")
    }

    func testLegacySummaryImportDoesNotCollapseDistinctHistoricalSnapshots() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("LegacySummaryImport-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = CompletedMatch(completedAt: Date(timeIntervalSince1970: 0), teamAName: "Historical A", teamBName: "Historical B",
            teamASets: 2, teamBSets: 1, teamAGames: 0, teamBGames: 0, scoringMode: .starPoint)
        let second = CompletedMatch(completedAt: Date(timeIntervalSince1970: 0), teamAName: "Historical C", teamBName: "Historical D",
            teamASets: 1, teamBSets: 2, teamAGames: 0, teamBGames: 0, scoringMode: .starPoint)
        let file = try HistoricalImport.export(players: [], matches: [first, second])
        let preview = try HistoricalImport.preview(data: file)
        let batch = try HistoricalImport.resolve(preview, existingPlayers: [])
        let store = LocalMatchStore(directoryURL: directory, legacyDefaults: nil)
        XCTAssertEqual(try store.importHistory(batch).inserted, 2)
        XCTAssertEqual(Set(store.loadCompletedMatches().map(\.id)), Set([first.id, second.id]))
        XCTAssertTrue(store.loadPlayers().isEmpty, "Missing identities remain missing.")
    }

}
