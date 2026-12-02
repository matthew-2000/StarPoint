import Foundation

/// Historical match record. Unknown legacy fields stay unknown; names are historical snapshots.
struct CompletedMatch: Codable, Equatable, Identifiable {
    var id: UUID
    var completedAt: Date
    var teamAName: String
    var teamBName: String
    var teamAPlayers: TeamPlayers
    var teamBPlayers: TeamPlayers
    var teamASets: Int
    var teamBSets: Int
    var teamAGames: Int
    var teamBGames: Int
    var scoringMode: ScoringMode
    var participants: [MatchParticipant]
    var rules: MatchRules
    var status: MatchStatus
    var outcome: MatchOutcome
    var outcomeIsExplicit: Bool
    var source: MatchSource
    var granularity: MatchGranularity
    var sets: [SetResult]
    var events: [PointEvent]
    var startedAt: Date?
    var duration: TimeInterval?
    var venue: String
    var notes: String
    var updatedAt: Date
    var importMetadata: MatchImportMetadata?

    init(id: UUID = UUID(), completedAt: Date = Date(), teamAName: String, teamBName: String, teamAPlayers: TeamPlayers = .empty, teamBPlayers: TeamPlayers = .empty, teamASets: Int, teamBSets: Int, teamAGames: Int, teamBGames: Int, scoringMode: ScoringMode, participants: [MatchParticipant] = [], rules: MatchRules = .standard, status: MatchStatus = .complete, outcome: MatchOutcome = .unknown, outcomeIsExplicit: Bool = false, source: MatchSource = .legacy, granularity: MatchGranularity = .outcome, sets: [SetResult] = [], events: [PointEvent] = [], startedAt: Date? = nil, duration: TimeInterval? = nil, venue: String = "", notes: String = "", updatedAt: Date = Date(), importMetadata: MatchImportMetadata? = nil) {
        self.id = id; self.completedAt = completedAt
        self.teamAName = teamAName; self.teamBName = teamBName
        self.teamAPlayers = teamAPlayers.normalized; self.teamBPlayers = teamBPlayers.normalized
        self.teamASets = teamASets; self.teamBSets = teamBSets
        self.teamAGames = teamAGames; self.teamBGames = teamBGames
        self.scoringMode = scoringMode; self.participants = participants; self.rules = rules
        self.status = status; self.outcome = outcome; self.outcomeIsExplicit = outcomeIsExplicit
        self.source = source; self.granularity = granularity
        self.sets = sets; self.events = events; self.startedAt = startedAt; self.duration = duration
        self.venue = venue; self.notes = notes; self.updatedAt = updatedAt; self.importMetadata = importMetadata
    }

    init(match: Match, completedAt: Date = Date()) {
        let finished = match.status == .complete && max(match.teamA.sets, match.teamB.sets) >= match.rules.setsToWin
        // A finished match ends on its winning point, however long the Watch waits before saving.
        let outcome: MatchOutcome = finished
            ? (match.teamA.sets >= match.rules.setsToWin ? .teamA : match.teamB.sets >= match.rules.setsToWin ? .teamB : .unknown)
            : .unknown
        self.init(id: match.id, completedAt: completedAt, teamAName: match.teamAName, teamBName: match.teamBName,
            teamAPlayers: match.teamAPlayers, teamBPlayers: match.teamBPlayers,
            teamASets: match.teamA.sets, teamBSets: match.teamB.sets,
            teamAGames: match.teamA.games, teamBGames: match.teamB.games, scoringMode: match.scoringMode,
            participants: match.participants, rules: match.rules, status: finished ? .complete : .interrupted,
            outcome: outcome, source: .watch, granularity: match.eventHistoryComplete ? .points : .outcome,
            sets: match.setResults, events: match.events, startedAt: match.eventHistoryComplete ? match.startedAt : nil,
            duration: match.eventHistoryComplete ? max(0, (finished ? match.events.last?.timestamp ?? completedAt : completedAt).timeIntervalSince(match.startedAt)) : nil, venue: match.venue, notes: match.notes, updatedAt: completedAt)
    }

