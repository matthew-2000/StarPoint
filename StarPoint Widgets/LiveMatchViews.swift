import SwiftUI
import WidgetKit

/// Score rows shared by the home-screen widget and the Live Activity.
/// Each side lists its players on separate lines so both names stay readable.
struct LiveScoreRows: View {
    let snapshot: LiveMatchSnapshot
    var nameFont: Font = .subheadline.weight(.semibold)
    var pointsFont: Font = .scoreboard(.title2, weight: .black)
    /// Small surfaces drop the finished-set columns to leave room for the names.
    var showsCompletedSets = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            row(.teamA)
            Rectangle().fill(Theme.lime.opacity(0.18)).frame(height: 1).accessibilityHidden(true)
            row(.teamB)
        }
    }

    private func row(_ team: Team) -> some View {
        let isA = team == .teamA
        let color = isA ? Theme.lime : Theme.coral
        let won = snapshot.winner == team
        return HStack(alignment: .center, spacing: 8) {
            RoundedRectangle(cornerRadius: 2, style: .continuous).fill(color).frame(width: 8, height: 8)
            TeamNameStack(names: snapshot.playerNames(team), team: team, font: nameFont, spacing: 0, lineLimit: 1)
                .foregroundStyle(.white)
                .layoutPriority(1)
            if won {
                Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(color)
                    .accessibilityLabel(L10n.text("Winner", "Vincitore"))
            }
            Spacer(minLength: 4)
            if showsCompletedSets || snapshot.phase != .playing {
                ForEach(Array(snapshot.completedSets.enumerated()), id: \.offset) { _, set in
                    let games = isA ? set.teamA : set.teamB
                    let other = isA ? set.teamB : set.teamA
                    Text("\(games)").font(.scoreboard(.subheadline, weight: games > other ? .heavy : .regular)).monospacedDigit()
                        .foregroundStyle(games > other ? Color.white : Color.white.opacity(0.55))
                }
            }
            if snapshot.phase == .playing {
                Text("\(isA ? snapshot.teamAGames : snapshot.teamBGames)")
                    .font(.scoreboard(.subheadline, weight: .heavy)).monospacedDigit().foregroundStyle(.white)
                Text(isA ? snapshot.teamAPoints : snapshot.teamBPoints)
                    .font(pointsFont).monospacedDigit().foregroundStyle(color)
                    .frame(minWidth: showsCompletedSets ? 40 : 30, alignment: .trailing)
            }
        }
    }
}

struct LiveStatusLine: View {
    let snapshot: LiveMatchSnapshot
    /// Small widgets show the set score here because their rows omit finished sets.
    var showsSetScore = false
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "star.fill").foregroundStyle(Theme.lime)
            Text(statusText).lineLimit(1)
            Spacer(minLength: 4)
            if snapshot.phase == .playing {
                Text(snapshot.startedAt, style: .timer).monospacedDigit().multilineTextAlignment(.trailing)
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.white.opacity(0.7))
    }

    private var statusText: String {
        switch snapshot.phase {
        case .playing:
            if showsSetScore { return "Set \(snapshot.teamASets)–\(snapshot.teamBSets)" + (snapshot.isTieBreak ? " · Tie-break" : "") }
            return snapshot.isTieBreak ? "Tie-break · " + snapshot.scoringMode.displayName : L10n.text("In progress", "In corso") + " · " + snapshot.scoringMode.displayName
        case .decided:
            return L10n.text("Match decided · save on Watch", "Partita decisa · salva sul Watch")
        case .ended:
            return L10n.text("Match ended", "Partita terminata")
        }
    }
}

func liveScoreAccessibility(_ snapshot: LiveMatchSnapshot) -> String {
    let a = TeamNameStack.spoken(snapshot.playerNames(.teamA), team: .teamA)
    let b = TeamNameStack.spoken(snapshot.playerNames(.teamB), team: .teamB)
    var parts = ["\(a) \(snapshot.teamASets) " + L10n.text("sets", "set") + ", \(snapshot.teamAGames) game",
                 "\(b) \(snapshot.teamBSets) " + L10n.text("sets", "set") + ", \(snapshot.teamBGames) game"]
    if snapshot.phase == .playing { parts.append(L10n.text("Points", "Punti") + " \(snapshot.teamAPoints)–\(snapshot.teamBPoints)") }
    if let winner = snapshot.winner { parts.append(L10n.text("Winner", "Vincitore") + " " + (winner == .teamA ? a : b)) }
    return parts.joined(separator: ". ")
}
