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
