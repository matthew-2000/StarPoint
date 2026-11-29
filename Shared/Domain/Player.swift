import Foundation

enum PlayingSide: String, Codable, CaseIterable {
    case left, right, both, unknown
}

/// Identity belongs to the local registry. Match participants retain a historical name snapshot.
struct Player: Codable, Equatable, Identifiable {
    var id: UUID
    var firstName: String
    var lastName: String
    var nickname: String
    var preferredSide: PlayingSide
    var notes: String
    var createdAt: Date
    var isArchived: Bool
    var isOwner: Bool

    init(id: UUID = UUID(), firstName: String, lastName: String = "", nickname: String = "", preferredSide: PlayingSide = .unknown, notes: String = "", createdAt: Date = Date(), isArchived: Bool = false, isOwner: Bool = false) {
        self.id = id
        self.firstName = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.lastName = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.nickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        self.preferredSide = preferredSide
        self.notes = notes
        self.createdAt = createdAt
        self.isArchived = isArchived
        self.isOwner = isOwner
    }

    var displayName: String {
        if !nickname.isEmpty { return nickname }
        return [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
    }

    var initials: String {
        let words = displayName.split(separator: " ")
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}

struct MatchParticipant: Codable, Equatable, Identifiable {
    var id: UUID
    var playerID: UUID?
    var name: String
    var team: Team
    var side: PlayingSide

    init(id: UUID = UUID(), playerID: UUID? = nil, name: String, team: Team, side: PlayingSide = .unknown) {
        self.id = id
        self.playerID = playerID
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.team = team
        self.side = side
    }
}
