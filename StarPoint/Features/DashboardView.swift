import SwiftUI

struct DashboardView: View {
    let library: LibraryModel
    let onNewMatch: () -> Void
    let onOwner: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                hero
                if let owner = library.owner {
                    let stats = StatisticsEngine.summary(playerID: owner.id, matches: library.matches)
                    HStack(alignment: .top, spacing: 16) {
                        MetricLine(value: "\(stats.played)", title: sp("Matches played", "Partite giocate"))
                        MetricLine(value: "\(stats.wins)", title: sp("Wins", "Vittorie"))
                        MetricLine(value: percentage(stats.winRate), title: sp("Win rate", "Vittorie %"))
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 16) {
                        SectionHeading(eyebrow: sp("The rhythm of your game", "Il ritmo del tuo gioco"), title: sp("Recent form", "La tua forma"))
                        RecentFormView(form: stats.recentForm)
                        HStack {
                            MetricLine(value: "\(stats.currentWinStreak)", title: sp("Current win streak", "Serie di vittorie attuale"))
                            MetricLine(value: "\(stats.bestWinStreak)", title: sp("Best win streak", "Migliore serie di vittorie"))
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeading(eyebrow: sp("Your personal court", "Il tuo campo personale"), title: sp("Make it yours.", "Inizia da te."))
                        Text(sp("Create your player profile to follow your progress, favourite partners and records. No account needed.", "Crea il tuo profilo per seguire progressi, compagni e record. Senza account."))
                            .foregroundStyle(.secondary)
                        Button(action: onOwner) { Label(sp("Create my profile", "Crea il mio profilo"), systemImage: "person.crop.circle.badge.plus") }.buttonStyle(.bordered)
                    }
                }
                if let upcoming = library.sortedMatches.reversed().first(where: { $0.status == .planned && $0.completedAt >= Date() }) {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeading(eyebrow: sp("Next on court", "Prossimo appuntamento"), title: sp("Ready to play", "Pronti a giocare"))
                        NavigationLink { MatchReviewView(library: library, matchID: upcoming.id) } label: { MatchScoreboard(match: upcoming, compact: true) }.buttonStyle(.plain)
                    }
                }
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeading(eyebrow: sp("Your padel journal", "Il tuo diario di padel"), title: sp("Latest matches", "Ultime partite"))
                    if library.matches.isEmpty {
                        ContentUnavailableView(sp("Your first match awaits", "La prima partita ti aspetta"), systemImage: "tennisball", description: Text(sp("Score on Apple Watch or add a match you've already played.", "Segna i punti su Apple Watch o inserisci una partita già giocata.")))
                    } else {
                        ForEach(library.sortedMatches.prefix(3)) { match in
                            NavigationLink { MatchReviewView(library: library, matchID: match.id) } label: { MatchScoreboard(match: match, compact: true) }.buttonStyle(.plain)
                        }
                    }
                }
            }.padding(20)
        }
        .background(CourtStyle.background)
        .navigationTitle("StarPoint")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                Label(sp("PERSONAL PADEL CLUB", "IL TUO PADEL"), systemImage: "sparkle").font(.caption.weight(.bold)).tracking(1.5)
                Spacer()
                if let owner = library.owner { Text(owner.firstName).font(.caption.weight(.semibold)) }
            }.foregroundStyle(CourtStyle.lime)
            Text(sp("Every point.\nYour story.", "Ogni punto.\nLa tua storia."))
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.white)
            Text(sp("Effortless during play. Insightful after play.", "Semplice in campo. Ricco di significato dopo."))
                .font(.subheadline).foregroundStyle(.white.opacity(0.75))
            Button(action: onNewMatch) { Label(sp("New match", "Nuova partita"), systemImage: "plus") }.buttonStyle(CourtButtonStyle())
        }
        .padding(24)
        .background(alignment: .trailing) {
            CourtStyle.ink.overlay(alignment: .trailing) {
                CourtLines().stroke(.white.opacity(0.06), lineWidth: 1).frame(width: 170).rotationEffect(.degrees(18)).offset(x: 38)
            }.clipShape(RoundedRectangle(cornerRadius: 28))
        }
    }
}

struct RecentFormView: View {
    let form: [MatchOutcome]
    var body: some View {
        if form.isEmpty {
            Text(sp("Your completed results will build your form here.", "I risultati completati mostreranno qui la tua forma."))
                .font(.subheadline).foregroundStyle(.secondary)
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 34, maximum: 44), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(Array(form.suffix(8).enumerated()), id: \.offset) { _, outcome in
                    Text(outcome == .teamA ? sp("W", "V") : outcome == .teamB ? sp("L", "S") : outcome == .draw ? "=" : "·")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .frame(minWidth: 34, minHeight: 38)
                        .background(outcome == .teamA ? CourtStyle.tealFill : Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(outcome == .teamA ? .white : .primary)
                }
            }
            .accessibilityLabel(sp("Recent results, oldest to newest", "Risultati recenti, dal meno recente"))
        }
    }
}
