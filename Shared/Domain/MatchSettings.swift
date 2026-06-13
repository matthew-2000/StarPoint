import Foundation

struct MatchSettings: Codable, Equatable {
    var teamAName: String
    var teamBName: String
    var scoringMode: ScoringMode

    static let `default` = MatchSettings(
        teamAName: "Team A",
        teamBName: "Team B",
        scoringMode: .starPoint
    )

    var normalizedTeamAName: String {
        normalizedName(teamAName, fallback: Self.default.teamAName)
    }

    var normalizedTeamBName: String {
        normalizedName(teamBName, fallback: Self.default.teamBName)
    }

    private func normalizedName(_ name: String, fallback: String) -> String {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedName.isEmpty ? fallback : trimmedName
    }
}

protocol MatchSettingsStorage {
    func loadMatchSettings() -> MatchSettings
    func saveMatchSettings(_ settings: MatchSettings)
}

final class UserDefaultsMatchSettingsStorage: MatchSettingsStorage {
    private let defaults: UserDefaults
    private let key: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard, key: String = "matchSettings") {
        self.defaults = defaults
        self.key = key
    }

    func loadMatchSettings() -> MatchSettings {
        guard let data = defaults.data(forKey: key),
              let settings = try? decoder.decode(MatchSettings.self, from: data)
        else {
            return .default
        }

        return settings
    }

    func saveMatchSettings(_ settings: MatchSettings) {
        guard let data = try? encoder.encode(settings) else { return }
        defaults.set(data, forKey: key)
    }
}
