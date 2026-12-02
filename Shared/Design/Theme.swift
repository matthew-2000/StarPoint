import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// StarPoint "night court" design tokens, shared by iPhone and Apple Watch.
///
/// Every colour, numeric type style, radius and spacing used by the interface
/// comes from here. Night panels stay dark in both appearances; page surfaces
/// adapt to light and dark. The Watch is always dark, so adaptive tokens resolve
/// to their dark value there.
enum Theme {
    // MARK: Brand palette (fixed in every appearance)

    /// Deepest court background behind floodlights.
    static let night = rgb(0x06, 0x1C, 0x1B)
    /// Primary ink surface for night panels.
    static let ink = rgb(0x0B, 0x2A, 0x2C)
    /// Raised ink, top of the night-panel gradient.
    static let inkRaised = rgb(0x15, 0x3E, 0x3F)
    /// Ball lime: primary actions, Team A, wins.
    static let lime = rgb(0xCD, 0xF5, 0x4A)
    /// Coral: Team B and losses on dark surfaces.
    static let coral = rgb(0xFF, 0x95, 0x60)
    /// Solid teal used for fills that carry white text.
    static let tealFill = rgb(0x14, 0x75, 0x6D)
    /// Court-line chalk drawn over night surfaces.
    static let chalk = Color.white

    // MARK: Adaptive roles

    /// Page background: pale court mist by day, night court after dark.
    static let background = adaptive(light: (0xEC, 0xF2, 0xF0), dark: (0x04, 0x14, 0x14))
    /// Cards and grouped content sitting on the page background.
    static let surface = adaptive(light: (0xFF, 0xFF, 0xFF), dark: (0x0E, 0x25, 0x25))
    /// Inset wells inside a surface (set tables, tracks of bars).
    static let sunken = adaptive(light: (0xE2, 0xEA, 0xE8), dark: (0x16, 0x31, 0x31))
    /// Hairlines and card outlines.
    static let line = adaptive(light: (0xD2, 0xDD, 0xDA), dark: (0x1E, 0x3B, 0x3B))
    /// Interactive tint: teal by day, lime at night.
    static let accent = adaptive(light: (0x10, 0x6B, 0x63), dark: (0xCD, 0xF5, 0x4A))
    /// Team A text and marks; legible lime on light surfaces.
    static let teamA = adaptive(light: (0x4E, 0x7A, 0x00), dark: (0xCD, 0xF5, 0x4A))
    /// Team B text and marks; legible coral on light surfaces.
    static let teamB = adaptive(light: (0xC2, 0x45, 0x10), dark: (0xFF, 0x95, 0x60))
    /// Wins in charts and bars.
    static let win = adaptive(light: (0x14, 0x75, 0x6D), dark: (0xCD, 0xF5, 0x4A))
    /// Losses in charts and bars.
    static let loss = adaptive(light: (0xD9, 0x5D, 0x2B), dark: (0xFF, 0x95, 0x60))
    /// Draws and unknown outcomes.
    static let neutral = adaptive(light: (0x9A, 0xAA, 0xA7), dark: (0x5B, 0x74, 0x72))

    static func team(_ team: Team) -> Color { team == .teamA ? teamA : teamB }

    // MARK: Shape and rhythm

    enum Radius {
        static let panel: CGFloat = 26
        static let card: CGFloat = 20
        static let control: CGFloat = 14
        static let chip: CGFloat = 8
    }

    enum Spacing {
        static let page: CGFloat = 20
        static let section: CGFloat = 28
        static let stack: CGFloat = 14
        static let tight: CGFloat = 6
    }

    // MARK: Helpers

    private static func rgb(_ r: Int, _ g: Int, _ b: Int) -> Color {
        Color(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
    }

    private static func adaptive(light: (Int, Int, Int), dark: (Int, Int, Int)) -> Color {
        #if os(iOS)
        let lightColor = uiColor(light), darkColor = uiColor(dark)
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? darkColor : lightColor })
        #else
        return rgb(dark.0, dark.1, dark.2)
        #endif
    }

    #if canImport(UIKit)
    private static func uiColor(_ value: (Int, Int, Int)) -> UIColor {
        UIColor(red: CGFloat(value.0) / 255, green: CGFloat(value.1) / 255, blue: CGFloat(value.2) / 255, alpha: 1)
    }
    #endif
}

