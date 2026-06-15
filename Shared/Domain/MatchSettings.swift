import Foundation

struct MatchSettings: Codable, Equatable {
    var teamAPlayers: TeamPlayers
    var teamBPlayers: TeamPlayers
    var scoringMode: ScoringMode

    static let `default` = MatchSettings(
        teamAPlayers: .empty,
        teamBPlayers: .empty,
        scoringMode: .starPoint
    )

    init(
        teamAPlayers: TeamPlayers = .empty,
        teamBPlayers: TeamPlayers = .empty,
        scoringMode: ScoringMode = .starPoint
    ) {
        self.teamAPlayers = teamAPlayers
        self.teamBPlayers = teamBPlayers
        self.scoringMode = scoringMode
    }

    init(teamAName: String, teamBName: String, scoringMode: ScoringMode) {
        self.init(
            teamAPlayers: .fromLegacyTeamName(teamAName, defaultName: Self.defaultTeamAName),
            teamBPlayers: .fromLegacyTeamName(teamBName, defaultName: Self.defaultTeamBName),
            scoringMode: scoringMode
        )
    }

    var normalizedTeamAName: String {
        teamAPlayers.displayName(fallback: Self.defaultTeamAName)
    }

    var normalizedTeamBName: String {
        teamBPlayers.displayName(fallback: Self.defaultTeamBName)
    }

    var normalized: MatchSettings {
        MatchSettings(
            teamAPlayers: teamAPlayers.normalized,
            teamBPlayers: teamBPlayers.normalized,
            scoringMode: scoringMode
        )
    }

    private static let defaultTeamAName = "Team A"
    private static let defaultTeamBName = "Team B"

    private enum CodingKeys: String, CodingKey {
        case teamAPlayers
        case teamBPlayers
        case scoringMode
        case teamAName
        case teamBName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let scoringMode = try container.decodeIfPresent(ScoringMode.self, forKey: .scoringMode) ?? .starPoint
        let teamAPlayers = try container.decodeIfPresent(TeamPlayers.self, forKey: .teamAPlayers)
        let teamBPlayers = try container.decodeIfPresent(TeamPlayers.self, forKey: .teamBPlayers)
        let legacyTeamAName = try container.decodeIfPresent(String.self, forKey: .teamAName)
        let legacyTeamBName = try container.decodeIfPresent(String.self, forKey: .teamBName)

        self.init(
            teamAPlayers: teamAPlayers ?? .fromLegacyTeamName(
                legacyTeamAName ?? "",
                defaultName: Self.defaultTeamAName
            ),
            teamBPlayers: teamBPlayers ?? .fromLegacyTeamName(
                legacyTeamBName ?? "",
                defaultName: Self.defaultTeamBName
            ),
            scoringMode: scoringMode
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(teamAPlayers, forKey: .teamAPlayers)
        try container.encode(teamBPlayers, forKey: .teamBPlayers)
        try container.encode(scoringMode, forKey: .scoringMode)
    }
}

protocol MatchSettingsStorage {
    func loadMatchSettings() -> MatchSettings
    func saveMatchSettings(_ settings: MatchSettings)
}
