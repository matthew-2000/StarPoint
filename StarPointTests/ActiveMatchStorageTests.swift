import XCTest

final class ActiveMatchStorageTests: XCTestCase {
    private var temporaryDirectories: [URL] = []

    override func tearDown() {
        let fileManager = FileManager.default
        for directory in temporaryDirectories {
            try? fileManager.removeItem(at: directory)
        }
        temporaryDirectories.removeAll()
        super.tearDown()
    }

    func testLocalStoreSavesLoadsAndClearsActiveMatch() {
        let store = makeStore()
        var match = Match.new(teamAName: "Blue", teamBName: "Orange")
        ScoreEngine.addPoint(to: .teamA, in: &match)

        store.saveActiveMatch(match)

        XCTAssertEqual(store.loadActiveMatch(), match)

        store.clearActiveMatch()

        XCTAssertNil(store.loadActiveMatch())
    }

    func testLocalStoreIgnoresAndRemovesCorruptedActiveMatch() {
        let store = makeStore()
        writeCorruptedJSON(named: "activeMatch.json", in: store.directoryURL)

        XCTAssertNil(store.loadActiveMatch())
        XCTAssertFalse(fileExists("activeMatch.json", in: store.directoryURL))
    }

    func testLocalStoreIgnoresAndRemovesCompletedActiveMatch() {
        let store = makeStore()
        var match = Match.new()
        match.status = .complete

        store.saveActiveMatch(match)

        XCTAssertNil(store.loadActiveMatch())
        XCTAssertFalse(fileExists("activeMatch.json", in: store.directoryURL))
    }

    func testLocalStoreSavesCompletedMatches() {
        let store = makeStore()
        var match = Match.new()
        ScoreEngine.addPoint(to: .teamA, in: &match)
        match.status = .complete
        let completedMatch = CompletedMatch(match: match)

        store.saveCompletedMatch(completedMatch)

        XCTAssertEqual(store.loadCompletedMatches(), [completedMatch])
    }

    func testLocalStoreDoesNotDuplicateCompletedMatches() {
        let store = makeStore()
        let completedMatch = CompletedMatch(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!,
            completedAt: Date(timeIntervalSince1970: 1_800_000_000),
            teamAName: "Blue",
            teamBName: "Orange",
            teamASets: 1,
            teamBSets: 0,
            teamAGames: 6,
            teamBGames: 4,
            scoringMode: .starPoint
        )

        store.saveCompletedMatch(completedMatch)
        store.saveCompletedMatch(completedMatch)

        XCTAssertEqual(store.loadCompletedMatches(), [completedMatch])
    }

    func testLocalStoreClearsCompletedMatches() {
        let store = makeStore()
        let completedMatch = CompletedMatch(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000013")!,
            completedAt: Date(timeIntervalSince1970: 1_800_000_000),
            teamAName: "Blue",
            teamBName: "Orange",
            teamASets: 1,
            teamBSets: 0,
            teamAGames: 6,
            teamBGames: 4,
            scoringMode: .starPoint
        )

        store.saveCompletedMatch(completedMatch)
        store.clearCompletedMatches()

        XCTAssertTrue(store.loadCompletedMatches().isEmpty)
        // An empty archive now retains deletion identities and import fingerprints
        // in the same atomic envelope, preventing a later file/Watch resurrection.
        let reloaded = LocalMatchStore(directoryURL: store.directoryURL, legacyDefaults: nil)
        XCTAssertTrue(reloaded.loadCompletedMatches().isEmpty)
        XCTAssertTrue(reloaded.persistCompletedMatch(completedMatch))
        XCTAssertTrue(reloaded.loadCompletedMatches().isEmpty)
    }

