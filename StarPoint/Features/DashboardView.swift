import SwiftUI

struct DashboardView: View {
    let library: LibraryModel
    let onNewMatch: () -> Void
    let onOwner: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                hero
                if let owner = library.owner {
                    let stats = StatisticsEngine.summary(playerID: owner.id, matches: library.matches)
                    HStack(alignment: .top, spacing: 16) {
                        MetricLine(value: "\(stats.played)", title: sp("Matches played", "Partite giocate"))
                        MetricLine(value: "\(stats.wins)", title: sp("Wins", "Vittorie"))
                        MetricLine(value: percentage(stats.winRate), title: sp("Win rate", "Vittorie %"))
                    }
                    if stats.decided > 0 {
                        Text("\(stats.wins) " + sp("wins from", "vittorie su") + " \(stats.decided) " + sp("matches with a known outcome", "partite con esito noto")).font(.caption).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        Text(sp("Recent outcomes", "Esiti recenti")).font(.title3.weight(.bold))
                        RecentFormView(form: stats.recentForm)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(sp("Your player profile", "Il tuo profilo giocatore")).font(.title3.weight(.bold))
                        Text(sp("Create your player profile to see your results and matches with partners.", "Crea il tuo profilo per vedere i tuoi risultati e le partite con i compagni."))
                            .foregroundStyle(.secondary)
                        Button(action: onOwner) { Label(sp("Create my profile", "Crea il mio profilo"), systemImage: "person.crop.circle.badge.plus") }.buttonStyle(.bordered)
                    }
                }
                if let owner = library.owner {
                    NavigationLink { AnalyticsView(library: library, playerID: owner.id) } label: {
                        Label(sp("Explore my results", "Analizza i miei risultati"), systemImage: "chart.bar.xaxis")
                            .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    }
                }
                CompetitivePortal(library: library)
                if let upcoming = library.sortedMatches.reversed().first(where: { $0.status == .planned && $0.completedAt >= Date() }) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(sp("Next match", "Prossima partita")).font(.title3.weight(.bold))
                        NavigationLink { MatchReviewView(library: library, matchID: upcoming.id) } label: { MatchScoreboard(match: upcoming, compact: true) }.buttonStyle(.plain)
                    }
                }
                VStack(alignment: .leading, spacing: 14) {
                    Text(sp("Latest matches", "Ultime partite")).font(.title3.weight(.bold))
                    if recentMatches.isEmpty {
                        ContentUnavailableView(sp("No played matches", "Nessuna partita giocata"), systemImage: "tennisball", description: Text(sp("Score on Apple Watch or add a match you've already played.", "Segna i punti su Apple Watch o inserisci una partita già giocata.")))
                    } else {
                        ForEach(recentMatches.prefix(3)) { match in
                            NavigationLink { MatchReviewView(library: library, matchID: match.id) } label: { MatchScoreboard(match: match, compact: true, perspectivePlayerID: library.owner?.id) }.buttonStyle(.plain)
                        }
                    }
                }
            }.padding(20)
        }
        .background(CourtStyle.background)
        .navigationTitle("StarPoint")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var recentMatches: [CompletedMatch] {
        library.sortedMatches.filter { $0.status == .complete || $0.status == .interrupted }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let owner = library.owner {
                let stats = StatisticsEngine.summary(playerID: owner.id, matches: library.matches)
                VStack(alignment: .leading, spacing: 4) {
                    Text(sp("Hi, ", "Ciao, ") + owner.firstName)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                    if let last = recentMatches.first(where: { $0.status == .complete }) {
                        Text(sp("Last match", "Ultima partita") + " · " + last.completedAt.formatted(.relative(presentation: .named).locale(appLocale)))
                            .font(.subheadline).foregroundStyle(.white.opacity(0.7))
                    }
                }
                HStack(alignment: .top, spacing: 12) {
                    heroMetric(value: stats.currentWinStreak > 0 ? "\(stats.currentWinStreak)" : "—",
                               title: sp("Win streak", "Serie di vittorie"), symbol: "flame.fill")
                    if let rating = library.competitive.player(owner.id), rating.matches > 0 {
                        heroMetric(value: rating.rating.formatted(.number.precision(.fractionLength(0))),
                                   title: rating.provisional ? sp("Rating · provisional", "Rating · provvisorio") : "Rating", symbol: "chart.line.uptrend.xyaxis")
                    }
                }
            }
            Button(action: onNewMatch) { Label(sp("New match", "Nuova partita"), systemImage: "plus") }.buttonStyle(CourtButtonStyle())
        }
        .padding(20)
        .background {
            CourtStyle.ink.overlay(alignment: .trailing) {
                CourtLines().stroke(.white.opacity(0.06), lineWidth: 1).frame(width: 130).accessibilityHidden(true)
            }.clipShape(RoundedRectangle(cornerRadius: 24))
        }
    }

    private func heroMetric(value: String, title: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(value, systemImage: symbol)
                .labelStyle(HeroMetricLabelStyle())
            Text(title).font(.caption).foregroundStyle(.white.opacity(0.7)).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

}

struct RecentFormView: View {
    let form: [MatchOutcome]
    var body: some View {
        if form.isEmpty {
            Text(sp("No recorded results yet.", "Nessun risultato registrato."))
                .font(.subheadline).foregroundStyle(.secondary)
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 34, maximum: 44), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(Array(form.suffix(6).enumerated()), id: \.offset) { _, outcome in
                    Text(outcome == .teamA ? sp("W", "V") : outcome == .teamB ? sp("L", "S") : outcome == .draw ? "=" : "?")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .frame(minWidth: 34, minHeight: 38)
                        .background(outcome == .teamA ? CourtStyle.tealFill : Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(outcome == .teamA ? .white : .primary)
                        .accessibilityLabel(outcome == .teamA ? sp("Win", "Vittoria") : outcome == .teamB ? sp("Loss", "Sconfitta") : outcome == .draw ? sp("Draw", "Pareggio") : sp("No known outcome", "Esito non noto"))
                }
            }
            .accessibilityLabel(sp("Recent matches, oldest to newest", "Partite recenti, dalla meno recente"))
            Text(sp("Oldest → newest", "Meno recente → più recente"))
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct HeroMetricLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.subheadline).foregroundStyle(CourtStyle.lime)
            configuration.title.font(.system(.title2, design: .rounded, weight: .bold)).monospacedDigit().foregroundStyle(.white)
        }
    }
}