    var usesReportedSetScores: Bool { importMetadata?.preservesSourceScores == true }

    var inferredOutcome: MatchOutcome {
        let a = sets.filter { $0.isComplete(under: rules) && $0.winner == .teamA }.count
        let b = sets.filter { $0.isComplete(under: rules) && $0.winner == .teamB }.count
        if a >= rules.setsToWin && b < rules.setsToWin { return .teamA }
        if b >= rules.setsToWin && a < rules.setsToWin { return .teamB }
        return .unknown
    }

    var validationErrors: [String] {
        var errors: [String] = []
        if !rules.isValid { errors.append("Invalid match rules") }
        if Set(participants.map(\.id)).count != participants.count { errors.append("Participant identities must be unique") }
        if Set(sets.map(\.id)).count != sets.count { errors.append("Set identities must be unique") }
        let ids = participants.compactMap(\.playerID)
        if Set(ids).count != ids.count { errors.append("A player cannot appear twice in a match") }
        if participants.filter({ $0.team == .teamA }).count > 2 || participants.filter({ $0.team == .teamB }).count > 2 { errors.append("A team can contain at most two players") }
        if [teamASets, teamBSets, teamAGames, teamBGames].contains(where: { $0 < 0 }) || sets.contains(where: { $0.teamAGames < 0 || $0.teamBGames < 0 }) { errors.append("Scores cannot be negative") }
        if let duration, !duration.isFinite || duration < 0 { errors.append("Invalid match duration") }
        if (status == .interrupted || status == .cancelled || status == .planned || status == .active), outcome != .unknown { errors.append("Only completed matches can have an outcome") }
        if !outcomeIsExplicit, status == .complete, source != .legacy, outcome != inferredOutcome { errors.append("The outcome does not match the set results") }
        if status == .complete, !outcomeIsExplicit, source != .legacy, sets.contains(where: { !$0.isComplete(under: rules) }) { errors.append("A completed set has an invalid result") }
        if !sets.isEmpty {
            let a = sets.filter { (usesReportedSetScores || $0.isComplete(under: rules)) && $0.winner == .teamA }.count
            let b = sets.filter { (usesReportedSetScores || $0.isComplete(under: rules)) && $0.winner == .teamB }.count
            if teamASets != a || teamBSets != b { errors.append("Set totals do not match the recorded sets") }
            if !outcomeIsExplicit, a >= rules.setsToWin && b >= rules.setsToWin { errors.append("Both teams cannot win the match") }
        }
        if granularity == .points && source != .watch { errors.append("Only Watch recordings can claim point history") }
        if !events.isEmpty {
            if Set(events.map(\.id)).count != events.count || events.map(\.sequence) != Array(1...events.count) {
                errors.append("Point events must have unique identities and consecutive sequence numbers")
            }
        }
        if granularity == .points, source == .watch, rules.isValid {
            var recording = Match.new(teamAName: teamAName, teamBName: teamBName, scoringMode: scoringMode,
                teamAPlayers: teamAPlayers, teamBPlayers: teamBPlayers, rules: rules, participants: participants)
            recording.events = events
            let reconstructed = ScoreEngine.replay(recording)
            if reconstructed.events != events { errors.append("Point history has inconsistent context or events after the winning point") }
            if reconstructed.teamA.sets != teamASets || reconstructed.teamB.sets != teamBSets
                || reconstructed.teamA.games != teamAGames || reconstructed.teamB.games != teamBGames
                || reconstructed.setResults != sets { errors.append("The score does not match the point history") }
            if (status == .complete) != (reconstructed.status == .complete) { errors.append("Match status does not match the point history") }
            if outcomeIsExplicit { errors.append("Point recordings must use the rules-derived outcome") }
            if status == .complete {
                let expected: MatchOutcome = reconstructed.teamA.sets >= rules.setsToWin ? .teamA : .teamB
                if outcome != expected { errors.append("The outcome does not match the point history") }
            }
        }
        return errors
    }

