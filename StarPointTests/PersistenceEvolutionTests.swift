import XCTest

final class PersistenceEvolutionTests: XCTestCase {
    private var directories: [URL] = []
    override func tearDown() {
        directories.forEach { try? FileManager.default.removeItem(at: $0) }
        directories = []
        super.tearDown()
    }
    private func store() -> LocalMatchStore {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("StarPointEvolution-\(UUID())")
        directories.append(directory)
        return LocalMatchStore(directoryURL: directory, legacyDefaults: nil)
    }
    private func match() -> CompletedMatch {
        CompletedMatch(teamAName: "A", teamBName: "B", teamASets: 2, teamBSets: 0, teamAGames: 0, teamBGames: 0, scoringMode: .starPoint)
    }

    func testCorruptHistoryIsPreservedBeforeNewHistoryCanBeSaved() throws {
        let storage = store()
        try FileManager.default.createDirectory(at: storage.directoryURL, withIntermediateDirectories: true)
        let original = Data("{truncated-real-history".utf8)
        try original.write(to: storage.directoryURL.appendingPathComponent("completedMatches.json"))
        XCTAssertEqual(storage.loadCompletedMatches(), [])
        XCTAssertNotNil(storage.lastError)
        let recovery = try FileManager.default.contentsOfDirectory(at: storage.directoryURL.appendingPathComponent("Recovery"), includingPropertiesForKeys: nil)
        XCTAssertEqual(recovery.count, 1)
        XCTAssertEqual(try Data(contentsOf: recovery[0]), original)
        let next = match()
        XCTAssertTrue(storage.persistCompletedMatch(next))
        XCTAssertEqual(storage.loadCompletedMatches(), [next])
    }

    func testLegacyJSONMigratesWithoutInventingPlayerProfiles() throws {
        let storage = store()
        try FileManager.default.createDirectory(at: storage.directoryURL, withIntermediateDirectories: true)
        let original = Data("[{\"id\":\"00000000-0000-0000-0000-000000000099\",\"completedAt\":0,\"teamAName\":\"Alice / Bob\",\"teamBName\":\"Unknown\",\"teamASets\":1,\"teamBSets\":0,\"teamAGames\":6,\"teamBGames\":4,\"scoringMode\":\"advantage\"}]".utf8)
        try original.write(to: storage.directoryURL.appendingPathComponent("completedMatches.json"))
        XCTAssertEqual(storage.loadCompletedMatches().count, 1)
        XCTAssertEqual(storage.loadCompletedMatches().first?.teamAName, "Alice / Bob")
        XCTAssertTrue(storage.loadPlayers().isEmpty)
        XCTAssertTrue(storage.loadCompletedMatches().first?.participants.compactMap(\.playerID).isEmpty == true)
    }

    func testDuplicateNamesAreSeparatePlayersAndOnlyOneOwnerIsAllowed() {
        let storage = store()
        let first = Player(firstName: "Alex", isOwner: true)
        let second = Player(firstName: "Alex")
        XCTAssertTrue(storage.savePlayers([first, second]))
        XCTAssertEqual(storage.loadPlayers().count, 2)
        var otherOwner = second
        otherOwner.isOwner = true
        XCTAssertFalse(storage.savePlayers([first, otherOwner]))
        XCTAssertEqual(storage.loadPlayers(), [first, second])
    }

    func testArchivedPlayerRemainsReferencedByHistoricalSnapshot() {
        let storage = store()
        var player = Player(firstName: "Alice")
        var record = match()
        record.participants = [MatchParticipant(playerID: player.id, name: "Alice", team: .teamA)]
        XCTAssertTrue(storage.savePlayers([player]))
        XCTAssertTrue(storage.upsertCompletedMatch(record))
        player.firstName = "New name"
        player.isArchived = true
        XCTAssertTrue(storage.savePlayers([player]))
        XCTAssertEqual(storage.loadCompletedMatches().first?.participants.first?.name, "Alice")
        XCTAssertEqual(storage.loadCompletedMatches().first?.participants.first?.playerID, player.id)
    }

    func testDeletedMatchCannotBeResurrectedByLateTransferOrExplicitUpsert() {
        let storage = store()
        let record = match()
        XCTAssertTrue(storage.upsertCompletedMatch(record))
        XCTAssertTrue(storage.deleteCompletedMatch(id: record.id))
        let reloaded = LocalMatchStore(directoryURL: storage.directoryURL, legacyDefaults: nil)
        XCTAssertTrue(reloaded.persistCompletedMatch(record)) // durable tombstone is a valid receipt
        XCTAssertFalse(reloaded.upsertCompletedMatch(record))
        XCTAssertTrue(reloaded.loadCompletedMatches().isEmpty)
    }

    func testClearHistoryAlsoRetainsDeletionTombstones() {
        let storage = store()
        let record = match()
        storage.saveCompletedMatch(record)
        storage.clearCompletedMatches()
        XCTAssertTrue(storage.persistCompletedMatch(record))
        XCTAssertTrue(storage.loadCompletedMatches().isEmpty)
    }

    func testStaleWatchRetransmissionCannotOverwriteEditedResult() {
        let storage = store()
        let original = match()
        XCTAssertTrue(storage.persistCompletedMatch(original))
        var correction = original
        correction.notes = "Corrected on iPhone"
        correction.teamASets = 1
        XCTAssertTrue(storage.upsertCompletedMatch(correction))
        XCTAssertTrue(storage.persistCompletedMatch(original))
        XCTAssertEqual(storage.loadCompletedMatches(), [correction])
    }

