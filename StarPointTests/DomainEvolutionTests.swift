import XCTest

final class DomainEvolutionTests: XCTestCase {
    func testTieBreakRequiresTwoPointLeadAndCapturesSet() {
        var match = Match.new()
        for _ in 0..<6 { winGames(1, for: .teamA, in: &match); winGames(1, for: .teamB, in: &match) }
        XCTAssertTrue(ScoreEngine.isTieBreak(in: match))
        for _ in 0..<6 { ScoreEngine.addPoint(to: .teamA, in: &match); ScoreEngine.addPoint(to: .teamB, in: &match) }
        ScoreEngine.addPoint(to: .teamA, in: &match)
        XCTAssertEqual(match.teamA.sets, 0)
        ScoreEngine.addPoint(to: .teamA, in: &match)
        XCTAssertEqual(match.teamA.sets, 1)
        XCTAssertEqual(match.setResults.first?.teamAGames, 7)
        XCTAssertEqual(match.setResults.first?.teamBGames, 6)
        XCTAssertEqual(match.setResults.first?.teamATieBreakPoints, 8)
        XCTAssertEqual(match.setResults.first?.teamBTieBreakPoints, 6)
        XCTAssertEqual(match.teamA.points, 0)
        ScoreEngine.undoLastPoint(in: &match)
        XCTAssertTrue(ScoreEngine.isTieBreak(in: match))
        XCTAssertEqual(match.teamA.points, 7)
        XCTAssertTrue(match.setResults.isEmpty)
    }

    func testMatchCompletesAtConfiguredWinAndFinalPointCanBeUndone() {
        var match = Match.new(rules: MatchRules(gamesPerSet: 4, setsToWin: 1, tieBreakAt: 4))
        winGames(4, for: .teamB, in: &match)
        XCTAssertEqual(match.status, .complete)
        let completed = CompletedMatch(match: match)
        XCTAssertEqual(completed.outcome, .teamB)
        XCTAssertEqual(completed.status, .complete)
        XCTAssertTrue(completed.validationErrors.isEmpty)
        let saved = match
        ScoreEngine.addPoint(to: .teamA, in: &match)
        XCTAssertEqual(saved, match)
        ScoreEngine.undoLastPoint(in: &match)
        XCTAssertEqual(match.status, .active)
        XCTAssertEqual(match.teamB.points, 3)
        XCTAssertEqual(match.teamB.games, 3)
        XCTAssertEqual(match.teamB.sets, 0)
    }

