import SwiftUI

/// Watch names for the shared night-court tokens in `Theme`.
enum WatchStyle {
    static let ink = Theme.night
    static let lime = Theme.lime
    static let coral = Theme.coral
    static let surface = Theme.surface

    static func teamColor(_ team: Team) -> Color {
        team == .teamA ? lime : coral
    }
}

struct WatchPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(WatchStyle.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(WatchStyle.lime.opacity(configuration.isPressed ? 0.7 : 1), in: Capsule())
    }
}

/// Secondary Watch action on the night surface, with a hairline edge.
struct WatchSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(WatchStyle.surface.opacity(configuration.isPressed ? 0.6 : 1), in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
    }
}
