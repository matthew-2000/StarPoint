import Foundation

struct StatisticsFilter: Equatable {
    var fromDate: Date? = nil
    var toDate: Date? = nil
    var partnerID: UUID? = nil
    var opponentID: UUID? = nil
    var scoringMode: ScoringMode? = nil
    var granularity: MatchGranularity? = nil
    var source: MatchSource? = nil
}

struct PlayerStatistics: Equatable {
    var played = 0
    var wins = 0
    var losses = 0
    var draws = 0
    var interrupted = 0
    var completed = 0
    var setsWon = 0
    var setsLost = 0
    var gamesWon = 0
    var gamesLost = 0
    var pointsWon = 0
    var pointsLost = 0
    var setMatchCount = 0
    var gameMatchCount = 0
    var pointMatchCount = 0
    var durationMatchCount = 0
    var totalDuration: TimeInterval = 0
    var minimumDuration: TimeInterval? = nil
    var maximumDuration: TimeInterval? = nil
    var recentForm: [MatchOutcome] = []
    var currentWinStreak = 0
    var bestWinStreak = 0
    var bestLossStreak = 0
    var bestPointStreak = 0
    var decidingPointsWon = 0
    var decidingPointsPlayed = 0
    var firstSetsWon = 0
    var firstSetsPlayed = 0
    var comebackWins = 0
    var straightSetWins = 0
    var tieBreaksWon = 0
    var tieBreaksPlayed = 0
    var matchIDs: [UUID] = []

    /// Only explicit, completed outcomes enter this denominator.
    var decided: Int { wins + losses + draws }
    var winRate: Double? { Self.ratio(wins, decided) }
    var setWinRate: Double? { Self.ratio(setsWon, setsWon + setsLost) }
    var gameWinRate: Double? { Self.ratio(gamesWon, gamesWon + gamesLost) }
    var pointWinRate: Double? { Self.ratio(pointsWon, pointsWon + pointsLost) }
    var averageDuration: TimeInterval? { durationMatchCount > 0 ? totalDuration / Double(durationMatchCount) : nil }
    var winLossRatio: Double? { losses > 0 ? Double(wins) / Double(losses) : nil }
    private static func ratio(_ numerator: Int, _ denominator: Int) -> Double? {
        denominator > 0 ? Double(numerator) / Double(denominator) : nil
    }
}

struct RelationshipStatistics: Identifiable {
    var playerID: UUID
    var statistics: PlayerStatistics
    var id: UUID { playerID }
    var played: Int { statistics.played }
    var wins: Int { statistics.wins }
    var losses: Int { statistics.losses }
    var winRate: Double? { statistics.winRate }
}

struct PlayerStanding: Identifiable {
    var player: Player
    var statistics: PlayerStatistics
    var id: UUID { player.id }
}

struct PairStatistics: Identifiable {
    var playerIDs: [UUID]
    var statistics: PlayerStatistics
    var id: String { playerIDs.map(\.uuidString).joined(separator: ":") }
}

struct PerformancePeriod: Identifiable {
    var date: Date
    var statistics: PlayerStatistics
    var id: Date { date }
    var played: Int { statistics.played }
    var wins: Int { statistics.wins }
    var winRate: Double? { statistics.winRate }
}

enum StatisticsEngine {
    /// Resolve repeated deliveries before applying any filters, so an old version
    /// cannot reappear when a corrected version no longer matches the filter.
    static func uniqueMatches(_ matches: [CompletedMatch]) -> [CompletedMatch] {
        var byID: [UUID: CompletedMatch] = [:]
        for match in matches {
            if let existing = byID[match.id], existing.updatedAt >= match.updatedAt { continue }
            byID[match.id] = match
        }
        return byID.values.sorted {
            if $0.completedAt == $1.completedAt { return $0.id.uuidString < $1.id.uuidString }
            return $0.completedAt < $1.completedAt
        }
    }

    static func matches(playerID: UUID, matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter()) -> [CompletedMatch] {
        uniqueMatches(matches).filter { match in
            guard match.status == .complete || match.status == .interrupted,
                  let team = team(for: playerID, in: match) else { return false }
            if let from = filter.fromDate, match.completedAt < from { return false }
            if let to = filter.toDate, match.completedAt > to { return false }
            if let mode = filter.scoringMode, match.importMetadata?.scoringModeKnown == false || match.scoringMode != mode { return false }
            if let granularity = filter.granularity, match.granularity != granularity { return false }
            if let source = filter.source, match.source != source { return false }
            if let partner = filter.partnerID {
                guard partner != playerID, Self.team(for: partner, in: match) == team else { return false }
            }
            if let opponent = filter.opponentID {
                guard let opponentTeam = Self.team(for: opponent, in: match), opponentTeam != team else { return false }
            }
            return true
        }
    }

    static func team(for playerID: UUID, in match: CompletedMatch) -> Team? {
        let entries = match.participants.filter { $0.playerID == playerID }
        // Ambiguous identities never contribute to individual statistics.
        guard entries.count == 1 else { return nil }
        return entries[0].team
    }

