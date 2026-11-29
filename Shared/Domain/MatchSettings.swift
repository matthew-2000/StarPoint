import Foundation

struct MatchSettings: Codable, Equatable {
    var teamAPlayers: TeamPlayers
    var teamBPlayers: TeamPlayers
    var scoringMode: ScoringMode
    var participants: [MatchParticipant]
    var rules: MatchRules

    static let `default` = MatchSettings(
        teamAPlayers: .empty,
        teamBPlayers: .empty,
        scoringMode: .starPoint
    )

    init(
        teamAPlayers: TeamPlayers = .empty,
        teamBPlayers: TeamPlayers = .empty,
        scoringMode: ScoringMode = .starPoint,
        participants: [MatchParticipant] = [],
        rules: MatchRules = .standard
    ) {
        self.teamAPlayers = teamAPlayers
        self.teamBPlayers = teamBPlayers
        self.scoringMode = scoringMode
        self.participants = participants
        self.rules = rules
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
            scoringMode: scoringMode,
            participants: participants,
            rules: rules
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
        case participants
        case rules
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
            scoringMode: scoringMode,
            participants: try container.decodeIfPresent([MatchParticipant].self, forKey: .participants) ?? [],
            rules: try container.decodeIfPresent(MatchRules.self, forKey: .rules) ?? .standard
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(teamAPlayers, forKey: .teamAPlayers)
        try container.encode(teamBPlayers, forKey: .teamBPlayers)
        try container.encode(scoringMode, forKey: .scoringMode)
        try container.encode(participants, forKey: .participants)
        try container.encode(rules, forKey: .rules)
    }
}

protocol MatchSettingsStorage {
    func loadMatchSettings() -> MatchSettings
    func saveMatchSettings(_ settings: MatchSettings)
}