    /// A result correction intentionally replaces point-level authority, never silently retains an incompatible timeline.
    mutating func applyManualResult(sets: [SetResult], outcome: MatchOutcome, status: MatchStatus, explicitOutcome: Bool = true) {
        self.sets = sets
        self.importMetadata?.preservesSourceScores = false
        self.outcome = status == .complete ? outcome : .unknown
        self.status = status
        self.outcomeIsExplicit = explicitOutcome
        self.events = []
        self.source = .manual
        self.granularity = sets.isEmpty ? .outcome : .sets
        self.teamASets = sets.filter { $0.isComplete(under: rules) && $0.winner == .teamA }.count
        self.teamBSets = sets.filter { $0.isComplete(under: rules) && $0.winner == .teamB }.count
        self.teamAGames = 0
        self.teamBGames = 0
        self.updatedAt = Date()
    }

    private enum CodingKeys: String, CodingKey {
        case id, completedAt, teamAName, teamBName, teamAPlayers, teamBPlayers, teamASets, teamBSets, teamAGames, teamBGames, scoringMode
        case participants, rules, status, outcome, outcomeIsExplicit, source, granularity, sets, events, startedAt, duration, venue, notes, updatedAt, importMetadata
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt) ?? Date(timeIntervalSince1970: 0)
        self.init(id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(), completedAt: completedAt,
            teamAName: try c.decodeIfPresent(String.self, forKey: .teamAName) ?? "Team A",
            teamBName: try c.decodeIfPresent(String.self, forKey: .teamBName) ?? "Team B",
            teamAPlayers: try c.decodeIfPresent(TeamPlayers.self, forKey: .teamAPlayers) ?? .empty,
            teamBPlayers: try c.decodeIfPresent(TeamPlayers.self, forKey: .teamBPlayers) ?? .empty,
            teamASets: try c.decodeIfPresent(Int.self, forKey: .teamASets) ?? 0,
            teamBSets: try c.decodeIfPresent(Int.self, forKey: .teamBSets) ?? 0,
            teamAGames: try c.decodeIfPresent(Int.self, forKey: .teamAGames) ?? 0,
            teamBGames: try c.decodeIfPresent(Int.self, forKey: .teamBGames) ?? 0,
            scoringMode: try c.decodeIfPresent(ScoringMode.self, forKey: .scoringMode) ?? .starPoint,
            participants: try c.decodeIfPresent([MatchParticipant].self, forKey: .participants) ?? [],
            rules: try c.decodeIfPresent(MatchRules.self, forKey: .rules) ?? .standard,
            status: try c.decodeIfPresent(MatchStatus.self, forKey: .status) ?? .complete,
            outcome: try c.decodeIfPresent(MatchOutcome.self, forKey: .outcome) ?? .unknown,
            outcomeIsExplicit: try c.decodeIfPresent(Bool.self, forKey: .outcomeIsExplicit) ?? false,
            source: try c.decodeIfPresent(MatchSource.self, forKey: .source) ?? .legacy,
            granularity: try c.decodeIfPresent(MatchGranularity.self, forKey: .granularity) ?? .outcome,
            sets: try c.decodeIfPresent([SetResult].self, forKey: .sets) ?? [],
            events: try c.decodeIfPresent([PointEvent].self, forKey: .events) ?? [],
            startedAt: try c.decodeIfPresent(Date.self, forKey: .startedAt),
            duration: try c.decodeIfPresent(TimeInterval.self, forKey: .duration),
            venue: try c.decodeIfPresent(String.self, forKey: .venue) ?? "",
            notes: try c.decodeIfPresent(String.self, forKey: .notes) ?? "",
            updatedAt: try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? completedAt,
            importMetadata: try c.decodeIfPresent(MatchImportMetadata.self, forKey: .importMetadata))
    }
}
