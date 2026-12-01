import SwiftUI

/// StarPoint's ink/lime identity adapted to the always-dark Watch canvas.
enum WatchStyle {
    static let ink = Color(red: 0.025, green: 0.10, blue: 0.11)
    static let lime = Color(red: 0.80, green: 0.96, blue: 0.29)
    static let coral = Color(red: 1.0, green: 0.58, blue: 0.36)
    static let surface = Color(red: 0.10, green: 0.20, blue: 0.21)

    static func teamColor(_ team: Team) -> Color {
        team == .teamA ? lime : coral
    }
}

struct WatchPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(WatchStyle.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(WatchStyle.lime.opacity(configuration.isPressed ? 0.7 : 1), in: Capsule())
    }
}