    static func summary(playerID: UUID, matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter()) -> PlayerStatistics {
        let selected = self.matches(playerID: playerID, matches: matches, filter: filter)
        var result = PlayerStatistics()
        var winStreak = 0
        var lossStreak = 0
        for match in selected {
            guard let team = team(for: playerID, in: match) else { continue }
            let isA = team == .teamA
            result.played += 1
            result.matchIDs.append(match.id)
            let outcome = relativeOutcome(match, team: team)
            result.recentForm.append(outcome)
            if match.status == .interrupted { result.interrupted += 1 }
            if match.status == .complete { result.completed += 1 }
            switch outcome {
            case .teamA:
                result.wins += 1; winStreak += 1; lossStreak = 0
            case .teamB:
                result.losses += 1; lossStreak += 1; winStreak = 0
            case .draw:
                result.draws += 1; winStreak = 0; lossStreak = 0
            case .unknown:
                // Incomplete activity does not create or extend a winning run.
                winStreak = 0; lossStreak = 0
            }
            result.bestWinStreak = max(result.bestWinStreak, winStreak)
            result.bestLossStreak = max(result.bestLossStreak, lossStreak)
            if let duration = match.duration, duration.isFinite, duration >= 0 {
                result.durationMatchCount += 1
                result.totalDuration += duration
                result.minimumDuration = min(result.minimumDuration ?? duration, duration)
                result.maximumDuration = max(result.maximumDuration ?? duration, duration)
            }
            if match.granularity != .outcome || (match.source == .legacy && match.teamASets + match.teamBSets > 0) {
                result.setMatchCount += 1
                result.setsWon += isA ? match.teamASets : match.teamBSets
                result.setsLost += isA ? match.teamBSets : match.teamASets
            }
            // Legacy aggregate games are the last partial set, never full totals.
            if !match.sets.isEmpty || match.granularity == .points {
                result.gameMatchCount += 1
                if match.granularity == .points {
                    result.gamesWon += isA ? match.teamAGames : match.teamBGames
                    result.gamesLost += isA ? match.teamBGames : match.teamAGames
                }
                for set in match.sets {
                    let won = isA ? set.teamAGames : set.teamBGames
                    let lost = isA ? set.teamBGames : set.teamAGames
                    result.gamesWon += won
                    result.gamesLost += lost
                    if !match.usesReportedSetScores, set.isComplete(under: match.rules), max(set.teamAGames, set.teamBGames) == match.rules.tieBreakAt + 1,
                       min(set.teamAGames, set.teamBGames) == match.rules.tieBreakAt {
                        result.tieBreaksPlayed += 1
                        if won > lost { result.tieBreaksWon += 1 }
                    }
                }
                if let first = match.sets.first, (match.usesReportedSetScores ? first.winner != nil : first.isComplete(under: match.rules)) {
                    result.firstSetsPlayed += 1
                    let wonFirst = isA ? first.teamAGames > first.teamBGames : first.teamBGames > first.teamAGames
                    if wonFirst { result.firstSetsWon += 1 }
                    if !wonFirst && outcome == .teamA { result.comebackWins += 1 }
                }
                if !match.usesReportedSetScores, outcome == .teamA, (isA ? match.teamASets : match.teamBSets) >= match.rules.setsToWin,
                   (isA ? match.teamBSets : match.teamASets) == 0 { result.straightSetWins += 1 }
            }
            if match.granularity == .points, !match.events.isEmpty {
                result.pointMatchCount += 1
                var pointStreak = 0
                for event in match.events {
                    if event.team == team {
                        result.pointsWon += 1; pointStreak += 1
                    } else {
                        result.pointsLost += 1; pointStreak = 0
                    }
                    result.bestPointStreak = max(result.bestPointStreak, pointStreak)
                    if event.isDecidingPoint {
                        result.decidingPointsPlayed += 1
                        if event.team == team { result.decidingPointsWon += 1 }
                    }
                }
            }
        }
        result.currentWinStreak = winStreak
        result.recentForm = Array(result.recentForm.suffix(10))
        return result
    }

    static func relativeOutcome(_ match: CompletedMatch, team: Team) -> MatchOutcome {
        guard match.status == .complete else { return .unknown }
        switch match.outcome {
        case .teamA: return team == .teamA ? .teamA : .teamB
        case .teamB: return team == .teamB ? .teamA : .teamB
        case .draw: return .draw
        case .unknown: return .unknown
        }
    }

    static func partners(playerID: UUID, matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter()) -> [RelationshipStatistics] {
        relationships(playerID: playerID, matches: matches, filter: filter, asPartners: true)
    }

    static func opponents(playerID: UUID, matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter()) -> [RelationshipStatistics] {
        relationships(playerID: playerID, matches: matches, filter: filter, asPartners: false)
    }

