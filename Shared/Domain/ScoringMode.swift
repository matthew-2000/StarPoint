import Foundation

enum ScoringMode: String, CaseIterable, Codable, Equatable, Hashable {
    case starPoint
    case advantage
    case goldenPoint

    var displayName: String {
        switch self {
        case .starPoint:
            "Star Point"
        case .advantage:
            "Advantage"
        case .goldenPoint:
            "Golden Point"
        }
    }
}