extension Font {
    /// Wide, heavy numerals in the manner of a club scoreboard. Scales with Dynamic Type.
    static func scoreboard(_ style: Font.TextStyle, weight: Font.Weight = .heavy) -> Font {
        .system(style, design: .default, weight: weight).width(.expanded)
    }

    /// Fixed-size scoreboard numerals for the Watch point buttons.
    static func scoreboard(size: CGFloat, weight: Font.Weight = .black) -> Font {
        .system(size: size, weight: weight, design: .default).width(.expanded)
    }
}

/// Padel court markings: outline, net, service lines and centre line.
struct CourtLines: Shape {
    var inset: CGFloat = 8
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let court = rect.insetBy(dx: inset, dy: inset)
        path.addRect(court)
        let serviceTop = court.minY + court.height * 0.24
        let serviceBottom = court.minY + court.height * 0.76
        path.move(to: CGPoint(x: court.midX, y: serviceTop))
        path.addLine(to: CGPoint(x: court.midX, y: serviceBottom))
        for y in [serviceTop, serviceBottom] {
            path.move(to: CGPoint(x: court.minX, y: y))
            path.addLine(to: CGPoint(x: court.maxX, y: y))
        }
        return path
    }
}

/// The net across the middle of a court drawing.
struct CourtNet: Shape {
    var inset: CGFloat = 8
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + inset, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.midY))
        return path
    }
}

/// Floodlit night-court surface: ink gradient with faint court markings.
struct NightCourtSurface: View {
    var cornerRadius: CGFloat = Theme.Radius.panel
    var showsCourt = true
    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(RadialGradient(colors: [Theme.inkRaised, Theme.ink, Theme.night], center: .top, startRadius: 0, endRadius: 420))
            .overlay {
                if showsCourt {
                    ZStack {
                        CourtLines(inset: 14).stroke(Theme.lime.opacity(0.055), lineWidth: 1)
                        CourtNet(inset: 14).stroke(Theme.lime.opacity(0.12), lineWidth: 1.5)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                }
            }
            .accessibilityHidden(true)
    }
}

extension View {
    /// Places content on a night-court panel. Content renders in dark appearance
    /// so primary and secondary styles stay legible in light mode too.
    func nightPanel(padding: CGFloat = Theme.Spacing.page, cornerRadius: CGFloat = Theme.Radius.panel, showsCourt: Bool = true) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(NightCourtSurface(cornerRadius: cornerRadius, showsCourt: showsCourt))
            .environment(\.colorScheme, .dark)
    }

    /// Standard content card on the page background.
    func surfaceCard(padding: CGFloat = 16, cornerRadius: CGFloat = Theme.Radius.card) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(Theme.line, lineWidth: 0.5))
    }
}

/// Small square marker identifying a team's colour next to its name.
struct TeamMarker: View {
    let team: Team
    var size: CGFloat = 9
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
            .fill(Theme.team(team))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Both players of a side, one per line, so neither name is cut to make room
/// for the other. With no recorded names it shows the localized side name.
struct TeamNameStack: View {
    let names: [String]
    let team: Team
    var font: Font = .headline
    var spacing: CGFloat = 1
    var alignment: HorizontalAlignment = .leading
    /// Lines each name may use. Small surfaces pass 1 and let the text shrink a little.
    var lineLimit: Int? = 2

    var body: some View {
        VStack(alignment: alignment, spacing: spacing) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, name in
                Text(name)
                    .font(font)
                    .lineLimit(lineLimit)
                    .minimumScaleFactor(lineLimit == 1 ? 0.7 : 0.9)
                    .multilineTextAlignment(alignment == .trailing ? .trailing : alignment == .center ? .center : .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(names, team: team))
    }

    private var lines: [String] { names.isEmpty ? [team.localizedName] : names }

    /// "Anna and Luca" / "Anna e Luca" for VoiceOver.
    static func spoken(_ names: [String], team: Team) -> String {
        names.isEmpty ? team.localizedName : names.joined(separator: L10n.text(" and ", " e "))
    }
}
