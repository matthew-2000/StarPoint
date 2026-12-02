import Foundation

/// Two identified players compared directly: matches where they faced each other
/// and matches where they shared a team. Both use stable player IDs only.
struct HeadToHeadSummary: Equatable {
    var firstID: UUID
    var secondID: UUID
    /// From the first player's perspective: wins are the first player's wins,
    /// losses are the second player's wins.
    var against: PlayerStatistics
    /// Results the two players obtained as partners.
    var together: PlayerStatistics
    /// Most recent matches where they faced each other, newest first.
    var recentAgainstIDs: [UUID]

    var firstWins: Int { against.wins }
    var secondWins: Int { against.losses }
    var hasMet: Bool { against.played > 0 || together.played > 0 }
}

extension StatisticsEngine {
    static func headToHeadSummary(firstID: UUID, secondID: UUID, matches: [CompletedMatch], filter: StatisticsFilter = StatisticsFilter(), recentLimit: Int = 5) -> HeadToHeadSummary {
        guard firstID != secondID else {
            return HeadToHeadSummary(firstID: firstID, secondID: secondID, against: PlayerStatistics(), together: PlayerStatistics(), recentAgainstIDs: [])
        }
        var againstFilter = filter
        againstFilter.partnerID = nil
        againstFilter.opponentID = secondID
        var togetherFilter = filter
        togetherFilter.opponentID = nil
        togetherFilter.partnerID = secondID
        let against = summary(playerID: firstID, matches: matches, filter: againstFilter)
        let together = summary(playerID: firstID, matches: matches, filter: togetherFilter)
        // Summary IDs follow chronological order; recent means newest first.
        let recent = Array(against.matchIDs.reversed().prefix(max(0, recentLimit)))
        return HeadToHeadSummary(firstID: firstID, secondID: secondID, against: against, together: together, recentAgainstIDs: recent)
    }
}
