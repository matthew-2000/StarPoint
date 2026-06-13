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
}
