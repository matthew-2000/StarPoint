import Foundation

protocol ActiveMatchStorage {
    func loadActiveMatch() -> Match?
    func saveActiveMatch(_ match: Match)
    func clearActiveMatch()
    func loadCompletedMatches() -> [Match]
    func saveCompletedMatch(_ match: Match)
}

final class UserDefaultsActiveMatchStorage: ActiveMatchStorage {
    private let defaults: UserDefaults
    private let activeMatchKey: String
    private let completedMatchesKey: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        defaults: UserDefaults = .standard,
        activeMatchKey: String = "activeMatch",
        completedMatchesKey: String = "completedMatches"
    ) {
        self.defaults = defaults
        self.activeMatchKey = activeMatchKey
        self.completedMatchesKey = completedMatchesKey
    }

    func loadActiveMatch() -> Match? {
        guard let data = defaults.data(forKey: activeMatchKey) else { return nil }
        return try? decoder.decode(Match.self, from: data)
    }

    func saveActiveMatch(_ match: Match) {
        guard let data = try? encoder.encode(match) else { return }
        defaults.set(data, forKey: activeMatchKey)
    }

    func clearActiveMatch() {
        defaults.removeObject(forKey: activeMatchKey)
    }

    func loadCompletedMatches() -> [Match] {
        guard let data = defaults.data(forKey: completedMatchesKey) else { return [] }
        return (try? decoder.decode([Match].self, from: data)) ?? []
    }

    func saveCompletedMatch(_ match: Match) {
        var matches = loadCompletedMatches()
        matches.append(match)

        guard let data = try? encoder.encode(matches) else { return }
        defaults.set(data, forKey: completedMatchesKey)
    }
}