    func testBackupRoundTripIncludesPlayersHistorySettingsAndActiveScore() throws {
        let source = store()
        let player = Player(firstName: "Alice", isOwner: true)
        XCTAssertTrue(source.savePlayers([player]))
        var active = Match.new()
        ScoreEngine.addPoint(to: .teamB, in: &active)
        XCTAssertTrue(source.persistActiveMatch(active))
        let record = match()
        XCTAssertTrue(source.upsertCompletedMatch(record))
        source.saveMatchSettings(MatchSettings(scoringMode: .goldenPoint))
        let destination = store()
        try destination.importBackup(source.exportBackup())
        XCTAssertEqual(destination.loadPlayers(), [player])
        XCTAssertEqual(destination.loadCompletedMatches(), [record])
        XCTAssertEqual(destination.loadActiveMatch(), active)
        XCTAssertEqual(destination.loadMatchSettings().scoringMode, .goldenPoint)
    }

    func testExplicitBackupRestoreCanRecoverADeletedMatch() throws {
        let storage = store()
        let record = match()
        XCTAssertTrue(storage.upsertCompletedMatch(record))
        let backup = try storage.exportBackup()
        storage.clearCompletedMatches()
        XCTAssertTrue(storage.loadCompletedMatches().isEmpty)
        try storage.importBackup(backup)
        XCTAssertEqual(storage.loadCompletedMatches(), [record])
    }

    func testInvalidBackupDoesNotMutateExistingData() throws {
        let storage = store()
        let record = match()
        storage.saveCompletedMatch(record)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: storage.exportBackup()) as? [String: Any])
        object["schemaVersion"] = 999
        let invalid = try JSONSerialization.data(withJSONObject: object)
        XCTAssertThrowsError(try storage.importBackup(invalid))
        XCTAssertEqual(storage.loadCompletedMatches(), [record])
    }

    func testFailedSaveDoesNotRemoveLegacyData() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("StarPointBlocked-\(UUID())")
        directories.append(directory)
        try Data("a file, not a directory".utf8).write(to: directory)
        let suite = "StarPointBlocked.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let active = Match.new()
        let data = try JSONEncoder().encode(active)
        defaults.set(data, forKey: "activeMatch")
        let storage = LocalMatchStore(directoryURL: directory, legacyDefaults: defaults)
        XCTAssertFalse(storage.persistActiveMatch(active))
        XCTAssertEqual(defaults.data(forKey: "activeMatch"), data)
        XCTAssertNotNil(storage.lastError)
    }

    func testDeletingPreparedMatchAlsoClearsItsTransferConfiguration() {
        let storage = store()
        var record = match()
        record.status = .planned
        XCTAssertTrue(storage.upsertCompletedMatch(record))
        XCTAssertTrue(storage.saveConfiguredMatch(record))
        XCTAssertTrue(storage.deleteCompletedMatch(id: record.id))
        XCTAssertNil(storage.loadConfiguredMatch())
    }

    func testCancellingPreparedMatchRevokesItsWatchConfiguration() {
        let storage = store()
        var planned = match()
        planned.status = .planned
        XCTAssertTrue(storage.upsertCompletedMatch(planned))
        XCTAssertTrue(storage.saveConfiguredMatch(planned))
        planned.status = .cancelled
        XCTAssertTrue(storage.upsertCompletedMatch(planned))
        XCTAssertNil(storage.loadConfiguredMatch())
        XCTAssertEqual(storage.loadCompletedMatches().first?.status, .cancelled)
        // An intentional new planning action may reuse a cancelled setup that was never played.
        planned.status = .planned
        XCTAssertTrue(storage.upsertCompletedMatch(planned))
        XCTAssertTrue(storage.saveConfiguredMatch(planned))
        XCTAssertEqual(storage.loadConfiguredMatch()?.id, planned.id)
    }

    func testNewerSchemaCannotBeOverwrittenOrExportedAsEmptyData() throws {
        let storage = store()
        try FileManager.default.createDirectory(at: storage.directoryURL, withIntermediateDirectories: true)
        let original = Data("{\"schemaVersion\":999,\"value\":[]}".utf8)
        let file = storage.directoryURL.appendingPathComponent("players.json")
        try original.write(to: file)
        XCTAssertFalse(storage.savePlayers([Player(firstName: "Alice")]))
        XCTAssertTrue(storage.loadPlayers().isEmpty)
        XCTAssertThrowsError(try storage.exportBackup())
        XCTAssertEqual(try Data(contentsOf: file), original)
    }

    func testBackupRejectsInvalidSettingsBeforeWritingAnyRecords() throws {
        let storage = store()
        let record = match()
        XCTAssertTrue(storage.upsertCompletedMatch(record))
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: storage.exportBackup()) as? [String: Any])
        var settings = try XCTUnwrap(object["settings"] as? [String: Any])
        var rules = try XCTUnwrap(settings["rules"] as? [String: Any])
        rules["setsToWin"] = 0
        settings["rules"] = rules
        object["settings"] = settings
        XCTAssertThrowsError(try storage.importBackup(JSONSerialization.data(withJSONObject: object)))
        XCTAssertEqual(storage.loadCompletedMatches(), [record])
        XCTAssertEqual(storage.loadMatchSettings().rules, .standard)
    }

    func testConfiguredMatchIsNotRecreatedAfterItHasBeenConsumed() {
        let storage = store()
        var record = match()
        record.status = .planned
        XCTAssertTrue(storage.saveConfiguredMatch(record))
        storage.clearConfiguredMatch()
        let reopened = LocalMatchStore(directoryURL: storage.directoryURL, legacyDefaults: nil)
        XCTAssertTrue(reopened.saveConfiguredMatch(record))
        XCTAssertNil(reopened.loadConfiguredMatch())
    }
}
