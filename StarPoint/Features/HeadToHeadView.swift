import SwiftUI

/// Two players face to face: their direct record, latest meetings and their
/// results as partners. Uses the whole archive and stable player IDs.
struct HeadToHeadView: View {
    let library: LibraryModel
    @State private var firstID: UUID?
    @State private var secondID: UUID?

    init(library: LibraryModel, firstID: UUID? = nil, secondID: UUID? = nil) {
        self.library = library
        _firstID = State(initialValue: firstID ?? library.owner?.id)
        _secondID = State(initialValue: secondID)
    }

    private func player(_ id: UUID?) -> Player? { library.players.first { $0.id == id } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 0) {
                    selection(sp("Player", "Giocatore"), value: $firstID, excluding: secondID)
                    Divider().padding(.vertical, 4)
                    selection(sp("Opponent", "Avversario"), value: $secondID, excluding: firstID)
                }
                .surfaceCard(padding: 14)
                if let first = player(firstID), let second = player(secondID) {
                    let summary = StatisticsEngine.headToHeadSummary(firstID: first.id, secondID: second.id, matches: library.matches)
                    content(summary, first: first, second: second)
                } else {
                    Text(sp("Choose two profiles to see how they did against each other and as partners.", "Scegli due profili per vedere come sono andati l'uno contro l'altro e in coppia."))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
        .background(Theme.background)
        .navigationTitle(sp("Head to head", "Testa a testa"))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func content(_ summary: HeadToHeadSummary, first: Player, second: Player) -> some View {
        HeadToHeadScoreboard(first: first, second: second, summary: summary)
        if summary.against.played > 0 {
            if summary.against.setMatchCount > 0 || summary.against.gameMatchCount > 0 {
                HStack(alignment: .top, spacing: 10) {
                    StatTile(value: summary.against.setMatchCount > 0 ? "\(summary.against.setsWon)–\(summary.against.setsLost)" : "—",
                             title: sp("Sets", "Set") + " · " + first.displayName,
                             footnote: sp("Recorded in", "Registrati in") + " " + matchCount(summary.against.setMatchCount))
                    StatTile(value: summary.against.gameMatchCount > 0 ? "\(summary.against.gamesWon)–\(summary.against.gamesLost)" : "—",
                             title: sp("Games", "Game") + " · " + first.displayName,
                             footnote: sp("Recorded in", "Registrati in") + " " + matchCount(summary.against.gameMatchCount))
                }
            }
            SectionHeading(title: sp("Latest meetings", "Ultimi confronti"), detail: matchCount(summary.recentAgainstIDs.count) + sp(" of ", " su ") + "\(summary.against.played)")
            ForEach(summary.recentAgainstIDs, id: \.self) { id in
                if let match = library.matches.first(where: { $0.id == id }) {
                    NavigationLink { MatchReviewView(library: library, matchID: match.id) } label: {
                        MatchScoreboard(match: match, compact: true, perspectivePlayerID: first.id)
                    }.buttonStyle(.plain)
                }
            }
            if summary.against.played > summary.recentAgainstIDs.count {
                NavigationLink { StatisticMatchList(library: library, ids: summary.against.matchIDs) } label: {
                    Label(sp("All meetings", "Tutti i confronti") + " (\(summary.against.played))", systemImage: "tennisball")
                }.buttonStyle(.bordered)
            }
        }
        togetherSection(summary.together, first: first, second: second)
        if !summary.hasMet {
            ContentUnavailableView(sp("No shared matches", "Nessuna partita in comune"), systemImage: "person.2.slash",
                                   description: Text(sp("These two profiles have never played in the same recorded match.", "Questi due profili non hanno mai giocato nella stessa partita registrata.")))
        }
    }

    @ViewBuilder private func togetherSection(_ stats: PlayerStatistics, first: Player, second: Player) -> some View {
        if stats.played > 0 {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: sp("As partners", "In coppia"), detail: matchCount(stats.played))
                if stats.decided > 0 {
                    ResultSplitBar(wins: stats.wins, draws: stats.draws, losses: stats.losses)
                } else {
                    Text(sp("No known outcome yet", "Nessun esito noto")).font(.subheadline).foregroundStyle(.secondary)
                }
                NavigationLink { StatisticMatchList(library: library, ids: stats.matchIDs) } label: {
                    Label(sp("Matches together", "Partite insieme") + " (\(stats.played))", systemImage: "person.2")
                }.buttonStyle(.bordered)
            }
            .surfaceCard()
        }
    }

    private func selection(_ title: String, value: Binding<UUID?>, excluding: UUID?) -> some View {
        Menu {
            Picker(title, selection: value) {
                ForEach(library.players.filter { $0.id != excluding }) { Text($0.displayName).tag(Optional($0.id)) }
            }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                if let selected = player(value.wrappedValue) { PlayerAvatar(player: selected, size: 36) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.caption).foregroundStyle(.secondary)
                    Text(player(value.wrappedValue)?.displayName ?? sp("Select", "Scegli")).font(.headline).foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
            }
            .frame(minHeight: 52).contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityValue(player(value.wrappedValue)?.displayName ?? sp("Not selected", "Non selezionato"))
    }
}

