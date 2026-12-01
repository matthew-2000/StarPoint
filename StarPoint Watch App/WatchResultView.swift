import SwiftUI

struct WatchResultView: View {
    @Environment(\.dismiss) private var dismiss
    let match: CompletedMatch
    let pendingCount: Int

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Image(systemName: match.status == .interrupted ? "pause.circle.fill" : "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(WatchStyle.lime)
                    .accessibilityHidden(true)
                Text(match.status == .interrupted ? L10n.text("Interrupted · no winner", "Interrotta · nessun vincitore") : L10n.text("Final result", "Risultato finale"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)

                VStack(spacing: 6) {
                    teamRow(.teamA, name: match.teamAName, sets: match.teamASets)
                    teamRow(.teamB, name: match.teamBName, sets: match.teamBSets)
                }

                if !match.sets.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(Array(match.sets.enumerated()), id: \.offset) { index, set in
                            VStack(spacing: 1) {
                                Text(L10n.text("Set ", "Set ") + "\(index + 1)")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Text("\(set.teamAGames)–\(set.teamBGames)")
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(WatchStyle.surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                if let duration = match.duration {
                    Label(Duration.seconds(duration).formatted(.time(pattern: duration >= 3600 ? .hourMinute : .minuteSecond)), systemImage: "timer")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(L10n.text("Duration", "Durata"))
                        .accessibilityValue(Duration.seconds(duration).formatted(.units(allowed: [.hours, .minutes])))
                }

                Label(pendingCount > 0 ? L10n.text("Will transfer when iPhone is available", "Verrà trasferita quando iPhone sarà disponibile") : L10n.text("Saved on Watch", "Salvata su Watch"),
                      systemImage: pendingCount > 0 ? "arrow.triangle.2.circlepath" : "applewatch")
                    .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)

                Button(L10n.text("Done", "Fine")) { dismiss() }
                    .buttonStyle(WatchPrimaryButtonStyle())
            }
        }
    }

    private func teamRow(_ team: Team, name: String, sets: Int) -> some View {
        let won = match.status == .complete && match.outcome.winner == team
        return HStack(spacing: 6) {
            Image(systemName: won ? "trophy.fill" : "circle")
                .font(.caption2)
                .foregroundStyle(won ? WatchStyle.teamColor(team) : Color.secondary.opacity(0.5))
            Text(name)
                .font(.caption.weight(won ? .bold : .regular))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(sets)")
                .font(.system(.title3, design: .rounded, weight: .black))
                .monospacedDigit()
                .foregroundStyle(won ? WatchStyle.teamColor(team) : .primary)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(WatchStyle.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(name + (won ? L10n.text(", winner", ", vincitore") : ""))
        .accessibilityValue(L10n.text("Sets ", "Set ") + "\(sets)")
    }
}