    func testReplayAndCodableRoundTripReconstructScoreAndSnapshots() throws {
        var match = Match.new(scoringMode: .advantage)
        for _ in 0..<6 { winGames(1, for: .teamA, in: &match); winGames(1, for: .teamB, in: &match) }
        for _ in 0..<7 { ScoreEngine.addPoint(to: .teamB, in: &match) }
        winGames(2, for: .teamA, in: &match)
        XCTAssertEqual(ScoreEngine.replay(match), match)
        let restored = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match))
        XCTAssertEqual(restored, match)
        XCTAssertEqual(restored.events.map(\.sequence), Array(1...restored.events.count))
        var stale = match
        stale.teamA = TeamScore(points: 99, games: 99, sets: 99)
        let repaired = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(stale))
        XCTAssertEqual(repaired, match)
    }

    func testEventAuthoritativeEmptyHistoryRejectsPhantomScores() throws {
        var inconsistent = Match.new()
        inconsistent.teamA.points = 2
        XCTAssertThrowsError(try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(inconsistent)))
        inconsistent.teamA = TeamScore()
        inconsistent.history = [MatchSnapshot(teamA: TeamScore(), teamB: TeamScore(), status: .active)]
        XCTAssertThrowsError(try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(inconsistent)))
        inconsistent.history = []
        inconsistent.setResults = [SetResult(teamAGames: 6, teamBGames: 2)]
        XCTAssertThrowsError(try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(inconsistent)))
        let empty = Match.new()
        XCTAssertEqual(try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(empty)), empty)
        var completedPlaceholder = empty
        completedPlaceholder.status = .complete
        XCTAssertEqual(try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(completedPlaceholder)).status, .complete)
    }

    func testEarlyEndIsInterruptedWithoutInventedWinner() {
        var match = Match.new()
        winGames(3, for: .teamA, in: &match)
        let result = CompletedMatch(match: match)
        XCTAssertEqual(result.status, .interrupted)
        XCTAssertEqual(result.outcome, .unknown)
        XCTAssertEqual(result.events.count, 12)
        XCTAssertTrue(result.validationErrors.isEmpty)
    }

    func testLegacyScoreHasNoInventedPointHistory() throws {
        let json = """
        {"teamAName":"A","teamBName":"B","teamA":{"points":3,"games":2,"sets":0},"teamB":{"points":1,"games":1,"sets":0},"status":"active","history":[]}
        """
        var match = try JSONDecoder().decode(Match.self, from: Data(json.utf8))
        XCTAssertFalse(match.eventHistoryComplete)
        ScoreEngine.addPoint(to: .teamA, in: &match)
        XCTAssertEqual(match.teamA.games, 3)
        let result = CompletedMatch(match: match)
        XCTAssertEqual(result.granularity, .outcome)
        XCTAssertEqual(result.events.count, 1)
    }

    func testCorrectionReplacesPointHistoryAndUpdatesResult() {
        var match = Match.new(rules: MatchRules(setsToWin: 1))
        winGames(6, for: .teamA, in: &match)
        var result = CompletedMatch(match: match)
        result.applyManualResult(sets: [SetResult(teamAGames: 4, teamBGames: 6)], outcome: .teamB, status: .complete, explicitOutcome: false)
        XCTAssertTrue(result.events.isEmpty)
        XCTAssertEqual(result.source, .manual)
        XCTAssertEqual(result.granularity, .sets)
        XCTAssertEqual(result.teamBSets, 1)
        XCTAssertEqual(result.inferredOutcome, .teamB)
        XCTAssertTrue(result.validationErrors.isEmpty)
        result.outcome = .teamA
        XCTAssertFalse(result.validationErrors.isEmpty)
    }

    func testManualValidationRejectsDuplicatePlayersAndInvalidStandardSet() {
        let player = Player(firstName: "Alex")
        var result = CompletedMatch(teamAName: "A", teamBName: "B", teamASets: 0, teamBSets: 0, teamAGames: 0, teamBGames: 0, scoringMode: .starPoint, participants: [
            MatchParticipant(playerID: player.id, name: player.displayName, team: .teamA),
            MatchParticipant(playerID: player.id, name: player.displayName, team: .teamB)
        ], source: .manual)
        result.applyManualResult(sets: [SetResult(teamAGames: 6, teamBGames: 5)], outcome: .teamA, status: .complete, explicitOutcome: false)
        XCTAssertTrue(result.validationErrors.contains("A player cannot appear twice in a match"))
        XCTAssertTrue(result.validationErrors.contains("A completed set has an invalid result"))
    }

    func testParticipantsKeepHistoricalNamesAfterRegistryEdit() {
        var player = Player(firstName: "Alice", isOwner: true)
        let participant = MatchParticipant(playerID: player.id, name: player.displayName, team: .teamA, side: .left)
        player.firstName = "Alicia"
        XCTAssertEqual(participant.name, "Alice")
        XCTAssertEqual(participant.playerID, player.id)
    }

    func testResetKeepsConfiguredIdentityAndParticipants() {
        let participant = MatchParticipant(name: "Guest", team: .teamA)
        var match = Match.new(rules: MatchRules(gamesPerSet: 4), participants: [participant])
        match.venue = "Court 1"
        let id = match.id
        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.reset(&match)
        XCTAssertEqual(match.id, id)
        XCTAssertEqual(match.participants, [participant])
        XCTAssertEqual(match.rules.gamesPerSet, 4)
        XCTAssertEqual(match.venue, "Court 1")
        XCTAssertTrue(match.events.isEmpty)
    }

    func testLongRecordingsReplayExactlyInAllScoringModes() throws {
        for mode in [ScoringMode.starPoint, .advantage, .goldenPoint] {
            var match = Match.new(scoringMode: mode)
            for _ in 0..<5 { winGames(1, for: .teamA, in: &match); winGames(1, for: .teamB, in: &match) }
            winGames(2, for: .teamA, in: &match)
            for _ in 0..<6 { winGames(1, for: .teamA, in: &match); winGames(1, for: .teamB, in: &match) }
            XCTAssertTrue(ScoreEngine.isTieBreak(in: match))
            XCTAssertEqual(ScoreDisplay(match: match).teamA.pointsText, "0")
            for _ in 0..<6 { ScoreEngine.addPoint(to: .teamA, in: &match); ScoreEngine.addPoint(to: .teamB, in: &match) }
            XCTAssertEqual(ScoreDisplay(match: match).teamA.pointsText, "6")
            ScoreEngine.addPoint(to: .teamA, in: &match)
            ScoreEngine.addPoint(to: .teamA, in: &match)
            XCTAssertEqual(match.status, .complete)
            XCTAssertEqual(ScoreEngine.replay(match), match)
            XCTAssertTrue(CompletedMatch(match: match).validationErrors.isEmpty)
            let restored = try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match))
            XCTAssertEqual(restored, match)
        }
    }

    func testPointHistoryValidationRejectsTamperingAndTrailingEvents() throws {
        var match = Match.new(rules: MatchRules(gamesPerSet: 1, setsToWin: 1, tieBreakAt: 1))
        // One-game sets still require two clear games unless tied at the configured tie-break.
        winGames(2, for: .teamA, in: &match)
        XCTAssertEqual(match.status, .complete)
        var result = CompletedMatch(match: match)
        XCTAssertTrue(result.validationErrors.isEmpty)
        result.teamASets = 0
        XCTAssertFalse(result.validationErrors.isEmpty)
        result = CompletedMatch(match: match)
        result.events.append(PointEvent(sequence: result.events.count + 1, team: .teamB))
        XCTAssertFalse(result.validationErrors.isEmpty)
        match.events.append(PointEvent(sequence: match.events.count + 1, team: .teamB))
        XCTAssertThrowsError(try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match)))
    }

    func testPointHistoryValidationRejectsDuplicateAndOutOfOrderEvents() throws {
        var match = Match.new()
        ScoreEngine.addPoint(to: .teamA, in: &match)
        ScoreEngine.addPoint(to: .teamB, in: &match)
        match.events[1].id = match.events[0].id
        XCTAssertThrowsError(try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match)))
        match.events[1].id = UUID()
        match.events[1].sequence = 3
        XCTAssertThrowsError(try JSONDecoder().decode(Match.self, from: JSONEncoder().encode(match)))
    }

    func testFailedPersistenceDoesNotAdvanceScoreOrDiscardMatch() {
        let storage = FailingMatchStorage()
        var session = ActiveMatchSession(storage: storage, settingsStorage: storage)
        session.startFreshMatch()
        let initial = session.match
        storage.failActiveSave = true
        session.addPoint(to: .teamA)
        XCTAssertEqual(session.match, initial)
        XCTAssertNotNil(session.errorMessage)
        storage.failActiveSave = false
        session.addPoint(to: .teamA)
        XCTAssertEqual(session.match?.teamA.points, 1)
        storage.failCompletedSave = true
        XCTAssertNil(session.endMatch())
        XCTAssertNotNil(session.match)
        XCTAssertNotNil(storage.active)
        XCTAssertNotNil(session.errorMessage)
        XCTAssertEqual(storage.clearCount, 0)
    }

    func testFailedActiveCleanupKeepsDurableArchiveAndPreventsFurtherScoring() {
        let storage = FailingMatchStorage()
        var session = ActiveMatchSession(storage: storage, settingsStorage: storage)
        session.startFreshMatch()
        session.addPoint(to: .teamA)
        storage.failClear = true
        let saved = session.endMatch()
        XCTAssertNotNil(saved)
        XCTAssertEqual(storage.completed.count, 1)
        XCTAssertNotNil(session.errorMessage)
        let score = session.match
        session.addPoint(to: .teamB)
        XCTAssertEqual(session.match, score)
        storage.failClear = false
        XCTAssertEqual(session.endMatch(), saved)
        XCTAssertNil(session.match)
        XCTAssertNil(storage.active)
    }

    func testLegacyResultDoesNotInventStartTimeOrDuration() throws {
        let json = """
        {"teamAName":"A","teamBName":"B","teamA":{"points":1,"games":0,"sets":0},"teamB":{"points":0,"games":0,"sets":0},"status":"active","history":[]}
        """
        let match = try JSONDecoder().decode(Match.self, from: Data(json.utf8))
        let completed = CompletedMatch(match: match)
        XCTAssertNil(completed.startedAt)
        XCTAssertNil(completed.duration)
    }

    func testFinishedMatchDurationEndsOnWinningPointNotOnSave() {
        var match = Match.new(teamAName: "A", teamBName: "B")
        match.startedAt = Date(timeIntervalSince1970: 1_000)
        winGames(12, for: .teamA, in: &match)
        XCTAssertEqual(match.status, .complete)
        match.events[match.events.count - 1].timestamp = Date(timeIntervalSince1970: 1_600)
        let completed = CompletedMatch(match: match, completedAt: Date(timeIntervalSince1970: 3_000))
        XCTAssertEqual(completed.duration, 600)
    }

    func testInterruptedMatchDurationRunsUntilSave() {
        var match = Match.new(teamAName: "A", teamBName: "B")
        match.startedAt = Date(timeIntervalSince1970: 1_000)
        ScoreEngine.addPoint(to: .teamA, in: &match)
        let completed = CompletedMatch(match: match, completedAt: Date(timeIntervalSince1970: 3_000))
        XCTAssertEqual(completed.status, .interrupted)
        XCTAssertEqual(completed.duration, 2_000)
    }

    private func winGames(_ count: Int, for team: Team, in match: inout Match) {
        for _ in 0..<count { for _ in 0..<4 { ScoreEngine.addPoint(to: team, in: &match) } }
    }
}

private final class FailingMatchStorage: ActiveMatchStorage, MatchSettingsStorage {
    var active: Match?
    var failActiveSave = false
    var failCompletedSave = false
    var failClear = false
    var completed: [CompletedMatch] = []
    var clearCount = 0
    func loadActiveMatch() -> Match? { active }
    func saveActiveMatch(_ match: Match) { active = match }
    func persistActiveMatch(_ match: Match) -> Bool {
        guard !failActiveSave else { return false }
        active = match
        return true
    }
    func clearActiveMatch() { active = nil; clearCount += 1 }
    func persistClearActiveMatch() -> Bool {
        guard !failClear else { return false }
        clearActiveMatch()
        return true
    }
    func loadCompletedMatches() -> [CompletedMatch] { completed }
    func saveCompletedMatch(_ match: CompletedMatch) { completed.append(match) }
    func persistCompletedMatch(_ match: CompletedMatch) -> Bool {
        guard !failCompletedSave else { return false }
        if !completed.contains(where: { $0.id == match.id }) { completed.append(match) }
        return true
    }
    func clearCompletedMatches() {}
    func loadMatchSettings() -> MatchSettings { .default }
    func saveMatchSettings(_ settings: MatchSettings) {}
}