/// Night-court panel with the direct record: first player in lime, second in coral.
private struct HeadToHeadScoreboard: View {
    let first: Player
    let second: Player
    let summary: HeadToHeadSummary

    var body: some View {
        let stats = summary.against
        VStack(alignment: .leading, spacing: 18) {
            Text(sp("Against each other", "Uno contro l'altro") + " · " + matchCount(stats.played))
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .center, spacing: 12) {
                side(first, wins: summary.firstWins, color: Theme.lime, alignment: .leading)
                Text("–").font(.scoreboard(.title, weight: .bold)).foregroundStyle(.secondary).accessibilityHidden(true)
                side(second, wins: summary.secondWins, color: Theme.coral, alignment: .trailing)
            }
            if stats.decided > 0 {
                GeometryReader { proxy in
                    let total = CGFloat(max(1, stats.decided))
                    HStack(spacing: 2) {
                        if summary.firstWins > 0 { Rectangle().fill(Theme.lime).frame(width: max(4, (proxy.size.width - 4) * CGFloat(summary.firstWins) / total)) }
                        if stats.draws > 0 { Rectangle().fill(Theme.neutral).frame(width: max(4, (proxy.size.width - 4) * CGFloat(stats.draws) / total)) }
                        if summary.secondWins > 0 { Rectangle().fill(Theme.coral) }
                    }
                }
                .frame(height: 8)
                .background(Color.white.opacity(0.12), in: Capsule())
                .clipShape(Capsule())
                .accessibilityHidden(true)
            }
            if let note = footnote(stats) {
                Text(note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .nightPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sp("Head to head", "Testa a testa"))
        .accessibilityValue(accessibilityText(stats))
    }

    private func side(_ player: Player, wins: Int, color: Color, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 6) {
            Text("\(wins)").font(.scoreboard(.largeTitle, weight: .black)).monospacedDigit().foregroundStyle(color)
            Text(player.displayName).font(.headline).foregroundStyle(.primary).lineLimit(2)
                .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
            Text(wins == 1 ? sp("win", "vittoria") : sp("wins", "vittorie")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }

    private func footnote(_ stats: PlayerStatistics) -> String? {
        var parts: [String] = []
        if stats.draws > 0 { parts.append("\(stats.draws) " + sp(stats.draws == 1 ? "draw" : "draws", stats.draws == 1 ? "pareggio" : "pareggi")) }
        let unknown = stats.played - stats.decided
        if unknown > 0 { parts.append("\(unknown) " + sp("without a known winner", "senza vincitore noto")) }
        if stats.played == 0 { return sp("They have not faced each other yet.", "Non si sono ancora affrontati.") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func accessibilityText(_ stats: PlayerStatistics) -> String {
        "\(first.displayName) \(summary.firstWins), \(second.displayName) \(summary.secondWins), " + matchCount(stats.played)
    }
}
