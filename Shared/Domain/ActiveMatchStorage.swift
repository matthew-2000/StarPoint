import Foundation

protocol ActiveMatchStorage {
    func loadActiveMatch() -> Match?
    func saveActiveMatch(_ match: Match)
    func clearActiveMatch()
    func loadCompletedMatches() -> [CompletedMatch]
    func saveCompletedMatch(_ match: CompletedMatch)
    func clearCompletedMatches()
}

final class LocalMatchStore: ActiveMatchStorage, MatchSettingsStorage {
    static let shared = LocalMatchStore()

    private enum StoreFile: String {
        case activeMatch = "activeMatch.json"
        case completedMatches = "completedMatches.json"
        case matchSettings = "matchSettings.json"
    }

    private enum LegacyKey {
        static let activeMatch = "activeMatch"
        static let completedMatches = "completedMatches"
        static let matchSettings = "matchSettings"
    }

    let directoryURL: URL
    private let fileManager: FileManager
    private let legacyDefaults: UserDefaults?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        directoryURL: URL? = nil,
        fileManager: FileManager = .default,
        legacyDefaults: UserDefaults? = .standard
    ) {
        self.fileManager = fileManager
        self.directoryURL = directoryURL ?? Self.defaultDirectoryURL(fileManager: fileManager)
        self.legacyDefaults = legacyDefaults
    }

    func loadActiveMatch() -> Match? {
        if let match = load(Match.self, from: .activeMatch) {
            guard match.status == .active else {
                removeFile(.activeMatch)
                return nil
            }

            return match
        }

        guard let legacyMatch = loadLegacyActiveMatch() else { return nil }
        saveActiveMatch(legacyMatch)
        return legacyMatch
    }

    func saveActiveMatch(_ match: Match) {
        save(match, to: .activeMatch)
        legacyDefaults?.removeObject(forKey: LegacyKey.activeMatch)
    }

    func clearActiveMatch() {
        removeFile(.activeMatch)
        legacyDefaults?.removeObject(forKey: LegacyKey.activeMatch)
    }

    func loadCompletedMatches() -> [CompletedMatch] {
        if let completedMatches = load([CompletedMatch].self, from: .completedMatches) {
            return completedMatches
        }

        let legacyMatches = loadLegacyCompletedMatches()
        guard !legacyMatches.isEmpty else { return [] }
        saveCompletedMatches(legacyMatches)
        return legacyMatches
    }

    func saveCompletedMatch(_ match: CompletedMatch) {
        var matches = loadCompletedMatches()
        guard !matches.contains(where: { $0.id == match.id }) else { return }
        matches.append(match)
        saveCompletedMatches(matches)
    }

    func clearCompletedMatches() {
        removeFile(.completedMatches)
        legacyDefaults?.removeObject(forKey: LegacyKey.completedMatches)
    }

    private func saveCompletedMatches(_ matches: [CompletedMatch]) {
        save(matches, to: .completedMatches)
        legacyDefaults?.removeObject(forKey: LegacyKey.completedMatches)
    }

    func loadMatchSettings() -> MatchSettings {
        if let settings = load(MatchSettings.self, from: .matchSettings) {
            return settings.normalized
        }

        let legacySettings = loadLegacyMatchSettings()
        guard legacySettings != .default else { return .default }
        saveMatchSettings(legacySettings)
        return legacySettings.normalized
    }

    func saveMatchSettings(_ settings: MatchSettings) {
        save(settings.normalized, to: .matchSettings)
        legacyDefaults?.removeObject(forKey: LegacyKey.matchSettings)
    }

    private static func defaultDirectoryURL(fileManager: FileManager) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return baseURL.appendingPathComponent("StarPoint", isDirectory: true)
    }

    private func fileURL(for file: StoreFile) -> URL {
        directoryURL.appendingPathComponent(file.rawValue, isDirectory: false)
    }

    private func load<Value: Decodable>(_ type: Value.Type, from file: StoreFile) -> Value? {
        let url = fileURL(for: file)
        guard fileManager.fileExists(atPath: url.path) else { return nil }

        do {
            let data = try Data(contentsOf: url)
            return try decoder.decode(Value.self, from: data)
        } catch {
            removeFile(file)
            return nil
        }
    }

    private func save<Value: Encodable>(_ value: Value, to file: StoreFile) {
        do {
            try ensureDirectoryExists()
            let data = try encoder.encode(value)
            try data.write(to: fileURL(for: file), options: [.atomic])
        } catch {
            return
        }
    }

    private func ensureDirectoryExists() throws {
        guard !fileManager.fileExists(atPath: directoryURL.path) else { return }
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    private func removeFile(_ file: StoreFile) {
        try? fileManager.removeItem(at: fileURL(for: file))
    }

    private func loadLegacyActiveMatch() -> Match? {
        guard let data = legacyDefaults?.data(forKey: LegacyKey.activeMatch) else { return nil }

        guard let match = try? decoder.decode(Match.self, from: data), match.status == .active else {
            legacyDefaults?.removeObject(forKey: LegacyKey.activeMatch)
            return nil
        }

        return match
    }

    private func loadLegacyCompletedMatches() -> [CompletedMatch] {
        guard let data = legacyDefaults?.data(forKey: LegacyKey.completedMatches) else { return [] }

        if let completedMatches = try? decoder.decode([CompletedMatch].self, from: data) {
            return completedMatches
        }

        if let legacyMatches = try? decoder.decode([Match].self, from: data) {
            return legacyMatches.map { CompletedMatch(match: $0) }
        }

        legacyDefaults?.removeObject(forKey: LegacyKey.completedMatches)
        return []
    }

    private func loadLegacyMatchSettings() -> MatchSettings {
        guard let data = legacyDefaults?.data(forKey: LegacyKey.matchSettings) else { return .default }

        guard let settings = try? decoder.decode(MatchSettings.self, from: data) else {
            legacyDefaults?.removeObject(forKey: LegacyKey.matchSettings)
            return .default
        }

        return settings
    }
}
