import Foundation

protocol ActiveMatchStorage {
    func loadActiveMatch() -> Match?
    func saveActiveMatch(_ match: Match)
    func clearActiveMatch()
    func loadCompletedMatches() -> [CompletedMatch]
    func saveCompletedMatch(_ match: CompletedMatch)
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

    func loadCompletedMatches() -> [CompletedMatch] {
        guard let data = defaults.data(forKey: completedMatchesKey) else { return [] }

        if let completedMatches = try? decoder.decode([CompletedMatch].self, from: data) {
            return completedMatches
        }

        if let legacyMatches = try? decoder.decode([Match].self, from: data) {
            let completedMatches = legacyMatches.map { CompletedMatch(match: $0) }
            saveCompletedMatches(completedMatches)
            return completedMatches
        }

        return []
    }

    func saveCompletedMatch(_ match: CompletedMatch) {
        var matches = loadCompletedMatches()
        guard !matches.contains(where: { $0.id == match.id }) else { return }
        matches.append(match)
        saveCompletedMatches(matches)
    }

    private func saveCompletedMatches(_ matches: [CompletedMatch]) {
        guard let data = try? encoder.encode(matches) else { return }
        defaults.set(data, forKey: completedMatchesKey)
    }
}
