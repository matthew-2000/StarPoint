import XCTest

final class HistoricalImportTests: XCTestCase {
    private var directories: [URL] = []
    override func tearDown() {
        directories.forEach { try? FileManager.default.removeItem(at: $0) }; directories = []
        super.tearDown()
    }
    private func store() -> LocalMatchStore {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("HistoryImport-\(UUID())")
        directories.append(url)
        return LocalMatchStore(directoryURL: url, legacyDefaults: nil)
    }
    private func source(extraMatch: Bool = false, unusual: Bool = false) throws -> Data {
        let players: [[String: Any]] = (0..<4).map { ["id": "p\($0)", "name": $0 < 2 ? "Alex Same" : "Player \($0)", "is_owner": $0 == 0] }
        let match: [String: Any] = ["local_import_key": "source-1", "date": "2026-07-01", "year_assumed": true,
            "displayed_start": "20:00", "displayed_end": "21:30", "timezone_assumed": "Europe/Rome",
            "team_a": [["player_id": "p0", "displayed_level": 1.2], ["player_id": "p1"]],
            "team_b": [["player_id": "p2"], ["player_id": "p3"]],
            "sets": [["team_a_games": unusual ? 10 : 6, "team_b_games": unusual ? 8 : 2], ["team_a_games": 6, "team_b_games": 3]],
            "winner": "A", "source": "screenshots", "source_images": ["source.jpg"]]
        var matches = [match]
        if extraMatch {
            var second = match; second["local_import_key"] = "source-2"; second["displayed_start"] = "21:00"; second["displayed_end"] = "22:30"; matches.append(second)
        }
        return try JSONSerialization.data(withJSONObject: ["format": "starpoint_legacy_import_proposal", "schema_version": 1, "players": players, "matches": matches])
    }

    func testPreviewRetainsUnknownsProvenanceAndSeparateSameNamePlayers() throws {
        let preview = try HistoricalImport.preview(data: source())
        XCTAssertEqual(preview.players.count, 4)
        XCTAssertNotEqual(preview.players[0].id, preview.players[1].id)
        XCTAssertEqual(preview.players[0].name, preview.players[1].name)
        let match = try XCTUnwrap(preview.matches.first)
        XCTAssertNil(match.duration); XCTAssertNil(match.startedAt)
        XCTAssertTrue(match.events.isEmpty)
        XCTAssertEqual(match.importMetadata?.externalLevels["p0"], 1.2)
        XCTAssertEqual(match.importMetadata?.scoringModeKnown, false)
        XCTAssertEqual(match.importMetadata?.yearConfirmed, false)
        XCTAssertTrue(match.importMetadata?.chronologyUncertain == true)
        XCTAssertTrue(match.importMetadata?.rawRecordJSON.contains("displayed_level") == true)
        XCTAssertEqual(match.importMetadata?.sourceImages, ["source.jpg"])
    }

    func testNonstandardScoresAreKeptVerbatimAndExplicit() throws {
        let preview = try HistoricalImport.preview(data: source(unusual: true))
        let match = try XCTUnwrap(preview.matches.first)
        XCTAssertEqual(match.sets.first?.teamAGames, 10)
        XCTAssertEqual(match.sets.first?.teamBGames, 8)
        XCTAssertEqual(match.outcome, .teamA)
        XCTAssertTrue(match.outcomeIsExplicit)
        XCTAssertTrue(match.validationErrors.isEmpty)
        XCTAssertTrue(preview.warnings.contains("nonstandard_set_result"))
    }

    func testOverlapIsDetectedIndependentlyOfSourceFlags() throws {
        let preview = try HistoricalImport.preview(data: source(extraMatch: true))
        XCTAssertTrue(preview.matches.allSatisfy { $0.importMetadata?.reviewFlags.contains("overlapping_displayed_time") == true })
        XCTAssertTrue(preview.warnings.contains("overlapping_displayed_time"))
        var metadata = try XCTUnwrap(preview.matches.first?.importMetadata)
        metadata.yearConfirmed = true
        XCTAssertTrue(metadata.chronologyUncertain)
        metadata.reviewFlags.append("overlap_reviewed")
        XCTAssertFalse(metadata.chronologyUncertain)
    }

    func testMappingIsExplicitAndCannotCollapseIdentities() throws {
        let preview = try HistoricalImport.preview(data: source())
        let old = Player(firstName: "Alex", lastName: "Same")
        let batch = try HistoricalImport.resolve(preview, mapping: [preview.players[0].id: old.id], existingPlayers: [old])
        XCTAssertEqual(batch.players.count, 4)
        XCTAssertEqual(batch.players.first(where: \.isOwner)?.id, old.id)
        XCTAssertEqual(batch.matches.first?.participants.first?.playerID, old.id)
        XCTAssertThrowsError(try HistoricalImport.resolve(preview, mapping: [preview.players[0].id: old.id, preview.players[1].id: old.id], existingPlayers: [old]))
        XCTAssertEqual(try HistoricalImport.resolve(preview, existingPlayers: [old]).players.count, 5)
    }