    func testLocalStoreRecoversFromCorruptedCompletedMatchesAndCanSaveAgain() {
        let store = makeStore()
        writeCorruptedJSON(named: "completedMatches.json", in: store.directoryURL)
        let completedMatch = CompletedMatch(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000011")!,
            completedAt: Date(timeIntervalSince1970: 1_800_000_000),
            teamAName: "Blue",
            teamBName: "Orange",
            teamASets: 0,
            teamBSets: 1,
            teamAGames: 4,
            teamBGames: 6,
            scoringMode: .goldenPoint
        )

        XCTAssertTrue(store.loadCompletedMatches().isEmpty)
        XCTAssertFalse(fileExists("completedMatches.json", in: store.directoryURL))

        store.saveCompletedMatch(completedMatch)

        XCTAssertEqual(store.loadCompletedMatches(), [completedMatch])
    }

    func testSessionRestoresSavedMatch() {
        let store = makeStore()
        var session = ActiveMatchSession(storage: store, settingsStorage: store)

        session.startFreshMatch()
        session.addPoint(to: .teamB)

        let restoredSession = ActiveMatchSession(storage: store, settingsStorage: store)

        XCTAssertEqual(restoredSession.match?.teamB.points, 1)
        XCTAssertEqual(restoredSession.display?.teamB.pointsText, "15")
    }

    func testSessionClearRemovesSavedMatch() {
        let store = makeStore()
        var session = ActiveMatchSession(storage: store, settingsStorage: store)

        session.startFreshMatch()
        session.clearActiveMatch()

        XCTAssertNil(session.match)
        XCTAssertNil(ActiveMatchSession(storage: store, settingsStorage: store).match)
    }

    func testClearActiveMatchRemovesLegacyActiveMatch() throws {
        let defaults = makeDefaults()
        let match = Match.new()
        defaults.set(try JSONEncoder().encode(match), forKey: "activeMatch")
        let store = makeStore(legacyDefaults: defaults)

        store.clearActiveMatch()

        XCTAssertNil(defaults.data(forKey: "activeMatch"))
        XCTAssertNil(store.loadActiveMatch())
    }

    func testSessionEndSavesCompletedMatchWhenMatchHasHistory() {
        let store = makeStore()
        var session = ActiveMatchSession(storage: store, settingsStorage: store)

        session.startFreshMatch()
        session.addPoint(to: .teamA)
        let completedMatch = session.endMatch()

        XCTAssertNil(session.match)
        XCTAssertNil(store.loadActiveMatch())
        XCTAssertEqual(store.loadCompletedMatches().count, 1)
        XCTAssertEqual(completedMatch, store.loadCompletedMatches().first)
        XCTAssertEqual(store.loadCompletedMatches().first?.teamAName, "Team A")
        XCTAssertEqual(store.loadCompletedMatches().first?.teamASets, 0)
        XCTAssertEqual(store.loadCompletedMatches().first?.teamAGames, 0)
        XCTAssertEqual(store.loadCompletedMatches().first?.scoringMode, .starPoint)
    }

    func testSessionEndWithoutHistoryClearsActiveMatchOnly() {
        let store = makeStore()
        var session = ActiveMatchSession(storage: store, settingsStorage: store)

        session.startFreshMatch()
        let completedMatch = session.endMatch()

        XCTAssertNil(session.match)
        XCTAssertNil(store.loadActiveMatch())
        XCTAssertNil(completedMatch)
        XCTAssertTrue(store.loadCompletedMatches().isEmpty)
    }

    func testSessionResetKeepsActiveMatchSetupAndPersistsClearedScore() {
        let store = makeStore()
        store.saveMatchSettings(
            MatchSettings(
                teamAPlayers: TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"),
                teamBPlayers: TeamPlayers(playerOneName: "Carol", playerTwoName: "Dana"),
                scoringMode: .advantage
            )
        )
        var session = ActiveMatchSession(storage: store, settingsStorage: store)

        session.startFreshMatch()
        session.addPoint(to: .teamA)
        session.addPoint(to: .teamB)
        session.resetMatch()

        XCTAssertEqual(session.match?.teamAName, "Alice / Bob")
        XCTAssertEqual(session.match?.teamBName, "Carol / Dana")
        XCTAssertEqual(session.match?.scoringMode, .advantage)
        XCTAssertEqual(session.match?.teamA, TeamScore())
        XCTAssertEqual(session.match?.teamB, TeamScore())
        XCTAssertTrue(session.match?.history.isEmpty == true)
        XCTAssertEqual(store.loadActiveMatch(), session.match)
    }

