import Foundation

struct ActiveMatchSession {
    private let storage: any ActiveMatchStorage
    private let settingsStorage: any MatchSettingsStorage
    private(set) var match: Match?
    private(set) var errorMessage: String?
    private var savedEndingMatch: CompletedMatch?

    init(storage: any ActiveMatchStorage = LocalMatchStore.shared, settingsStorage: any MatchSettingsStorage = LocalMatchStore.shared) {
        self.storage = storage
        self.settingsStorage = settingsStorage
        match = storage.loadActiveMatch()
        if let active = match,
           let archived = storage.loadCompletedMatches().first(where: { $0.id == active.id && ($0.status == .complete || $0.status == .interrupted) }) {
            savedEndingMatch = archived
            if storage.persistClearActiveMatch() {
                match = nil
                savedEndingMatch = nil
            } else {
                errorMessage = "The match was saved, but its active copy could not be cleared. Try ending it again."
            }
        }
    }

    var display: ScoreDisplay? {
        guard let match else { return nil }
        return ScoreDisplay(match: match)
    }

    mutating func clearError() { errorMessage = nil }

    mutating func startFreshMatch() {
        let settings = settingsStorage.loadMatchSettings()
        let newMatch = Match.new(teamAName: settings.normalizedTeamAName, teamBName: settings.normalizedTeamBName,
            scoringMode: settings.scoringMode, teamAPlayers: settings.teamAPlayers, teamBPlayers: settings.teamBPlayers,
            rules: settings.rules, participants: settings.participants)
        persist(newMatch)
    }

    mutating func startFreshMatch(configuration: CompletedMatch) {
        guard configuration.status == .planned, configuration.validationErrors.isEmpty else {
            errorMessage = "Invalid match configuration"
            return
        }
        var newMatch = Match.new(teamAName: configuration.teamAName, teamBName: configuration.teamBName,
            scoringMode: configuration.scoringMode, teamAPlayers: configuration.teamAPlayers,
            teamBPlayers: configuration.teamBPlayers, rules: configuration.rules, participants: configuration.participants)
        newMatch.id = configuration.id
        newMatch.venue = configuration.venue
        newMatch.notes = configuration.notes
        persist(newMatch)
    }

    mutating func addPoint(to team: Team) {
        guard savedEndingMatch == nil else { errorMessage = "This match is already saved. Try ending it again."; return }
        guard var activeMatch = match else { return }
        ScoreEngine.addPoint(to: team, in: &activeMatch)
        persist(activeMatch)
    }

    mutating func undoLastPoint() {
        guard savedEndingMatch == nil else { errorMessage = "This match is already saved. Try ending it again."; return }
        guard var activeMatch = match else { return }
        ScoreEngine.undoLastPoint(in: &activeMatch)
        persist(activeMatch)
    }

    mutating func resetMatch() {
        guard savedEndingMatch == nil else { errorMessage = "This match is already saved. Try ending it again."; return }
        guard var activeMatch = match else { startFreshMatch(); return }
        ScoreEngine.reset(&activeMatch)
        persist(activeMatch)
    }

    mutating func clearActiveMatch() {
        guard storage.persistClearActiveMatch() else {
            errorMessage = "Unable to clear the active match. Please try again."
            return
        }
        match = nil
        savedEndingMatch = nil
        errorMessage = nil
    }

    mutating func endMatch() -> CompletedMatch? {
        guard let activeMatch = match else { return nil }
        if activeMatch.history.isEmpty && activeMatch.events.isEmpty {
            clearActiveMatch()
            return nil
        }
        let completedMatch = savedEndingMatch ?? CompletedMatch(match: activeMatch)
        guard storage.persistCompletedMatch(completedMatch) else {
            errorMessage = "Unable to save the match. Your active match has been kept."
            return nil
        }
        savedEndingMatch = completedMatch
        guard storage.persistClearActiveMatch() else {
            errorMessage = "The match was saved, but its active copy could not be cleared. Try ending it again."
            // The archived record is durable and can already be transferred. Scoring is locked until cleanup succeeds.
            return completedMatch
        }
        match = nil
        savedEndingMatch = nil
        errorMessage = nil
        return completedMatch
    }

    private mutating func persist(_ newMatch: Match) {
        guard storage.persistActiveMatch(newMatch) else {
            errorMessage = "Unable to save the score. Please try again."
            return
        }
        match = newMatch
        savedEndingMatch = nil
        errorMessage = nil
    }
}
