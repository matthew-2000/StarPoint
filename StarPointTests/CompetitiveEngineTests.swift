import XCTest

final class CompetitiveEngineTests: XCTestCase {
    private let ids = (1...6).map { UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", $0))! }
    private var players: [Player] { ids.map { Player(id: $0, firstName: "Player") } }

    private func record(a: [Int] = [0, 1], b: [Int] = [2, 3], winner: MatchOutcome = .teamA, time: Double = 1000) -> CompletedMatch {
        CompletedMatch(completedAt: Date(timeIntervalSince1970: time), teamAName: "A", teamBName: "B", teamASets: 0, teamBSets: 0,
            teamAGames: 0, teamBGames: 0, scoringMode: .starPoint,
            participants: a.map { MatchParticipant(playerID: ids[$0], name: "Player", team: .teamA) }
                + b.map { MatchParticipant(playerID: ids[$0], name: "Player", team: .teamB) },
            outcome: winner, outcomeIsExplicit: true, source: .manual)
    }

    func testPriorIsCenteredSymmetricAndHonestAboutNoEvidence() {
        let report = CompetitiveEngine.analyze(players: players, matches: [])
        XCTAssertEqual(report.players.count, 6)
        for player in report.players {
            XCTAssertEqual(player.rating, 1500, accuracy: 1e-10)
            XCTAssertGreaterThan(player.upper - player.lower, 600)
            XCTAssertTrue(player.provisional)
            XCTAssertEqual(player.matches, 0)
        }
        let prediction = report.predict(teamA: Array(ids[0...1]), teamB: Array(ids[2...3]))!
        XCTAssertEqual(prediction.probability, 0.5, accuracy: 1e-10)
        XCTAssertLessThan(prediction.lower, 0.15)
        XCTAssertGreaterThan(prediction.upper, 0.85)
        XCTAssertNil(report.validation.brierScore)
    }

    func testTeamAndPartnerPermutationInvariance() {
        let records = (0..<12).map { record(winner: $0 < 8 ? .teamA : .teamB, time: Double($0)) }
        let report = CompetitiveEngine.analyze(players: players, matches: records)
        let reversed = records.map { match -> CompletedMatch in
            var result = match
            for index in result.participants.indices { result.participants[index].team = result.participants[index].team == .teamA ? .teamB : .teamA }
            result.outcome = result.outcome == .teamA ? .teamB : .teamA
            result.participants.reverse()
            return result
        }
        let other = CompetitiveEngine.analyze(players: players.reversed(), matches: reversed.reversed())
        for id in ids { XCTAssertEqual(report.player(id)!.rating, other.player(id)!.rating, accuracy: 1e-8) }
        let forward = report.predict(teamA: [ids[0], ids[1]], teamB: [ids[2], ids[3]])!
        let reverse = report.predict(teamA: [ids[3], ids[2]], teamB: [ids[1], ids[0]])!
        XCTAssertEqual(forward.probability + reverse.probability, 1, accuracy: 1e-10)
        XCTAssertEqual(forward.lower + reverse.upper, 1, accuracy: 1e-10)
    }

    func testEvidenceMovesStrengthAndNarrowsPredictionWithoutSeparatingPermanentPartners() {
        let report = CompetitiveEngine.analyze(players: players, matches: (0..<30).map { record(winner: $0 < 25 ? .teamA : .teamB, time: Double($0)) })
        let prediction = report.predict(teamA: [ids[0], ids[1]], teamB: [ids[2], ids[3]])!
        XCTAssertGreaterThan(prediction.probability, 0.7)
        XCTAssertLessThan(prediction.upper - prediction.lower, 0.6)
        XCTAssertEqual(report.player(ids[0])!.rating, report.player(ids[1])!.rating, accuracy: 1e-10)
        // Permanently paired players cannot be individually distinguished by result evidence.
        XCTAssertGreaterThan(report.player(ids[0])!.upper - report.player(ids[0])!.lower, 450)
        XCTAssertFalse(report.pairs.first!.chemistryIdentified)
    }

    func testPosteriorPredictiveIsMoreCautiousThanPlugInProbability() {
        let report = CompetitiveEngine.analyze(players: players, matches: [record()])
        let pair = report.pairs.first { Set($0.playerIDs) == Set(ids[0...1]) }!
        let opponent = report.pairs.first { Set($0.playerIDs) == Set(ids[2...3]) }!
        let eta = (pair.rating - opponent.rating) / CompetitiveEngine.ratingScale
        let plugIn = 1 / (1 + exp(-eta))
        let probability = report.predict(teamA: Array(ids[0...1]), teamB: Array(ids[2...3]))!.probability
        XCTAssertGreaterThan(probability, 0.5)
        XCTAssertLessThan(probability, plugIn)
        // Independent 1D numerical integration of the exact one-win posterior:
        // contrast prior N(0, 1 + 2*0.35²), E[p | win] = 2*E_prior[p²].
        // The Laplace approximation should stay close without claiming exactness.
        XCTAssertEqual(probability, 0.6011481598350811, accuracy: 0.01)
        XCTAssertLessThan(pair.chemistryLower, 0)
        XCTAssertGreaterThan(pair.chemistryUpper, 0)
    }

    func testOnlyCompleteDecisiveIdentifiedDoublesEnterLikelihood() {
        let valid = record()
        var guest = record(); guest.participants[0].playerID = nil
        var repeated = record(); repeated.participants[0].playerID = repeated.participants[1].playerID
        var planned = record(winner: .unknown); planned.status = .planned
        var interrupted = record(winner: .unknown); interrupted.status = .interrupted
        let report = CompetitiveEngine.analyze(players: players, matches: [valid, guest, repeated, planned, interrupted, record(winner: .draw), record(winner: .unknown)])
        XCTAssertEqual(report.eligibleMatches, 1)
        XCTAssertEqual(report.eligibleMatchIDs, [valid.id], "Source navigation must use exactly the model evidence")
        XCTAssertEqual(report.excludedMatches, 6)
        XCTAssertEqual(report.player(ids[0])!.matches, 1)
    }

    func testEvidenceLinksResolveCorrectionBeforeEligibility() {
        let original = record()
        var corrected = original
        corrected.status = .cancelled
        corrected.outcome = .unknown
        corrected.updatedAt = original.updatedAt.addingTimeInterval(1)
        let report = CompetitiveEngine.analyze(players: players, matches: [corrected, original])
        XCTAssertTrue(report.eligibleMatchIDs.isEmpty)
        XCTAssertEqual(report.eligibleMatches, 0)
        XCTAssertEqual(report.excludedMatches, 1)
    }

    func testScoresNeverDoubleCountMatchEvidence() {
        let original = record()
        var detailed = original
        detailed.sets = [SetResult(teamAGames: 6, teamBGames: 0), SetResult(teamAGames: 6, teamBGames: 1)]
        detailed.teamASets = 2
        detailed.granularity = .sets
        let simple = CompetitiveEngine.analyze(players: players, matches: [original])
        let scored = CompetitiveEngine.analyze(players: players, matches: [detailed])
        XCTAssertEqual(simple.player(ids[0])!.rating, scored.player(ids[0])!.rating, accuracy: 1e-10)
        XCTAssertEqual(simple.player(ids[0])!.upper, scored.player(ids[0])!.upper, accuracy: 1e-10)
    }

    func testDuplicateDeliveryAndCorrectionRecalculateRatherThanAccumulate() {
        var original = record()
        original.updatedAt = Date(timeIntervalSince1970: 1)
        let duplicated = CompetitiveEngine.analyze(players: players, matches: [original, original])
        XCTAssertEqual(duplicated.eligibleMatches, 1)
        var correction = original
        correction.updatedAt = Date(timeIntervalSince1970: 2)
        correction.outcome = .teamB
        let revised = CompetitiveEngine.analyze(players: players, matches: [original, correction])
        XCTAssertLessThan(revised.player(ids[0])!.rating, 1500)
        let deleted = CompetitiveEngine.analyze(players: players, matches: [])
        XCTAssertEqual(deleted.player(ids[0])!.rating, 1500)
    }

    func testThreeBalancedConfigurationsAreUniqueAndDeterministic() {
        let report = CompetitiveEngine.analyze(players: players, matches: [record()])
        let balanced = report.balance(players: Array(ids[0...3]))
        XCTAssertEqual(balanced.count, 3)
        XCTAssertEqual(Set(balanced.map(\.id)).count, 3)
        XCTAssertEqual(balanced.map(\.id), report.balance(players: Array(ids[0...3]).reversed()).map(\.id))
        XCTAssertLessThanOrEqual(abs(balanced[0].prediction.probability - 0.5), abs(balanced[2].prediction.probability - 0.5))
        XCTAssertTrue(report.balance(players: [ids[0], ids[0], ids[1], ids[2]]).isEmpty)
        XCTAssertNil(report.predict(teamA: [ids[0]], teamB: [ids[1], ids[2]]))
    }

    func testTimelineAndPrequentialScoresCannotReadFutureResults() {
        let prefix = [record(time: 1), record(winner: .teamB, time: 2)]
        let before = CompetitiveEngine.analyze(players: players, matches: prefix)
        let after = CompetitiveEngine.analyze(players: players, matches: prefix + [record(time: 3)])
        let old = before.player(ids[0])!.history
        let new = after.player(ids[0])!.history
        XCTAssertEqual(old.count, 2)
        XCTAssertEqual(new.count, 3)
        for index in old.indices {
            XCTAssertEqual(old[index].rating, new[index].rating, accuracy: 1e-10)
            XCTAssertEqual(old[index].upper, new[index].upper, accuracy: 1e-10)
        }
        let first = CompetitiveEngine.analyze(players: players, matches: [prefix[0]])
        XCTAssertEqual(first.validation.brierScore!, 0.25, accuracy: 1e-10)
        XCTAssertEqual(first.validation.logLoss!, log(2), accuracy: 1e-10)
    }

    func testSimultaneousMatchesAreHeldOutTogether() {
        let report = CompetitiveEngine.analyze(players: players, matches: [record(time: 1), record(time: 1)])
        XCTAssertEqual(report.validation.matches, 2)
        XCTAssertEqual(report.validation.brierScore!, 0.25, accuracy: 1e-10)
        XCTAssertEqual(report.player(ids[0])!.history.count, 1)
    }

    func testUnconfirmedChronologyContributesOnlyToCurrentStationaryEstimate() {
        var match = record()
        match.importMetadata = MatchImportMetadata(source: "synthetic", importKey: "one", fingerprint: "one", rawRecordJSON: "{}",
            yearAssumed: true, yearConfirmed: false, displayedStart: nil, displayedEnd: nil, timezone: nil,
            sourceImages: [], reviewFlags: [], externalLevels: [:], scoringModeKnown: false, importedAt: Date())
        let report = CompetitiveEngine.analyze(players: players, matches: [match])
        XCTAssertEqual(report.eligibleMatches, 1)
        XCTAssertGreaterThan(report.player(ids[0])!.rating, 1500)
        XCTAssertTrue(report.player(ids[0])!.history.isEmpty)
        XCTAssertEqual(report.validation.matches, 0)
        XCTAssertEqual(report.validation.chronologyExcluded, 1)
        match.importMetadata?.yearConfirmed = true
        match.importMetadata?.reviewFlags = ["overlapping_displayed_time"]
        XCTAssertFalse(CompetitiveEngine.chronologyIsConfirmed(match))
        match.importMetadata?.reviewFlags.append("overlap_reviewed")
        XCTAssertTrue(CompetitiveEngine.chronologyIsConfirmed(match))
        let confirmed = CompetitiveEngine.analyze(players: players, matches: [match])
        XCTAssertEqual(confirmed.validation.matches, 1)
    }

    func testSyntheticBalancedOppositionRecoversDirectionAndKeepsSparsePlayersUncertain() {
        var records: [CompletedMatch] = []
        // Every pairing occurs against several different opponents. Results are generated
        // from a specified probability table, independent of the engine's fitting routine.
        for iteration in 0..<12 {
            for partner in 1...3 {
                let opponents = (1...3).filter { $0 != partner }
                records.append(record(a: [0, partner], b: opponents, winner: iteration < 10 ? .teamA : .teamB, time: 1))
            }
        }
        let report = CompetitiveEngine.analyze(players: players, matches: records)
        XCTAssertGreaterThan(report.player(ids[0])!.rating, report.player(ids[1])!.rating)
        XCTAssertGreaterThan(report.player(ids[0])!.rating, report.player(ids[2])!.rating)
        XCTAssertGreaterThan(report.player(ids[0])!.rating, report.player(ids[3])!.rating)
        XCTAssertEqual(report.player(ids[4])!.rating, 1500)
        XCTAssertGreaterThan(report.player(ids[4])!.upper - report.player(ids[4])!.lower,
            report.player(ids[0])!.upper - report.player(ids[0])!.lower)
        for pair in report.pairs { XCTAssertTrue(pair.lower.isFinite && pair.upper.isFinite) }
    }

    func testImportedBookingAnchorsNeverProvideSameDayFutureKnowledge() {
        var first = record(time: 36000)
        first.importMetadata = MatchImportMetadata(source: "synthetic", importKey: "one", fingerprint: "one", rawRecordJSON: "{}",
            yearAssumed: true, yearConfirmed: true, displayedStart: "10:00", displayedEnd: "11:30", timezone: "UTC",
            sourceImages: [], reviewFlags: [], externalLevels: [:], scoringModeKnown: false, importedAt: Date())
        var second = record(time: 40000)
        second.importMetadata = first.importMetadata
        let report = CompetitiveEngine.analyze(players: players, matches: [first, second])
        XCTAssertEqual(report.validation.matches, 2)
        XCTAssertEqual(report.validation.brierScore!, 0.25, accuracy: 1e-10)
        XCTAssertEqual(report.player(ids[0])!.history.count, 1)
        XCTAssertGreaterThan(report.player(ids[0])!.history[0].date, second.completedAt)
    }

    func testPredictiveValidationBeatsChanceOnSpecifiedSyntheticSignal() {
        // Controlled synthetic stream with an 80% winning pair. Scores are evaluated
        // before every update; the stream's outcomes never train their own forecasts.
        let records = (0..<60).map { index in
            record(winner: index.isMultiple(of: 5) ? .teamB : .teamA, time: Double(index + 1))
        }
        let report = CompetitiveEngine.analyze(players: players, matches: records)
        XCTAssertEqual(report.validation.matches, 60)
        XCTAssertLessThan(report.validation.brierScore!, report.validation.baselineBrier!)
        XCTAssertLessThan(report.validation.logLoss!, report.validation.baselineLogLoss!)
        let prediction = report.predict(teamA: Array(ids[0...1]), teamB: Array(ids[2...3]))!
        XCTAssertLessThan(prediction.lower, 0.8)
        XCTAssertGreaterThan(prediction.upper, 0.8)
        XCTAssertEqual(prediction.probability, 0.8, accuracy: 0.06)
    }

    func testKnownStartExcludesResultsThatFinishedDuringThePredictedMatch() {
        let early = record(time: 10)
        var later = record(time: 20)
        later.startedAt = Date(timeIntervalSince1970: 5)
        let report = CompetitiveEngine.analyze(players: players, matches: [early, later])
        XCTAssertEqual(report.validation.brierScore!, 0.25, accuracy: 1e-10)
    }
}
