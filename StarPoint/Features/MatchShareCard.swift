import SwiftUI
import UIKit

/// A finished match drawn as a night-court scoreboard, sized for sharing (4:5).
/// Only what was recorded appears: no invented sets, winner or duration.
struct MatchShareCard: View {
    let match: CompletedMatch
    static let size = CGSize(width: 1080, height: 1350)

    var body: some View {
        ZStack {
            Rectangle().fill(RadialGradient(colors: [Theme.inkRaised, Theme.ink, Theme.night], center: .top, startRadius: 0, endRadius: 1200))
            ZStack {
                CourtLines(inset: 70).stroke(Theme.lime.opacity(0.07), lineWidth: 3)
            }
            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer(minLength: 40)
                scoreboard
                Spacer(minLength: 40)
                footer
            }
            .padding(.horizontal, 96).padding(.vertical, 110)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: "star.fill").font(.system(size: 40, weight: .black)).foregroundStyle(Theme.lime)
                Text("StarPoint").font(.system(size: 46, weight: .heavy).width(.expanded)).foregroundStyle(.white)
            }
            Text(match.completedAt.formatted(.dateTime.day().month(.wide).year().locale(appLocale)) + " · " + modeText)
                .font(.system(size: 32, weight: .semibold)).foregroundStyle(.white.opacity(0.65))
            if !match.venue.isEmpty {
                Label(match.venue, systemImage: "mappin.and.ellipse").font(.system(size: 30, weight: .medium)).foregroundStyle(.white.opacity(0.65))
            }
        }
    }

    private var scoreboard: some View {
        VStack(alignment: .leading, spacing: 34) {
            if !match.sets.isEmpty {
                HStack(spacing: 0) {
                    Spacer()
                    ForEach(match.sets.indices, id: \.self) { index in
                        Text(sp("SET", "SET") + " \(index + 1)").font(.system(size: 24, weight: .bold).width(.expanded))
                            .foregroundStyle(.white.opacity(0.5)).frame(width: columnWidth)
                    }
                }
            }
            teamRow(.teamA)
            Rectangle().fill(Theme.lime.opacity(0.25)).frame(height: 3)
            teamRow(.teamB)
        }
    }

    private var columnWidth: CGFloat { match.sets.count > 3 ? 110 : 150 }

    private func teamRow(_ team: Team) -> some View {
        let won = match.status == .complete && match.outcome.winner == team
        let color = team == .teamA ? Theme.lime : Theme.coral
        return HStack(alignment: .center, spacing: 0) {
            HStack(alignment: .top, spacing: 22) {
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(color).frame(width: 26, height: 26).padding(.top, 12)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(names(team), id: \.self) { name in
                        Text(name).font(.system(size: 44, weight: won ? .heavy : .semibold))
                            .foregroundStyle(won || match.status != .complete ? Color.white : Color.white.opacity(0.7))
                            .lineLimit(1).minimumScaleFactor(0.5)
                    }
                    if won {
                        Label(sp("Winners", "Vincitori"), systemImage: "checkmark.circle.fill")
                            .font(.system(size: 26, weight: .bold)).foregroundStyle(color)
                    }
                }
            }
            Spacer(minLength: 20)
            if match.sets.isEmpty {
                Text(totalText(team, won: won)).font(.scoreboard(size: 120, weight: won ? .black : .medium)).monospacedDigit()
                    .foregroundStyle(won ? color : .white)
            } else {
                ForEach(match.sets.indices, id: \.self) { index in
                    setCell(match.sets[index], team: team, color: color)
                }
            }
        }
    }

    private func setCell(_ set: SetResult, team: Team, color: Color) -> some View {
        let games = team == .teamA ? set.teamAGames : set.teamBGames
        let other = team == .teamA ? set.teamBGames : set.teamAGames
        let tieBreak = team == .teamA ? set.teamATieBreakPoints : set.teamBTieBreakPoints
        return HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text("\(games)").font(.scoreboard(size: match.sets.count > 3 ? 84 : 104, weight: games > other ? .black : .regular)).monospacedDigit()
                .foregroundStyle(games > other ? color : Color.white.opacity(0.55))
            if let tieBreak { Text("\(tieBreak)").font(.system(size: 28, weight: .bold)).foregroundStyle(.white.opacity(0.55)) }
        }
        .frame(width: columnWidth)
    }

    private var footer: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 8) {
                if let status = statusText {
                    Label(status.text, systemImage: status.symbol).font(.system(size: 30, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
                }
                if let duration = match.duration, duration.isFinite, duration > 0 {
                    Label(minutesText(duration), systemImage: "stopwatch").font(.system(size: 30, weight: .semibold)).foregroundStyle(.white.opacity(0.65))
                }
            }
            Spacer()
            Text("Padel").font(.system(size: 28, weight: .bold).width(.expanded)).foregroundStyle(Theme.lime.opacity(0.7))
        }
    }

    private var statusText: (text: String, symbol: String)? {
        if match.status == .interrupted { return (sp("Interrupted · no winner", "Interrotta · nessun vincitore"), "pause.circle") }
        if match.outcome == .draw { return (sp("Draw", "Pareggio"), "equal.circle") }
        return nil
    }

    private var modeText: String {
        match.importMetadata?.scoringModeKnown == false ? sp("Scoring not recorded", "Punteggio non registrato") : match.scoringMode.displayName
    }

    private func names(_ team: Team) -> [String] {
        let entries = match.participants.filter { $0.team == team }.map(\.name).filter { !$0.isEmpty }
        if !entries.isEmpty { return entries }
        let name = team == .teamA ? match.teamAName : match.teamBName
        return [name.isEmpty ? (team == .teamA ? sp("Team A", "Squadra A") : sp("Team B", "Squadra B")) : name]
    }

    private func totalText(_ team: Team, won: Bool) -> String {
        if match.granularity == .outcome && match.teamASets == 0 && match.teamBSets == 0 { return won ? sp("W", "V") : "—" }
        return "\(team == .teamA ? match.teamASets : match.teamBSets)"
    }

    /// Only played results are shareable; planned and cancelled entries are not results.
    static func canShare(_ match: CompletedMatch) -> Bool { match.status == .complete || match.status == .interrupted }

    @MainActor static func render(_ match: CompletedMatch) -> UIImage? {
        let renderer = ImageRenderer(content: MatchShareCard(match: match))
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(size)
        return renderer.uiImage
    }
}

/// Toolbar share button for a match result; the image is rendered when the view appears.
struct MatchShareButton: View {
    let match: CompletedMatch
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let image {
                let preview = Image(uiImage: image)
                ShareLink(item: preview, preview: SharePreview(sp("Match result", "Risultato partita"), image: preview)) {
                    Label(sp("Share result", "Condividi risultato"), systemImage: "square.and.arrow.up")
                }
            }
        }
        .task(id: match.updatedAt) { image = MatchShareCard.render(match) }
    }
}
