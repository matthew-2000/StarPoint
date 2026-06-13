import XCTest

final class ActiveMatchStorageTests: XCTestCase {
    func testUserDefaultsStorageSavesLoadsAndClearsActiveMatch() {
        let defaults = makeDefaults()
        let storage = UserDefaultsActiveMatchStorage(defaults: defaults)
        var match = Match.new(teamAName: "Blue", teamBName: "Orange")
        ScoreEngine.addPoint(to: .teamA, in: &match)

        storage.saveActiveMatch(match)

        XCTAssertEqual(storage.loadActiveMatch(), match)

        storage.clearActiveMatch()

        XCTAssertNil(storage.loadActiveMatch())
    }

    func testUserDefaultsStorageSavesCompletedMatches() {
        let defaults = makeDefaults()
        let storage = UserDefaultsActiveMatchStorage(defaults: defaults)
        var match = Match.new()
        ScoreEngine.addPoint(to: .teamA, in: &match)
        match.status = .complete

        storage.saveCompletedMatch(match)

        XCTAssertEqual(storage.loadCompletedMatches(), [match])
    }

    func testSessionRestoresSavedMatch() {
        let defaults = makeDefaults()
        let storage = UserDefaultsActiveMatchStorage(defaults: defaults)
        let settingsStorage = UserDefaultsMatchSettingsStorage(defaults: defaults)
        var session = ActiveMatchSession(storage: storage, settingsStorage: settingsStorage)

        session.startFreshMatch()
        session.addPoint(to: .teamB)

        let restoredSession = ActiveMatchSession(storage: storage, settingsStorage: settingsStorage)

        XCTAssertEqual(restoredSession.match?.teamB.points, 1)
        XCTAssertEqual(restoredSession.display?.teamB.pointsText, "15")
    }

    func testSessionClearRemovesSavedMatch() {
        let defaults = makeDefaults()
        let storage = UserDefaultsActiveMatchStorage(defaults: defaults)
        let settingsStorage = UserDefaultsMatchSettingsStorage(defaults: defaults)
        var session = ActiveMatchSession(storage: storage, settingsStorage: settingsStorage)

        session.startFreshMatch()
        session.clearActiveMatch()

        XCTAssertNil(session.match)
        XCTAssertNil(ActiveMatchSession(storage: storage, settingsStorage: settingsStorage).match)
    }

    func testSessionEndSavesCompletedMatchWhenMatchHasHistory() {
        let defaults = makeDefaults()
        let storage = UserDefaultsActiveMatchStorage(defaults: defaults)
        let settingsStorage = UserDefaultsMatchSettingsStorage(defaults: defaults)
        var session = ActiveMatchSession(storage: storage, settingsStorage: settingsStorage)

        session.startFreshMatch()
        session.addPoint(to: .teamA)
        session.endMatch()

        XCTAssertNil(session.match)
        XCTAssertNil(storage.loadActiveMatch())
        XCTAssertEqual(storage.loadCompletedMatches().count, 1)
        XCTAssertEqual(storage.loadCompletedMatches().first?.status, .complete)
        XCTAssertEqual(storage.loadCompletedMatches().first?.teamA.points, 1)
    }

    func testSessionEndWithoutHistoryClearsActiveMatchOnly() {
        let defaults = makeDefaults()
        let storage = UserDefaultsActiveMatchStorage(defaults: defaults)
        let settingsStorage = UserDefaultsMatchSettingsStorage(defaults: defaults)
        var session = ActiveMatchSession(storage: storage, settingsStorage: settingsStorage)

        session.startFreshMatch()
        session.endMatch()

        XCTAssertNil(session.match)
        XCTAssertNil(storage.loadActiveMatch())
        XCTAssertTrue(storage.loadCompletedMatches().isEmpty)
    }

    func testMatchSettingsStorageDefaultsToStarPoint() {
        let defaults = makeDefaults()
        let settingsStorage = UserDefaultsMatchSettingsStorage(defaults: defaults)

        XCTAssertEqual(settingsStorage.loadMatchSettings(), .default)
        XCTAssertEqual(settingsStorage.loadMatchSettings().scoringMode, .starPoint)
    }

    func testMatchSettingsStorageSavesAndLoadsSettings() {
        let defaults = makeDefaults()
        let settingsStorage = UserDefaultsMatchSettingsStorage(defaults: defaults)
        let settings = MatchSettings(
            teamAName: "Left",
            teamBName: "Right",
            scoringMode: .advantage
        )

        settingsStorage.saveMatchSettings(settings)

        XCTAssertEqual(settingsStorage.loadMatchSettings(), settings)
    }

    func testSessionStartsFreshMatchWithSavedSettings() {
        let defaults = makeDefaults()
        let storage = UserDefaultsActiveMatchStorage(defaults: defaults)
        let settingsStorage = UserDefaultsMatchSettingsStorage(defaults: defaults)
        settingsStorage.saveMatchSettings(
            MatchSettings(
                teamAName: "  ",
                teamBName: "Orange",
                scoringMode: .goldenPoint
            )
        )
        var session = ActiveMatchSession(storage: storage, settingsStorage: settingsStorage)

        session.startFreshMatch()

        XCTAssertEqual(session.match?.teamAName, "Team A")
        XCTAssertEqual(session.match?.teamBName, "Orange")
        XCTAssertEqual(session.match?.scoringMode, .goldenPoint)
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "StarPointTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
