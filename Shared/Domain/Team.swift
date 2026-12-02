import Foundation

enum Team: String, Codable, Equatable {
    case teamA
    case teamB

    var displayName: String {
        switch self {
        case .teamA:
            "Team A"
        case .teamB:
            "Team B"
        }
    }

    /// "Team A" / "Squadra A", used whenever a side has no recorded player names.
    var localizedName: String {
        self == .teamA ? L10n.text("Team A", "Squadra A") : L10n.text("Team B", "Squadra B")
    }
}

/// Player names of one side, one entry per player, so interfaces can stack them
/// instead of truncating a single "A / B" string.
nonisolated enum TeamNames {
    static let separator = " / "
    private static let placeholders: Set<String> = ["Team A", "Team B", "Squadra A", "Squadra B"]

    /// Splits a stored team name ("Anna / Luca") into its players. Placeholder team
    /// names give no players, so the caller shows the localized side name instead.
    static func split(_ teamName: String) -> [String] {
        let names = teamName.components(separatedBy: separator)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return names.count == 1 && placeholders.contains(names[0]) ? [] : names
    }

    /// Cleans an explicit list of names (participants, team players).
    static func clean(_ names: [String]) -> [String] {
        names.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    /// First word of each name ("Matteo Ercolino" → "Matteo"), for very small surfaces.
    static func short(_ names: [String]) -> [String] {
        names.map { name in name.split(separator: " ").first.map(String.init) ?? name }
    }
}
