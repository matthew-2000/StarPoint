import Foundation

struct TeamPlayers: Codable, Equatable {
    var playerOneName: String
    var playerTwoName: String

    static let empty = TeamPlayers()

    init(playerOneName: String = "", playerTwoName: String = "") {
        self.playerOneName = playerOneName
        self.playerTwoName = playerTwoName
    }

    var normalized: TeamPlayers {
        TeamPlayers(
            playerOneName: trimmed(playerOneName),
            playerTwoName: trimmed(playerTwoName)
        )
    }

    func displayName(fallback: String) -> String {
        let names = [playerOneName, playerTwoName]
            .map(trimmed)
            .filter { !$0.isEmpty }

        return names.isEmpty ? fallback : names.joined(separator: " / ")
    }

    static func fromLegacyTeamName(_ name: String, defaultName: String) -> TeamPlayers {
        let normalizedName = trimmed(name)
        guard !normalizedName.isEmpty, normalizedName != defaultName else { return .empty }
        return TeamPlayers(playerOneName: normalizedName)
    }

    private static func trimmed(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func trimmed(_ name: String) -> String {
        Self.trimmed(name)
    }
}

extension TeamPlayers {
    /// Recorded player names, in order, without blanks.
    var names: [String] { TeamNames.clean([playerOneName, playerTwoName]) }
}

extension CompletedMatch {
    /// The players of one side as recorded in this match: participant snapshots first,
    /// then team players, then the stored team name. Empty when no name was recorded.
    func playerNames(_ team: Team) -> [String] {
        let fromParticipants = TeamNames.clean(participants.filter { $0.team == team }.map(\.name))
        if !fromParticipants.isEmpty { return fromParticipants }
        let fromPlayers = (team == .teamA ? teamAPlayers : teamBPlayers).names
        if !fromPlayers.isEmpty { return fromPlayers }
        return TeamNames.split(team == .teamA ? teamAName : teamBName)
    }
}

extension Match {
    func playerNames(_ team: Team) -> [String] {
        let fromParticipants = TeamNames.clean(participants.filter { $0.team == team }.map(\.name))
        if !fromParticipants.isEmpty { return fromParticipants }
        let fromPlayers = (team == .teamA ? teamAPlayers : teamBPlayers).names
        if !fromPlayers.isEmpty { return fromPlayers }
        return TeamNames.split(team == .teamA ? teamAName : teamBName)
    }
}

extension MatchSettings {
    func playerNames(_ team: Team) -> [String] {
        let fromParticipants = TeamNames.clean(participants.filter { $0.team == team }.map(\.name))
        if !fromParticipants.isEmpty { return fromParticipants }
        return (team == .teamA ? teamAPlayers : teamBPlayers).names
    }
}
