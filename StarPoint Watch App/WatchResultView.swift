import SwiftUI

struct WatchResultView: View {
    @Environment(\.dismiss) private var dismiss
    let match: CompletedMatch
    let pendingCount: Int

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill").font(.largeTitle).foregroundStyle(.mint)
                Text(L10n.text("Saved on Watch", "Salvata su Watch")).font(.headline)
                Text(match.status == .interrupted ? L10n.text("Interrupted", "Interrotta") : L10n.text("Final result", "Risultato finale"))
                    .font(.caption).foregroundStyle(.secondary)
                Text("\(match.teamASets) – \(match.teamBSets)")
                    .font(.system(.largeTitle, design: .rounded, weight: .black)).monospacedDigit()
                Text("\(match.teamAName)\n\(match.teamBName)").font(.caption).multilineTextAlignment(.center)
                ForEach(match.sets) { set in
                    Text("\(set.teamAGames) – \(set.teamBGames)").monospacedDigit()
                }
                Text(pendingCount > 0 ? L10n.text("Will transfer when iPhone is available", "Verrà trasferita quando iPhone sarà disponibile") : L10n.text("Stored locally", "Conservata localmente"))
                    .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button(L10n.text("Done", "Fine")) { dismiss() }.tint(.mint)
            }
        }
    }
}
