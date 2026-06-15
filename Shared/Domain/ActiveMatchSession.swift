import Foundation

struct ActiveMatchSession {
    private let storage: any ActiveMatchStorage
    private let settingsStorage: any MatchSettingsStorage
    private(set) var match: Match?

    init(
        storage: any ActiveMatchStorage = LocalMatchStore.shared,
        settingsStorage: any MatchSettingsStorage = LocalMatchStore.shared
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
            scoringMode: settings.scoringMode,
            teamAPlayers: settings.teamAPlayers,
            teamBPlayers: settings.teamBPlayers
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

    mutating func endMatch() -> CompletedMatch? {
        guard var activeMatch = match else {
            storage.clearActiveMatch()
            return nil
        }

        activeMatch.status = .complete
        let completedMatch: CompletedMatch?

        if !activeMatch.history.isEmpty {
            let savedMatch = CompletedMatch(match: activeMatch)
            storage.saveCompletedMatch(savedMatch)
            completedMatch = savedMatch
        } else {
            completedMatch = nil
        }

        match = nil
        storage.clearActiveMatch()
        return completedMatch
    }
}