    func testJSONAndCSVLosslesslyRoundTripUnicodeQuotesNewlinesAndMetadata() throws {
        let preview = try HistoricalImport.preview(data: source())
        var batch = try HistoricalImport.resolve(preview, existingPlayers: [])
        batch.players[0].notes = "È una nota, con \"virgolette\"\ne una riga"
        for format in [HistoryImportFormat.json, .csv] {
            let data = try HistoricalImport.export(players: batch.players, matches: batch.matches, format: format)
            let restored = try HistoricalImport.preview(data: data, format: format)
            XCTAssertEqual(restored.players.map(\.proposedPlayer), batch.players)
            XCTAssertEqual(restored.matches, batch.matches)
            XCTAssertTrue(restored.warnings.contains("year_confirmation_required"))
        }
    }

    func testDurableMergeDeduplicatesAndDeletionPreventsResurrection() throws {
        let storage = store()
        let preview = try HistoricalImport.preview(data: source())
        let batch = try HistoricalImport.resolve(preview, existingPlayers: [])
        XCTAssertEqual(try storage.importHistory(batch).inserted, 1)
        XCTAssertEqual(try storage.importHistory(batch).duplicates, 1)
        XCTAssertEqual(storage.loadPlayers().count, 4)
        let id = try XCTUnwrap(storage.loadCompletedMatches().first?.id)
        XCTAssertTrue(storage.deleteCompletedMatch(id: id))
        let reopened = LocalMatchStore(directoryURL: storage.directoryURL, legacyDefaults: nil)
        var changedKey = batch
        changedKey.matches[0].id = UUID()
        changedKey.matches[0].importMetadata?.importKey = "different-key"
        XCTAssertEqual(try reopened.importHistory(changedKey).duplicates, 1)
        XCTAssertTrue(reopened.loadCompletedMatches().isEmpty)
    }

    func testSeparateSourcePreviewsNeverMergeIdentitiesByNamesAndReimportDoesNotCreatePhantomProfiles() throws {
        let storage = store()
        let first = try HistoricalImport.preview(data: source())
        let second = try HistoricalImport.preview(data: source())
        XCTAssertTrue(Set(first.players.map(\.id)).isDisjoint(with: second.players.map(\.id)), "Source aliases are proposals, not global player identities")
        _ = try storage.importHistory(HistoricalImport.resolve(first, existingPlayers: []))
        let owner = storage.loadPlayers().first(where: \.isOwner)?.id
        let repeated = try HistoricalImport.resolve(second, existingPlayers: storage.loadPlayers())
        XCTAssertEqual(try storage.importHistory(repeated).duplicates, 1)
        XCTAssertEqual(storage.loadPlayers().count, 4)
        XCTAssertEqual(storage.loadPlayers().first(where: \.isOwner)?.id, owner)
    }

    func testContentFingerprintIgnoresTeamOrientationAndSourceKeys() throws {
        let preview = try HistoricalImport.preview(data: source())
        let original = preview.matches[0]
        var swapped = original
        for i in swapped.participants.indices { swapped.participants[i].team = swapped.participants[i].team == .teamA ? .teamB : .teamA }
        swapped.sets = original.sets.map { SetResult(teamAGames: $0.teamBGames, teamBGames: $0.teamAGames) }
        swapped.outcome = .teamB
        swapped.teamASets = original.teamBSets; swapped.teamBSets = original.teamASets
        XCTAssertEqual(HistoricalImport.fingerprint(original), HistoricalImport.fingerprint(swapped))
    }

    func testInvalidInputDoesNotMutatePersistence() throws {
        let storage = store()
        let preview = try HistoricalImport.preview(data: source())
        var batch = try HistoricalImport.resolve(preview, existingPlayers: [])
        batch.matches[0].sets[0].teamAGames = -1
        XCTAssertThrowsError(try storage.importHistory(batch))
        XCTAssertTrue(storage.loadPlayers().isEmpty)
        XCTAssertTrue(storage.loadCompletedMatches().isEmpty)
        XCTAssertThrowsError(try HistoricalImport.preview(data: Data("{invalid".utf8)))
        XCTAssertThrowsError(try HistoricalImport.preview(data: Data("wrong,columns\n1,2".utf8), format: .csv))
    }

    func testClearAllRetainsImportTombstonesAcrossRestart() throws {
        let storage = store()
        let preview = try HistoricalImport.preview(data: source())
        let batch = try HistoricalImport.resolve(preview, existingPlayers: [])
        _ = try storage.importHistory(batch)
        storage.clearCompletedMatches()
        let reopened = LocalMatchStore(directoryURL: storage.directoryURL, legacyDefaults: nil)
        var next = batch; next.matches[0].id = UUID(); next.matches[0].importMetadata?.importKey = "new-key"
        XCTAssertEqual(try reopened.importHistory(next).duplicates, 1)
    }
}