    func testMatchSettingsStorageDefaultsToStarPoint() {
        let store = makeStore()

        XCTAssertEqual(store.loadMatchSettings(), .default)
        XCTAssertEqual(store.loadMatchSettings().scoringMode, .starPoint)
    }

    func testMatchSettingsStorageSavesLoadsAndNormalizesSettings() {
        let store = makeStore()
        let settings = MatchSettings(
            teamAPlayers: TeamPlayers(playerOneName: " Alice ", playerTwoName: "Bob "),
            teamBPlayers: TeamPlayers(playerOneName: " ", playerTwoName: " Dana "),
            scoringMode: .advantage
        )

        store.saveMatchSettings(settings)

        XCTAssertEqual(
            store.loadMatchSettings(),
            MatchSettings(
                teamAPlayers: TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"),
                teamBPlayers: TeamPlayers(playerTwoName: "Dana"),
                scoringMode: .advantage
            )
        )
    }

    func testMatchSettingsStorageDefaultsForCorruptedSettings() {
        let store = makeStore()
        writeCorruptedJSON(named: "matchSettings.json", in: store.directoryURL)

        XCTAssertEqual(store.loadMatchSettings(), .default)
        XCTAssertFalse(fileExists("matchSettings.json", in: store.directoryURL))
    }

    func testSessionStartsFreshMatchWithSavedSettings() {
        let store = makeStore()
        store.saveMatchSettings(
            MatchSettings(
                teamAPlayers: TeamPlayers(playerOneName: "  "),
                teamBPlayers: TeamPlayers(playerOneName: "Orange"),
                scoringMode: .goldenPoint
            )
        )
        var session = ActiveMatchSession(storage: store, settingsStorage: store)

        session.startFreshMatch()

        XCTAssertEqual(session.match?.teamAName, "Team A")
        XCTAssertEqual(session.match?.teamBName, "Orange")
        XCTAssertEqual(session.match?.teamAPlayers, .empty)
        XCTAssertEqual(session.match?.teamBPlayers, TeamPlayers(playerOneName: "Orange"))
        XCTAssertEqual(session.match?.scoringMode, .goldenPoint)
    }