    private static func relationships(playerID: UUID, matches: [CompletedMatch], filter: StatisticsFilter, asPartners: Bool) -> [RelationshipStatistics] {
        let selected = self.matches(playerID: playerID, matches: matches, filter: filter)
        var ids = Set<UUID>()
        for match in selected {
            guard let ownTeam = team(for: playerID, in: match) else { continue }
            for participant in match.participants {
                guard let other = participant.playerID, other != playerID,
                      (participant.team == ownTeam) == asPartners else { continue }
                ids.insert(other)
            }
        }
        return ids.map { other in
            var relationshipFilter = filter
            if asPartners { relationshipFilter.partnerID = other } else { relationshipFilter.opponentID = other }
            return RelationshipStatistics(playerID: other, statistics: summary(playerID: playerID, matches: selected, filter: relationshipFilter))
        }.sorted {
            if $0.played == $1.played { return $0.playerID.uuidString < $1.playerID.uuidString }
            return $0.played > $1.played
        }
    }

    static func leaderboard(players: [Player], matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter()) -> [PlayerStanding] {
        players.map { PlayerStanding(player: $0, statistics: summary(playerID: $0.id, matches: matches, filter: filter)) }
            .filter { $0.statistics.played > 0 }
            .sorted {
                if $0.statistics.wins != $1.statistics.wins { return $0.statistics.wins > $1.statistics.wins }
                if $0.statistics.winRate != $1.statistics.winRate { return ($0.statistics.winRate ?? 0) > ($1.statistics.winRate ?? 0) }
                return $0.player.id.uuidString < $1.player.id.uuidString
            }
    }

    static func pairs(matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter()) -> [PairStatistics] {
        var pairs: [String: [UUID]] = [:]
        for match in uniqueMatches(matches) {
            for side in [Team.teamA, .teamB] {
                let participants = match.participants.filter { $0.team == side }
                let ids = participants.compactMap(\.playerID).sorted { $0.uuidString < $1.uuidString }
                guard participants.count == 2, ids.count == 2, ids[0] != ids[1] else { continue }
                if let partner = filter.partnerID, !ids.contains(partner) { continue }
                pairs[ids.map(\.uuidString).joined(separator: ":")] = ids
            }
        }
        return pairs.values.map { ids in
            var pairFilter = filter
            pairFilter.partnerID = ids[1]
            let exactPairMatches = uniqueMatches(matches).filter { match in
                guard let ownTeam = team(for: ids[0], in: match) else { return false }
                let own = match.participants.filter { $0.team == ownTeam }
                return own.count == 2 && Set(own.compactMap(\.playerID)) == Set(ids)
            }
            return PairStatistics(playerIDs: ids, statistics: summary(playerID: ids[0], matches: exactPairMatches, filter: pairFilter))
        }.filter { $0.statistics.played > 0 }.sorted {
            if $0.statistics.wins == $1.statistics.wins { return $0.id < $1.id }
            return $0.statistics.wins > $1.statistics.wins
        }
    }

    static func headToHead(playerID: UUID, opponentID: UUID, matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter()) -> PlayerStatistics {
        var selectedFilter = filter
        selectedFilter.opponentID = opponentID
        return summary(playerID: playerID, matches: matches, filter: selectedFilter)
    }

    static func pairHeadToHead(playerIDs: [UUID], opponentIDs: [UUID], matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter()) -> PlayerStatistics {
        guard playerIDs.count == 2, opponentIDs.count == 2,
              Set(playerIDs).count == 2, Set(opponentIDs).count == 2,
              Set(playerIDs).isDisjoint(with: opponentIDs), let player = playerIDs.first else { return PlayerStatistics() }
        let selected = uniqueMatches(matches).filter { match in
            guard let ownTeam = team(for: player, in: match) else { return false }
            let own = match.participants.filter { $0.team == ownTeam }
            let opposing = match.participants.filter { $0.team != ownTeam }
            guard own.count == 2, opposing.count == 2 else { return false }
            let ownIDs = Set(own.compactMap(\.playerID))
            let opposingIDs = Set(opposing.compactMap(\.playerID))
            return ownIDs == Set(playerIDs) && opposingIDs == Set(opponentIDs)
        }
        return summary(playerID: player, matches: selected, filter: filter)
    }

    /// Calendar comparisons require reviewed chronology. Resolve corrections before
    /// excluding uncertain dates so an older confirmed duplicate cannot reappear.
    /// Descriptive totals continue to include those records.
    static func confirmedTrend(playerID: UUID, matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter(), calendar: Calendar = .current) -> [PerformancePeriod] {
        let confirmed = uniqueMatches(matches).filter { $0.importMetadata?.chronologyUncertain != true }
        return trend(playerID: playerID, matches: confirmed, filter: filter, calendar: calendar)
    }

    static func trend(playerID: UUID, matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter(), calendar: Calendar = .current) -> [PerformancePeriod] {
        let selected = self.matches(playerID: playerID, matches: matches, filter: filter)
        let grouped = Dictionary(grouping: selected) { calendar.dateInterval(of: .month, for: $0.completedAt)?.start ?? $0.completedAt }
        return grouped.keys.sorted().map { date in
            PerformancePeriod(date: date, statistics: summary(playerID: playerID, matches: grouped[date] ?? [], filter: filter))
        }
    }
}
