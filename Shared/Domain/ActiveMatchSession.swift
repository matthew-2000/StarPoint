import Foundation

struct ActiveMatchSession {
    private let storage: any ActiveMatchStorage
    private let settingsStorage: any MatchSettingsStorage
    private(set) var match: Match?

    init(
        storage: any ActiveMatchStorage = UserDefaultsActiveMatchStorage(),
        settingsStorage: any MatchSettingsStorage = UserDefaultsMatchSettingsStorage()
    ) {
        self.storage = storage
        self.settingsStorage = settingsStorage
        match = storage.loadActiveMatch()
    }

    var display: ScoreDisplay? {
        guard let match else { return nil }
        return ScoreDisplay(match: match)
    }

    mutating func startFreshMatch() {
        let settings = settingsStorage.loadMatchSettings()
        let newMatch = Match.new(
            teamAName: settings.normalizedTeamAName,
            teamBName: settings.normalizedTeamBName,
            scoringMode: settings.scoringMode
        )
        match = newMatch
        storage.saveActiveMatch(newMatch)
    }

    mutating func addPoint(to team: Team) {
        guard var activeMatch = match else { return }
        ScoreEngine.addPoint(to: team, in: &activeMatch)
        match = activeMatch
        storage.saveActiveMatch(activeMatch)
    }

    mutating func undoLastPoint() {
        guard var activeMatch = match else { return }
        ScoreEngine.undoLastPoint(in: &activeMatch)
        match = activeMatch
        storage.saveActiveMatch(activeMatch)
    }

    mutating func resetMatch() {
        guard var activeMatch = match else {
            startFreshMatch()
            return
        }

        ScoreEngine.reset(&activeMatch)
        match = activeMatch
        storage.saveActiveMatch(activeMatch)
    }

    mutating func clearActiveMatch() {
        match = nil
        storage.clearActiveMatch()
    }

    mutating func endMatch() {
        guard var activeMatch = match else {
            storage.clearActiveMatch()
            return
        }

        activeMatch.status = .complete

        if !activeMatch.history.isEmpty {
            storage.saveCompletedMatch(activeMatch)
        }

        match = nil
        storage.clearActiveMatch()
    }
}