    func testSessionStartsFreshMatchWithFourSavedPlayers() {
        let store = makeStore()
        store.saveMatchSettings(
            MatchSettings(
                teamAPlayers: TeamPlayers(playerOneName: " Alice ", playerTwoName: " Bob "),
                teamBPlayers: TeamPlayers(playerOneName: " Carol ", playerTwoName: " Dana "),
                scoringMode: .advantage
            )
        )
        var session = ActiveMatchSession(storage: store, settingsStorage: store)

        session.startFreshMatch()

        XCTAssertEqual(session.match?.teamAName, "Alice / Bob")
        XCTAssertEqual(session.match?.teamBName, "Carol / Dana")
        XCTAssertEqual(session.match?.teamAPlayers, TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"))
        XCTAssertEqual(session.match?.teamBPlayers, TeamPlayers(playerOneName: "Carol", playerTwoName: "Dana"))
        XCTAssertEqual(session.match?.scoringMode, .advantage)
    }

    func testSessionEndStoresCompletedMatchPlayerNames() {
        let store = makeStore()
        store.saveMatchSettings(
            MatchSettings(
                teamAPlayers: TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"),
                teamBPlayers: TeamPlayers(playerOneName: "Carol", playerTwoName: "Dana")
            )
        )
        var session = ActiveMatchSession(storage: store, settingsStorage: store)

        session.startFreshMatch()
        session.addPoint(to: .teamA)
        let completedMatch = session.endMatch()

        XCTAssertEqual(completedMatch?.teamAName, "Alice / Bob")
        XCTAssertEqual(completedMatch?.teamBName, "Carol / Dana")
        XCTAssertEqual(completedMatch?.teamAPlayers, TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"))
        XCTAssertEqual(completedMatch?.teamBPlayers, TeamPlayers(playerOneName: "Carol", playerTwoName: "Dana"))
        XCTAssertEqual(store.loadCompletedMatches().first?.teamAPlayers, TeamPlayers(playerOneName: "Alice", playerTwoName: "Bob"))
    }

    func testLocalStoreMigratesLegacyUserDefaultsActiveMatch() throws {
        let defaults = makeDefaults()
        var match = Match.new(teamAName: "Blue", teamBName: "Orange")
        ScoreEngine.addPoint(to: .teamB, in: &match)
        defaults.set(try JSONEncoder().encode(match), forKey: "activeMatch")
        let store = makeStore(legacyDefaults: defaults)

        XCTAssertEqual(store.loadActiveMatch(), match)
        XCTAssertTrue(fileExists("activeMatch.json", in: store.directoryURL))
        XCTAssertNil(defaults.data(forKey: "activeMatch"))
    }

    func testLocalStoreDropsLegacyCompletedActiveMatch() throws {
        let defaults = makeDefaults()
        var match = Match.new()
        match.status = .complete
        defaults.set(try JSONEncoder().encode(match), forKey: "activeMatch")
        let store = makeStore(legacyDefaults: defaults)

        XCTAssertNil(store.loadActiveMatch())
        XCTAssertNil(defaults.data(forKey: "activeMatch"))
        XCTAssertFalse(fileExists("activeMatch.json", in: store.directoryURL))
    }

    func testLocalStoreMigratesLegacyUserDefaultsCompletedMatches() throws {
        let defaults = makeDefaults()
        let completedMatch = CompletedMatch(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000012")!,
            completedAt: Date(timeIntervalSince1970: 1_800_000_000),
            teamAName: "Blue",
            teamBName: "Orange",
            teamASets: 2,
            teamBSets: 0,
            teamAGames: 6,
            teamBGames: 3,
            scoringMode: .starPoint
        )
        defaults.set(try JSONEncoder().encode([completedMatch]), forKey: "completedMatches")
        let store = makeStore(legacyDefaults: defaults)

        XCTAssertEqual(store.loadCompletedMatches(), [completedMatch])
        XCTAssertTrue(fileExists("completedMatches.json", in: store.directoryURL))
        XCTAssertNil(defaults.data(forKey: "completedMatches"))
    }

    func testLocalStoreDropsCorruptedLegacyCompletedMatches() {
        let defaults = makeDefaults()
        defaults.set(Data("not-json".utf8), forKey: "completedMatches")
        let store = makeStore(legacyDefaults: defaults)

        XCTAssertTrue(store.loadCompletedMatches().isEmpty)
        XCTAssertNil(defaults.data(forKey: "completedMatches"))
        XCTAssertFalse(fileExists("completedMatches.json", in: store.directoryURL))
    }

    func testLocalStoreMigratesLegacyUserDefaultsSettings() throws {
        let defaults = makeDefaults()
        let settings = MatchSettings(teamAName: "Blue", teamBName: "Orange", scoringMode: .advantage)
        defaults.set(try JSONEncoder().encode(settings), forKey: "matchSettings")
        let store = makeStore(legacyDefaults: defaults)

        XCTAssertEqual(store.loadMatchSettings(), settings)
        XCTAssertTrue(fileExists("matchSettings.json", in: store.directoryURL))
        XCTAssertNil(defaults.data(forKey: "matchSettings"))
    }

    private func makeStore(legacyDefaults: UserDefaults? = nil) -> LocalMatchStore {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("StarPointTests-\(UUID().uuidString)", isDirectory: true)
        temporaryDirectories.append(directory)
        return LocalMatchStore(directoryURL: directory, legacyDefaults: legacyDefaults)
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "StarPointTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    private func writeCorruptedJSON(named fileName: String, in directoryURL: URL) {
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try? Data("not-json".utf8).write(to: directoryURL.appendingPathComponent(fileName))
    }

    private func fileExists(_ fileName: String, in directoryURL: URL) -> Bool {
        FileManager.default.fileExists(atPath: directoryURL.appendingPathComponent(fileName).path)
    }
}
