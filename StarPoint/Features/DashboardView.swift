import SwiftUI

struct DashboardView: View {
    let library: LibraryModel
    let onNewMatch: () -> Void
    let onOwner: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.section) {
                hero
                if let owner = library.owner {
                    let stats = StatisticsEngine.summary(playerID: owner.id, matches: library.matches)
                    VStack(alignment: .leading, spacing: Theme.Spacing.stack) {
                        SectionHeading(title: sp("Recent form", "Forma recente"), detail: stats.currentWinStreak > 1 ? sp("Win streak", "Serie di vittorie") + " \(stats.currentWinStreak)" : nil)
                        RecentFormView(form: stats.recentForm)
                        NavigationLink { AnalyticsView(library: library, playerID: owner.id) } label: {
                            Label(sp("Explore my results", "Analizza i miei risultati"), systemImage: "chart.bar.xaxis")
                                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeading(title: sp("Your player profile", "Il tuo profilo giocatore"))
                        Text(sp("Create your player profile to see your results and matches with partners.", "Crea il tuo profilo per vedere i tuoi risultati e le partite con i compagni."))
                            .foregroundStyle(.secondary)
                        Button(action: onOwner) { Label(sp("Create my profile", "Crea il mio profilo"), systemImage: "person.crop.circle.badge.plus") }.buttonStyle(.bordered)
                    }
                }
                if let upcoming = library.sortedMatches.reversed().first(where: { $0.status == .planned && $0.completedAt >= Date() }) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.stack) {
                        SectionHeading(title: sp("Next match", "Prossima partita"))
                        NavigationLink { MatchReviewView(library: library, matchID: upcoming.id) } label: { MatchScoreboard(match: upcoming, compact: true) }.buttonStyle(.plain)
                    }
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.stack) {
                    SectionHeading(title: sp("Latest matches", "Ultime partite"))
                    if recentMatches.isEmpty {
                        ContentUnavailableView(sp("No played matches", "Nessuna partita giocata"), systemImage: "tennisball", description: Text(sp("Score on Apple Watch or add a match you've already played.", "Segna i punti su Apple Watch o inserisci una partita già giocata.")))
                    } else {
                        ForEach(recentMatches.prefix(3)) { match in
                            NavigationLink { MatchReviewView(library: library, matchID: match.id) } label: { MatchScoreboard(match: match, compact: true, perspectivePlayerID: library.owner?.id) }.buttonStyle(.plain)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.stack) {
                    SectionHeading(title: sp("Ratings and balance", "Rating ed equilibrio"))
                    CompetitivePortal(library: library)
                }
            }.padding(Theme.Spacing.page)
        }
        .background(Theme.background)
        .navigationTitle("StarPoint")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var recentMatches: [CompletedMatch] {
        library.sortedMatches.filter { $0.status == .complete || $0.status == .interrupted }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let owner = library.owner {
                let stats = StatisticsEngine.summary(playerID: owner.id, matches: library.matches)
                VStack(alignment: .leading, spacing: 4) {
                    Text(sp("Hi, ", "Ciao, ") + owner.firstName)
                        .font(.scoreboard(.title2, weight: .bold))
                    if let last = recentMatches.first(where: { $0.status == .complete }) {
                        Text(sp("Last match", "Ultima partita") + " " + last.completedAt.formatted(.relative(presentation: .named).locale(appLocale)))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 24) { heroMetrics(stats: stats, owner: owner) }
                    VStack(alignment: .leading, spacing: 14) { heroMetrics(stats: stats, owner: owner) }
                }
                if stats.decided > 0 {
                    ResultSplitBar(wins: stats.wins, draws: stats.draws, losses: stats.losses)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("StarPoint").font(.scoreboard(.largeTitle, weight: .black)).foregroundStyle(Theme.lime)
                    Text(sp("Score on Apple Watch, review every match here.", "Segna i punti su Apple Watch, rivedi ogni partita qui.")).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Button(action: onNewMatch) { Label(sp("New match", "Nuova partita"), systemImage: "plus") }.buttonStyle(CourtButtonStyle())
        }
        .nightPanel(padding: 22)
    }

    @ViewBuilder private func heroMetrics(stats: PlayerStatistics, owner: Player) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(percentage(stats.winRate)).font(.scoreboard(.largeTitle, weight: .black)).monospacedDigit().foregroundStyle(Theme.lime)
            Text(stats.decided > 0 ? "\(stats.wins) " + sp("wins from", "vittorie su") + " \(stats.decided)" : sp("No known outcomes yet", "Nessun esito noto"))
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(sp("Win rate", "Percentuale di vittorie"))
        if let rating = library.competitive.player(owner.id), rating.matches > 0 {
            VStack(alignment: .leading, spacing: 2) {
                Text(rating.rating.formatted(.number.precision(.fractionLength(0)))).font(.scoreboard(.title, weight: .heavy)).monospacedDigit()
                Text(rating.provisional ? sp("Rating, provisional", "Rating provvisorio") : "Rating").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
        VStack(alignment: .leading, spacing: 2) {
            Text("\(stats.played)").font(.scoreboard(.title, weight: .heavy)).monospacedDigit()
            Text(sp("Played", "Giocate")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

struct RecentFormView: View {
    let form: [MatchOutcome]
    var body: some View {
        if form.isEmpty {
            Text(sp("No recorded results yet.", "Nessun risultato registrato."))
                .font(.subheadline).foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(Array(form.suffix(6).enumerated()), id: \.offset) { _, outcome in
                        FormChip(outcome: outcome)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(sp("Recent matches, oldest to newest", "Partite recenti, dalla meno recente"))
                Text(sp("Oldest to newest", "Dalla meno recente alla più recente"))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct FormChip: View {
    let outcome: MatchOutcome
    var body: some View {
        Text(letter)
            .font(.scoreboard(.subheadline, weight: .black))
            .frame(minWidth: 38, minHeight: 40)
            .foregroundStyle(foreground)
            .background(fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(stroke, lineWidth: 1.5))
            .accessibilityLabel(label)
    }
    private var letter: String {
        switch outcome { case .teamA: sp("W", "V"); case .teamB: sp("L", "S"); case .draw: "="; default: "?" }
    }
    private var label: String {
        switch outcome { case .teamA: sp("Win", "Vittoria"); case .teamB: sp("Loss", "Sconfitta"); case .draw: sp("Draw", "Pareggio"); default: sp("No known outcome", "Esito non noto") }
    }
    private var fill: Color { outcome == .teamA ? Theme.lime : .clear }
    private var foreground: Color {
        switch outcome { case .teamA: Theme.night; case .teamB: Theme.loss; default: .secondary }
    }
    private var stroke: Color {
        switch outcome { case .teamA: .clear; case .teamB: Theme.loss; default: Theme.line }
    }
}
