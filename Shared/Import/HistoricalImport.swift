import Foundation
import CryptoKit

/// Source assertions are retained independently of the local scoring model.
struct MatchImportMetadata: Codable, Equatable {
    var source: String
    var importKey: String?
    var fingerprint: String
    var rawRecordJSON: String
    var yearAssumed: Bool
    var yearConfirmed: Bool
    var displayedStart: String?
    var displayedEnd: String?
    var timezone: String?
    var sourceImages: [String]
    var reviewFlags: [String]
    var externalLevels: [String: Double]
    var scoringModeKnown: Bool
    var importedAt: Date
    var preservesSourceScores: Bool? = nil

    var duplicateKeys: Set<String> {
        var keys: Set<String> = ["content:\(fingerprint)"]
        if let importKey { keys.insert("source:\(source):\(importKey)") }
        return keys
    }
    var chronologyUncertain: Bool {
        (yearAssumed && !yearConfirmed) || reviewFlags.contains("displayed_start_unknown") || (reviewFlags.contains("overlapping_displayed_time") && !reviewFlags.contains("overlap_reviewed"))
    }
}

enum HistoryImportFormat { case json, csv }
struct HistoryImportPlayer: Identifiable {
    var id: UUID { proposedPlayer.id }
    var name: String
    var isOwner: Bool
    var proposedPlayer: Player
}
struct HistoryImportPreview {
    var players: [HistoryImportPlayer]
    var matches: [CompletedMatch]
    var warnings: [String]
    var preservesWholeRoster = true
}
struct HistoryImportBatch {
    var players: [Player]
    var matches: [CompletedMatch]
    var preservesUnreferencedPlayers = true
}
struct HistoryImportResult {
    var inserted: Int
    var duplicates: Int
}

