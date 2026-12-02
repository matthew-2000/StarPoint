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

/// Who plays on which side, shown before and while resuming a match. The bar
/// matches the colour of that team's point button (lime left, coral right).
struct WatchLineup: View {
    let teamA: [String]
    let teamB: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            side(.teamA, names: teamA)
            side(.teamB, names: teamB)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func side(_ team: Team, names: [String]) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Capsule().fill(WatchStyle.teamColor(team)).frame(width: 4).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(team == .teamA ? L10n.text("Left button", "Tasto sinistro") : L10n.text("Right button", "Tasto destro"))
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(WatchStyle.teamColor(team))
                TeamNameStack(names: names, team: team, font: .footnote.weight(.semibold), spacing: 0, lineLimit: 1)
                    .foregroundStyle(.white)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
