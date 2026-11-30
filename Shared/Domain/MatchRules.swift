import Foundation

struct MatchRules: Codable, Equatable {
    var gamesPerSet: Int
    var setsToWin: Int
    var tieBreakAt: Int
    var tieBreakTarget: Int

    static let standard = MatchRules()

    init(gamesPerSet: Int = 6, setsToWin: Int = 2, tieBreakAt: Int = 6, tieBreakTarget: Int = 7) {
        self.gamesPerSet = min(max(gamesPerSet, 1), 12)
        self.setsToWin = min(max(setsToWin, 1), 5)
        self.tieBreakAt = max(self.gamesPerSet, min(tieBreakAt, 20))
        self.tieBreakTarget = min(max(tieBreakTarget, 2), 21)
    }

    var isValid: Bool {
        (1...12).contains(gamesPerSet) && (1...5).contains(setsToWin)
            && (gamesPerSet...20).contains(tieBreakAt) && (2...21).contains(tieBreakTarget)
    }
}

struct SetResult: Codable, Equatable, Identifiable {
    var id: UUID
    var teamAGames: Int
    var teamBGames: Int
    var teamATieBreakPoints: Int?
    var teamBTieBreakPoints: Int?

    init(id: UUID = UUID(), teamAGames: Int, teamBGames: Int, teamATieBreakPoints: Int? = nil, teamBTieBreakPoints: Int? = nil) {
        self.id = id
        self.teamAGames = teamAGames
        self.teamBGames = teamBGames
        self.teamATieBreakPoints = teamATieBreakPoints
        self.teamBTieBreakPoints = teamBTieBreakPoints
    }

    var winner: Team? {
        guard teamAGames != teamBGames else { return nil }
        return teamAGames > teamBGames ? .teamA : .teamB
    }

    func isComplete(under rules: MatchRules) -> Bool {
        guard teamAGames >= 0, teamBGames >= 0 else { return false }
        let high = max(teamAGames, teamBGames)
        let low = min(teamAGames, teamBGames)
        let ordinary = high >= rules.gamesPerSet && high - low == 2
            && high <= rules.tieBreakAt + 1 && low < rules.tieBreakAt
        let early = high == rules.gamesPerSet && high - low >= 2
        let tieBreak = high == rules.tieBreakAt + 1 && low == rules.tieBreakAt
        return ordinary || early || tieBreak
    }
}

enum MatchOutcome: String, Codable, CaseIterable {
    case teamA, teamB, draw, unknown
    var winner: Team? {
        switch self { case .teamA: .teamA; case .teamB: .teamB; default: nil }
    }
}

enum MatchSource: String, Codable, CaseIterable { case watch, manual, legacy, imported }
enum MatchGranularity: String, Codable, CaseIterable { case outcome, sets, points }

struct PointEvent: Codable, Equatable, Identifiable {
    var id: UUID
    var sequence: Int
    var timestamp: Date
    var team: Team
    var setNumber: Int
    var gameNumber: Int
    var isTieBreak: Bool
    var isDecidingPoint: Bool

    init(id: UUID = UUID(), sequence: Int, timestamp: Date = Date(), team: Team, setNumber: Int = 1, gameNumber: Int = 1, isTieBreak: Bool = false, isDecidingPoint: Bool = false) {
        self.id = id
        self.sequence = sequence
        self.timestamp = timestamp
        self.team = team
        self.setNumber = setNumber
        self.gameNumber = gameNumber
        self.isTieBreak = isTieBreak
        self.isDecidingPoint = isDecidingPoint
    }
}