enum HistoricalImport {
    enum ImportError: LocalizedError {
        case invalid(String)
        var errorDescription: String? { if case .invalid(let message) = self { return message }; return nil }
    }
    private struct Portable: Codable {
        var format = "starpoint_history"
        var schemaVersion = 1
        var players: [Player]
        var matches: [CompletedMatch]
    }
    private static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]; return encoder
    }
    private static func digest(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    private static func identity(_ text: String) -> UUID {
        let hash = digest(text)
        let s = Array(hash.prefix(32))
        return UUID(uuidString: String(s[0..<8]) + "-" + String(s[8..<12]) + "-" + String(s[12..<16]) + "-" + String(s[16..<20]) + "-" + String(s[20..<32]))!
    }

    static func preview(data: Data, format: HistoryImportFormat = .json) throws -> HistoryImportPreview {
        guard data.count <= 20_000_000 else { throw ImportError.invalid("File exceeds the 20 MB import limit.") }
        if format == .csv { return try previewCSV(data) }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ImportError.invalid("Expected a JSON object.") }
        if root["format"] as? String == "starpoint_legacy_import_proposal" { return try previewPlaytomic(root) }
        let portable = try JSONDecoder().decode(Portable.self, from: data)
        guard portable.format == "starpoint_history", portable.schemaVersion == 1 else { throw ImportError.invalid("Unsupported history schema.") }
        return try validate(players: portable.players, matches: portable.matches)
    }

    /// Mapping is by identity and explicitly selected by the user; names never merge profiles.
    static func resolve(_ preview: HistoryImportPreview, mapping: [UUID: UUID] = [:], existingPlayers: [Player], confirmYear: Bool = false) throws -> HistoryImportBatch {
        let existingIDs = Set(existingPlayers.map(\.id))
        guard mapping.values.allSatisfy({ existingIDs.contains($0) }) else { throw ImportError.invalid("A selected player no longer exists.") }
        let resolvedIDs = preview.players.map { mapping[$0.id] ?? $0.id }
        guard Set(resolvedIDs).count == resolvedIDs.count else { throw ImportError.invalid("Two imported identities cannot map to the same player.") }
        var players = existingPlayers
        let ownerID = preview.players.first(where: \.isOwner).map { mapping[$0.id] ?? $0.id }
        if ownerID != nil { for i in players.indices { players[i].isOwner = false } }
        for candidate in preview.players {
            let resolved = mapping[candidate.id] ?? candidate.id
            if let index = players.firstIndex(where: { $0.id == resolved }) {
                if resolved == ownerID { players[index].isOwner = true }
            } else {
                var player = candidate.proposedPlayer; player.isOwner = resolved == ownerID
                players.append(player)
            }
        }
        var matches = preview.matches
        for i in matches.indices {
            for p in matches[i].participants.indices {
                if let id = matches[i].participants[p].playerID { matches[i].participants[p].playerID = mapping[id] ?? id }
            }
            if confirmYear { matches[i].importMetadata?.yearConfirmed = true }
            if matches[i].importMetadata != nil {
                let updatedFingerprint = fingerprint(matches[i])
                matches[i].importMetadata?.fingerprint = updatedFingerprint
            }
        }
        return HistoryImportBatch(players: players, matches: matches, preservesUnreferencedPlayers: preview.preservesWholeRoster)
    }

    static func export(players: [Player], matches: [CompletedMatch], format: HistoryImportFormat = .json) throws -> Data {
        _ = try validate(players: players, matches: matches)
        if format == .json { return try encoder().encode(Portable(players: players, matches: matches)) }
        // RFC 4180 records. Scalar columns allow spreadsheets to inspect the archive;
        // payload_json retains every identity, provenance assertion and point event losslessly.
        var rows = [["record_type", "id", "name", "date", "team_a", "team_b", "outcome", "sets", "payload_json"]]
        for player in players {
            rows.append(["player", player.id.uuidString, player.displayName, "", "", "", "", "", String(decoding: try encoder().encode(player), as: UTF8.self)])
        }
        for match in matches {
            rows.append(["match", match.id.uuidString, "", ISO8601DateFormatter().string(from: match.completedAt), match.teamAName, match.teamBName, match.outcome.rawValue, match.sets.map { "\($0.teamAGames)-\($0.teamBGames)" }.joined(separator: ";"), String(decoding: try encoder().encode(match), as: UTF8.self)])
        }
        return Data(rows.map { $0.map { csvQuote($0) }.joined(separator: ",") }.joined(separator: "\r\n").utf8)
    }

    static func fingerprint(_ match: CompletedMatch) -> String {
        let a = match.participants.filter { $0.team == .teamA }.compactMap(\.playerID).map(\.uuidString).sorted().joined(separator: ",")
        let b = match.participants.filter { $0.team == .teamB }.compactMap(\.playerID).map(\.uuidString).sorted().joined(separator: ",")
        let forwardScores = match.sets.map { "\($0.teamAGames):\($0.teamBGames)" }.joined(separator: ",")
        let reverseScores = match.sets.map { "\($0.teamBGames):\($0.teamAGames)" }.joined(separator: ",")
        // Canonical team orientation makes A/B swapped exports the same result.
        let guestsA = match.participants.filter { $0.playerID == nil && $0.team == .teamA }.map(\.name).sorted().joined(separator: ",")
        let guestsB = match.participants.filter { $0.playerID == nil && $0.team == .teamB }.map(\.name).sorted().joined(separator: ",")
        let reversedOutcome: MatchOutcome = match.outcome == .teamA ? .teamB : match.outcome == .teamB ? .teamA : match.outcome
        let forward = "\(a)|\(guestsA)|\(b)|\(guestsB)|\(forwardScores)|\(match.teamASets):\(match.teamBSets)|\(match.teamAGames):\(match.teamBGames)|\(match.outcome.rawValue)"
        let reverse = "\(b)|\(guestsB)|\(a)|\(guestsA)|\(reverseScores)|\(match.teamBSets):\(match.teamASets)|\(match.teamBGames):\(match.teamAGames)|\(reversedOutcome.rawValue)"
        // Weak legacy summaries cannot establish content identity: two real matches
        // may share the same fallback date and incomplete score. Preserve their UUIDs.
        let identityScope = match.participants.count == 4 && Set(match.participants.compactMap(\.playerID)).count == 4
            ? "" : match.id.uuidString
        return digest("\(identityScope)|\(match.completedAt.timeIntervalSince1970)|\(match.status.rawValue)|" + min(forward, reverse))
    }

    private static func validate(players: [Player], matches: [CompletedMatch]) throws -> HistoryImportPreview {
        guard Set(players.map(\.id)).count == players.count, players.filter(\.isOwner).count <= 1,
              players.allSatisfy({ !$0.firstName.isEmpty }), Set(matches.map(\.id)).count == matches.count else { throw ImportError.invalid("Duplicate identities or invalid player registry.") }
        let ids = Set(players.map(\.id))
        for match in matches {
            guard match.validationErrors.isEmpty else { throw ImportError.invalid(match.validationErrors.joined(separator: "\n")) }
            guard match.participants.compactMap(\.playerID).allSatisfy(ids.contains) else { throw ImportError.invalid("A match refers to a player missing from the import registry.") }
        }
        let candidates = players.map { HistoryImportPlayer(name: $0.displayName, isOwner: $0.isOwner, proposedPlayer: $0) }
        var warnings: [String] = []
        if matches.contains(where: { $0.importMetadata?.yearAssumed == true && $0.importMetadata?.yearConfirmed == false }) { warnings.append("year_confirmation_required") }
        if matches.contains(where: { $0.importMetadata?.reviewFlags.contains("overlapping_displayed_time") == true && $0.importMetadata?.reviewFlags.contains("overlap_reviewed") == false }) { warnings.append("overlapping_displayed_time") }
        if matches.contains(where: { $0.importMetadata?.scoringModeKnown == false }) { warnings.append("scoring_mode_unknown") }
        if matches.contains(where: { $0.importMetadata?.reviewFlags.contains("nonstandard_set_result") == true }) { warnings.append("nonstandard_set_result") }
        return HistoryImportPreview(players: candidates, matches: matches, warnings: warnings)
    }

    private static func previewPlaytomic(_ root: [String: Any]) throws -> HistoryImportPreview {
        guard root["schema_version"] as? Int == 1,
              let sourcePlayers = root["players"] as? [[String: Any]], let records = root["matches"] as? [[String: Any]], records.count <= 10_000 else { throw ImportError.invalid("Invalid Playtomic history schema.") }
        var aliases: [String: Player] = [:]
        var players: [Player] = []
        for raw in sourcePlayers {
            guard let externalID = raw["id"] as? String, !externalID.isEmpty, aliases[externalID] == nil,
                  let name = raw["name"] as? String, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ImportError.invalid("Invalid or repeated source player identity.") }
            let components = name.split(separator: " ", maxSplits: 1).map(String.init)
            let player = Player(firstName: components[0], lastName: components.dropFirst().first ?? "", isOwner: raw["is_owner"] as? Bool ?? false)
            aliases[externalID] = player; players.append(player)
        }
        var matches: [CompletedMatch] = []
        var warnings = root["notes"] as? [String] ?? []
        var intervals: [(Date, Date)] = []
        for (index, raw) in records.enumerated() {
            guard let date = raw["date"] as? String,
                  let teamA = raw["team_a"] as? [[String: Any]], let teamB = raw["team_b"] as? [[String: Any]],
                  teamA.count == 2, teamB.count == 2,
                  let rawSets = raw["sets"] as? [[String: Any]] else { throw ImportError.invalid("Invalid match at row \(index + 1).") }
            let zone = raw["timezone_assumed"] as? String
            guard let timezone = zone.flatMap(TimeZone.init(identifier:)) else { throw ImportError.invalid("Missing or invalid source timezone at row \(index + 1).") }
            let start = raw["displayed_start"] as? String
            let end = raw["displayed_end"] as? String
            let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.calendar = Calendar(identifier: .gregorian); formatter.timeZone = timezone; formatter.isLenient = false; formatter.dateFormat = "yyyy-MM-dd HH:mm"
            guard let displayedDate = formatter.date(from: date + " " + (start ?? "12:00")) else { throw ImportError.invalid("Invalid source date at row \(index + 1).") }
            var participants: [MatchParticipant] = []
            var levels: [String: Double] = [:]
            for (team, entries) in [(Team.teamA, teamA), (.teamB, teamB)] {
                for entry in entries {
                    guard let id = entry["player_id"] as? String, let player = aliases[id] else { throw ImportError.invalid("Unknown participant at row \(index + 1).") }
                    participants.append(MatchParticipant(playerID: player.id, name: player.displayName, team: team))
                    if let level = entry["displayed_level"] as? Double { guard level.isFinite && level >= 0 else { throw ImportError.invalid("Invalid external level.") }; levels[id] = level }
                }
            }
            var sets: [SetResult] = []
            for set in rawSets {
                guard let a = set["team_a_games"] as? Int, let b = set["team_b_games"] as? Int, a >= 0, b >= 0 else { throw ImportError.invalid("Invalid score at row \(index + 1).") }
                sets.append(SetResult(teamAGames: a, teamBGames: b))
            }
            let outcome: MatchOutcome
            switch raw["winner"] as? String { case "A": outcome = .teamA; case "B": outcome = .teamB; case "draw": outcome = .draw; case nil: outcome = .unknown; default: throw ImportError.invalid("Unknown winner at row \(index + 1).") }
            let displayedEnd: Date?
            if let end {
                guard let parsed = formatter.date(from: date + " " + end), parsed > displayedDate else { throw ImportError.invalid("Invalid displayed end time at row \(index + 1).") }
                displayedEnd = parsed
            } else { displayedEnd = nil }
            let source = raw["source"] as? String ?? "playtomic_history"
            let key = raw["local_import_key"] as? String
            let mode = (raw["scoring_mode"] as? String).flatMap(ScoringMode.init(rawValue:))
            if let providedMode = raw["scoring_mode"] as? String, mode == nil { throw ImportError.invalid("Unsupported source scoring mode: \(providedMode)") }
            if let points = raw["point_events"], !(points is NSNull) { throw ImportError.invalid("Source point events require a native StarPoint history export.") }
            var metadata = MatchImportMetadata(source: source, importKey: key, fingerprint: "", rawRecordJSON: String(decoding: try JSONSerialization.data(withJSONObject: raw, options: [.sortedKeys]), as: UTF8.self), yearAssumed: raw["year_assumed"] as? Bool ?? false, yearConfirmed: !(raw["year_assumed"] as? Bool ?? false), displayedStart: start, displayedEnd: end, timezone: zone, sourceImages: raw["source_images"] as? [String] ?? [], reviewFlags: raw["review_flags"] as? [String] ?? [], externalLevels: levels, scoringModeKnown: mode != nil, importedAt: Date(), preservesSourceScores: true)
            if mode == nil { metadata.reviewFlags.append("scoring_mode_unknown") }
            if start == nil { metadata.reviewFlags.append("displayed_start_unknown") }
            if sets.contains(where: { !$0.isComplete(under: .standard) }) { metadata.reviewFlags.append("nonstandard_set_result") }
            let reportedA = sets.filter { $0.winner == .teamA }.count
            let reportedB = sets.filter { $0.winner == .teamB }.count
            if (outcome == .teamA && reportedA < reportedB) || (outcome == .teamB && reportedB < reportedA) { metadata.reviewFlags.append("outcome_score_disagreement") }
            if outcome == .unknown { metadata.reviewFlags.append("outcome_unknown") }
            let aNames = participants.filter { $0.team == .teamA }.map(\.name)
            let bNames = participants.filter { $0.team == .teamB }.map(\.name)
            let duration = raw["actual_duration_minutes"] as? Double
            if let duration, !duration.isFinite || duration < 0 { throw ImportError.invalid("Invalid actual duration.") }
            var match = CompletedMatch(id: identity("\(source):\(key ?? digest(metadata.rawRecordJSON))"), completedAt: displayedDate, teamAName: aNames.joined(separator: " / "), teamBName: bNames.joined(separator: " / "), teamAPlayers: TeamPlayers(playerOneName: aNames[0], playerTwoName: aNames[1]), teamBPlayers: TeamPlayers(playerOneName: bNames[0], playerTwoName: bNames[1]), teamASets: sets.filter { $0.winner == .teamA }.count, teamBSets: sets.filter { $0.winner == .teamB }.count, teamAGames: 0, teamBGames: 0, scoringMode: mode ?? .starPoint, participants: participants, outcome: outcome, outcomeIsExplicit: true, source: .imported, granularity: sets.isEmpty ? .outcome : .sets, sets: sets, duration: duration.map { $0 * 60 }, importMetadata: metadata)
            // completedAt is a sorting anchor only; actual end/start and duration remain unknown.
            let importedFingerprint = fingerprint(match)
            match.importMetadata?.fingerprint = importedFingerprint
            matches.append(match)
            intervals.append((displayedDate, displayedEnd ?? displayedDate))
        }
        for i in matches.indices {
            for j in matches.indices where j > i {
                if intervals[i].0 < intervals[j].1 && intervals[j].0 < intervals[i].1 {
                    for k in [i, j] where !(matches[k].importMetadata?.reviewFlags.contains("overlapping_displayed_time") ?? false) { matches[k].importMetadata?.reviewFlags.append("overlapping_displayed_time") }
                }
            }
        }
        if matches.contains(where: { $0.importMetadata?.yearAssumed == true }) { warnings.append("year_confirmation_required") }
        if matches.contains(where: { $0.importMetadata?.reviewFlags.contains("overlapping_displayed_time") == true }) { warnings.append("overlapping_displayed_time") }
        if matches.contains(where: { $0.importMetadata?.reviewFlags.contains("nonstandard_set_result") == true }) { warnings.append("nonstandard_set_result") }
        var preview = try validate(players: players, matches: matches); preview.warnings = Array(Set(preview.warnings + warnings)).sorted(); preview.preservesWholeRoster = false; return preview
    }

    private static func csvQuote(_ value: String) -> String { "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
    private static func previewCSV(_ data: Data) throws -> HistoryImportPreview {
        guard let text = String(data: data, encoding: .utf8) else { throw ImportError.invalid("CSV must be UTF-8.") }
        let rows = try csvRows(text)
        guard let header = rows.first, header == ["record_type", "id", "name", "date", "team_a", "team_b", "outcome", "sets", "payload_json"] else { throw ImportError.invalid("Unsupported CSV columns. Use a StarPoint history CSV export.") }
        var players: [Player] = []; var matches: [CompletedMatch] = []
        for row in rows.dropFirst() where !row.allSatisfy(\.isEmpty) {
            guard row.count == header.count else { throw ImportError.invalid("CSV row has an incorrect column count.") }
            let payload = Data(row[8].utf8)
            switch row[0] {
            case "player": players.append(try JSONDecoder().decode(Player.self, from: payload))
            case "match": matches.append(try JSONDecoder().decode(CompletedMatch.self, from: payload))
            default: throw ImportError.invalid("Unknown CSV record type.")
            }
        }
        return try validate(players: players, matches: matches)
    }
    private static func csvRows(_ text: String) throws -> [[String]] {
        let chars = Array(text); var rows: [[String]] = []; var row: [String] = []; var field = ""; var quoted = false; var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == "\"" {
                if quoted && i + 1 < chars.count && chars[i + 1] == "\"" { field.append("\""); i += 1 }
                else { quoted.toggle() }
            } else if c == "," && !quoted { row.append(field); field = "" }
            else if (c == "\n" || c == "\r\n" || c == "\r") && !quoted { row.append(field); rows.append(row); row = []; field = "" }
            else { field.append(c) }
            i += 1
        }
        guard !quoted else { throw ImportError.invalid("CSV contains an unclosed quoted field.") }
        if !row.isEmpty || !field.isEmpty { row.append(field); rows.append(row) }
        return rows
    }
}
