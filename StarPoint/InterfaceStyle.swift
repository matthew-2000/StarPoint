import SwiftUI

func sp(_ english: String, _ italian: String) -> String { L10n.text(english, italian) }

/// Formatting locale matching the language chosen by L10n, so dates follow the Italian/English copy.
var appLocale: Locale { L10n.locale }

/// iPhone names for the shared night-court tokens in `Theme`.
enum CourtStyle {
    static let ink = Theme.ink
    static let lime = Theme.lime
    static let teal = Theme.accent
    static let background = Theme.background
    static let surface = Theme.surface
}

struct SectionHeading: View {
    let title: String
    var detail: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.scoreboard(.title3, weight: .bold)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let detail { Text(detail).font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PlayerAvatar: View {
    let player: Player
    var size: CGFloat = 52
    var body: some View {
        Text(player.initials)
            .font(.system(size: size * 0.34, weight: .heavy).width(.expanded))
            .foregroundStyle(Theme.lime)
            .frame(width: size, height: size)
            .background(Theme.ink, in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).strokeBorder(Theme.lime.opacity(0.25), lineWidth: 1))
            .accessibilityHidden(true)
    }
}

struct MetricLine: View {
    let value: String
    let title: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.scoreboard(.title2)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// One statistic with its value, name and coverage, on its own card.
struct StatTile: View {
    let value: String
    let title: String
    var footnote: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(value).font(.scoreboard(.title2)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            if let footnote { Text(footnote).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        .surfaceCard(padding: 14, cornerRadius: Theme.Radius.control + 2)
        .accessibilityElement(children: .combine)
    }
}

struct CourtButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(Theme.night)
            .padding(.vertical, 15).padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(Theme.lime.opacity(configuration.isPressed ? 0.75 : 1), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// Wins, draws and losses as one proportional bar with an explicit legend.
struct ResultSplitBar: View {
    let wins: Int
    let draws: Int
    let losses: Int
    var body: some View {
        let total = max(1, wins + draws + losses)
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    segment(wins, total: total, width: proxy.size.width, color: Theme.win)
                    segment(draws, total: total, width: proxy.size.width, color: Theme.neutral)
                    segment(losses, total: total, width: proxy.size.width, color: Theme.loss)
                }
            }
            .frame(height: 10)
            .background(Theme.sunken, in: Capsule())
            .clipShape(Capsule())
            HStack(spacing: 14) {
                legend("checkmark", "\(wins) " + sp(wins == 1 ? "win" : "wins", wins == 1 ? "vittoria" : "vittorie"), Theme.win)
                if draws > 0 { legend("equal", "\(draws) " + sp(draws == 1 ? "draw" : "draws", draws == 1 ? "pareggio" : "pareggi"), Theme.neutral) }
                legend("xmark", "\(losses) " + sp(losses == 1 ? "loss" : "losses", losses == 1 ? "sconfitta" : "sconfitte"), Theme.loss)
            }
            .font(.caption.weight(.semibold))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sp("Results", "Risultati"))
        .accessibilityValue("\(wins) " + sp("wins", "vittorie") + ", \(draws) " + sp("draws", "pareggi") + ", \(losses) " + sp("losses", "sconfitte"))
    }
    @ViewBuilder private func segment(_ value: Int, total: Int, width: CGFloat, color: Color) -> some View {
        if value > 0 {
            Rectangle().fill(color).frame(width: max(4, (width - 4) * CGFloat(value) / CGFloat(total)))
        }
    }
    private func legend(_ symbol: String, _ text: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.caption2.weight(.heavy)).foregroundStyle(color)
            Text(text)
        }
    }
}

/// A win rate drawn as a bar, always with its denominator.
struct RateBar: View {
    let wins: Int
    let total: Int
    var body: some View {
        let rate = total > 0 ? Double(wins) / Double(total) : nil
        HStack(spacing: 10) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.sunken)
                    if let rate { Capsule().fill(Theme.win).frame(width: max(rate > 0 ? 6 : 0, proxy.size.width * rate)) }
                }
            }
            .frame(height: 8)
            Text("\(wins)/\(total)").font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                .frame(minWidth: 38, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(wins) " + sp("wins from", "vittorie su") + " \(total)")
    }
}

/// An estimate with its approximate interval on a shared scale, so overlaps are visible.
struct IntervalBar: View {
    let value: Double
    let lower: Double
    let upper: Double
    let scale: ClosedRange<Double>
    var reference: Double? = 1500
    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let span = max(1, scale.upperBound - scale.lowerBound)
            let x = { (v: Double) in CGFloat((min(max(v, scale.lowerBound), scale.upperBound) - scale.lowerBound) / span) * width }
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.sunken).frame(height: 4)
                if let reference, scale.contains(reference) {
                    Rectangle().fill(Color.secondary.opacity(0.5)).frame(width: 1, height: 14).offset(x: x(reference))
                }
                Capsule().fill(Theme.accent.opacity(0.35)).frame(width: max(6, x(upper) - x(lower)), height: 8).offset(x: x(lower))
                Circle().fill(Theme.accent).frame(width: 10, height: 10).offset(x: x(value) - 5)
            }
            .frame(height: 14)
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }
}

extension PlayingSide {
    var localizedName: String {
        switch self {
        case .left: sp("Left", "Sinistra")
        case .right: sp("Right", "Destra")
        case .both: sp("Both", "Entrambi")
        case .unknown: sp("Unspecified", "Non indicato")
        }
    }
}

extension MatchStatus {
    var localizedName: String {
        switch self {
        case .active: sp("In progress", "In corso")
        case .complete: sp("Completed", "Completata")
        case .planned: sp("Planned", "Pianificata")
        case .interrupted: sp("Interrupted", "Interrotta")
        case .cancelled: sp("Cancelled", "Annullata")
        }
    }
}

func percentage(_ value: Double?) -> String {
    value.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "—"
}

/// A match as a scoreboard: one row per team, one column per set.
/// Compact cards sit on the page; the full version is a night-court panel.
struct MatchScoreboard: View {
    let match: CompletedMatch
    var compact = false
    /// When set, the card states the result from this player's side (usually the owner).
    var perspectivePlayerID: UUID? = nil

    var body: some View {
        if compact { content.surfaceCard(padding: 16) }
        else { content.nightPanel(padding: 22) }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: compact ? 12 : 18) {
            HStack(alignment: .center, spacing: 8) {
                Text(headerText).font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(2)
                Spacer(minLength: 4)
                if let result = personalResult { PersonalResultBadge(result: result) }
                else if match.status != .complete { Text(match.status.localizedName).font(.caption.weight(.bold)).foregroundStyle(.secondary) }
            }
            Grid(alignment: .leading, horizontalSpacing: compact ? 8 : 12, verticalSpacing: compact ? 8 : 12) {
                if !compact && !match.sets.isEmpty {
                    GridRow {
                        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                        ForEach(match.sets.indices, id: \.self) { index in
                            Text(sp("Set", "Set") + " \(index + 1)").font(.caption2.weight(.bold)).foregroundStyle(.secondary).gridColumnAlignment(.center)
                        }
                    }
                }
                teamRow(.teamA)
                teamRow(.teamB)
            }
            footnotes
        }
        .accessibilityElement(children: .combine)
    }

    private var headerText: String {
        let date = match.completedAt.formatted(.dateTime.day().month(.abbreviated).year().locale(appLocale))
        return date + " · " + modeText
    }

    private var modeText: String {
        match.importMetadata?.scoringModeKnown == false ? sp("Scoring not recorded", "Punteggio non registrato") : match.scoringMode.displayName
    }

    @ViewBuilder private var footnotes: some View {
        if match.teamAGames > 0 || match.teamBGames > 0 {
            Text(sp("Current games", "Game correnti") + " \(match.teamAGames)–\(match.teamBGames)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        }
        if match.outcome == .draw { Label(sp("Draw", "Pareggio"), systemImage: "equal.circle").font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
        if match.status == .interrupted { Label(sp("Interrupted · no winner", "Interrotta · nessun vincitore"), systemImage: "pause.circle").font(.caption).foregroundStyle(.secondary) }
        if match.source == .legacy && match.sets.isEmpty { Text(sp("Historical aggregate score", "Punteggio storico riepilogativo")).font(.caption).foregroundStyle(.secondary) }
        if let metadata = match.importMetadata, metadata.chronologyUncertain {
            Label(sp("Chronology to verify", "Cronologia da verificare"), systemImage: "calendar.badge.exclamationmark").font(.caption).foregroundStyle(.secondary)
        }
    }

    private var personalResult: PersonalResult? {
        guard let perspectivePlayerID, match.status == .complete,
              let team = StatisticsEngine.team(for: perspectivePlayerID, in: match) else { return nil }
        switch match.outcome {
        case .draw: return .draw
        case .unknown: return nil
        default: return match.outcome.winner == team ? .win : .loss
        }
    }

    private func teamRow(_ team: Team) -> some View {
        let won = match.status == .complete && match.outcome.winner == team
        let name = team == .teamA ? match.teamAName : match.teamBName
        return GridRow(alignment: .center) {
            TeamMarker(team: team, size: compact ? 9 : 11)
            HStack(spacing: 6) {
                Text(name)
                    .font(compact ? .subheadline.weight(won ? .bold : .regular) : .headline.weight(won ? .heavy : .regular))
                    .foregroundStyle(won || match.status != .complete ? Color.primary : Color.secondary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                if won {
                    Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(Theme.team(team))
                        .accessibilityLabel(sp("Winner", "Vincitore"))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if match.sets.isEmpty {
                Text(totalText(team, won: won))
                    .font(.scoreboard(compact ? .title3 : .largeTitle, weight: won ? .black : .medium)).monospacedDigit()
                    .foregroundStyle(won ? Theme.team(team) : Color.primary)
                    .gridColumnAlignment(.trailing)
            } else {
                ForEach(match.sets.indices, id: \.self) { index in
                    setCell(match.sets[index], team: team)
                }
            }
        }
    }

    private func totalText(_ team: Team, won: Bool) -> String {
        if match.granularity == .outcome && match.teamASets == 0 && match.teamBSets == 0 { return won ? sp("W", "V") : "—" }
        return "\(team == .teamA ? match.teamASets : match.teamBSets)"
    }

    private func setCell(_ set: SetResult, team: Team) -> some View {
        let games = team == .teamA ? set.teamAGames : set.teamBGames
        let other = team == .teamA ? set.teamBGames : set.teamAGames
        let tieBreak = team == .teamA ? set.teamATieBreakPoints : set.teamBTieBreakPoints
        let wonSet = games > other
        return HStack(alignment: .firstTextBaseline, spacing: 1) {
            Text("\(games)")
                .font(.scoreboard(compact ? .title3 : .title, weight: wonSet ? .black : .regular)).monospacedDigit()
                .foregroundStyle(wonSet ? Color.primary : Color.secondary)
            if let tieBreak { Text("\(tieBreak)").font(.caption2.weight(.semibold)).foregroundStyle(.secondary) }
        }
        .frame(minWidth: compact ? 24 : 36)
        .gridColumnAlignment(.center)
    }
}

func localizedValidation(_ error: String) -> String {
    let italian: [String: String] = [
        "Invalid match rules": "Regole della partita non valide",
        "Participant identities must be unique": "Ogni partecipante deve avere un'identità distinta",
        "Set identities must be unique": "Ogni set deve avere un'identità distinta",
        "A player cannot appear twice in a match": "Un giocatore non può comparire due volte nella partita",
        "A team can contain at most two players": "Una squadra può contenere al massimo due giocatori",
        "Scores cannot be negative": "I punteggi non possono essere negativi",
        "Invalid match duration": "Durata della partita non valida",
        "Only completed matches can have an outcome": "Solo le partite completate possono avere un esito",
        "The outcome does not match the set results": "L'esito non corrisponde ai risultati dei set",
        "A completed set has an invalid result": "Un set completato ha un risultato non valido",
        "Set totals do not match the recorded sets": "Il totale dei set non corrisponde ai set registrati",
        "Both teams cannot win the match": "Le due squadre non possono vincere entrambe la partita",
        "Only Watch recordings can claim point history": "Solo le registrazioni Watch possono avere una cronologia dei punti",
        "Point events must have unique identities and consecutive sequence numbers": "I punti devono avere identificativi distinti e numeri di sequenza consecutivi",
        "Point history has inconsistent context or events after the winning point": "La cronologia contiene punti incoerenti o successivi alla fine della partita",
        "The score does not match the point history": "Il punteggio non corrisponde alla cronologia dei punti",
        "Match status does not match the point history": "Lo stato della partita non corrisponde alla cronologia dei punti",
        "Point recordings must use the rules-derived outcome": "L'esito di una registrazione punto per punto deve essere determinato dalle regole",
        "The outcome does not match the point history": "L'esito non corrisponde alla cronologia dei punti"
    ]
    return sp(error, italian[error] ?? "Il risultato non è coerente. Controlla giocatori, set ed esito.")
}

func minutesText(_ duration: TimeInterval) -> String {
    (duration / 60).formatted(.number.precision(.fractionLength(0))) + " min"
}

func localizedStorageMessage(_ message: String) -> String {
    let italian: [String: String] = [
        "This data was saved by a newer version of StarPoint.": "Questi dati sono stati salvati da una versione più recente di StarPoint.",
        "The backup contains inconsistent or duplicate data.": "I dati contengono informazioni incoerenti o duplicate.",
        "StarPoint could not save the data. Your previous data is preserved.": "StarPoint non ha potuto salvare i dati. I dati precedenti sono conservati.",
        "This match has already been deleted.": "Questa partita è già stata eliminata.",
        "Some older data could not be read. The original is preserved in Recovery.": "Alcuni dati precedenti non sono leggibili. Gli originali sono conservati per il recupero."
    ]
    return sp(message, italian[message] ?? message)
}

func matchCount(_ count: Int) -> String {
    "\(count) " + sp(count == 1 ? "match" : "matches", count == 1 ? "partita" : "partite")
}

func playerCount(_ count: Int) -> String {
    "\(count) " + sp(count == 1 ? "player" : "players", count == 1 ? "giocatore" : "giocatori")
}

enum PersonalResult { case win, loss, draw }

/// Personal outcome chip: always text plus symbol, colour only reinforces it.
struct PersonalResultBadge: View {
    let result: PersonalResult
    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 10).padding(.vertical, 4)
            .foregroundStyle(foreground)
            .background(background, in: Capsule())
            .overlay(Capsule().strokeBorder(result == .loss ? Theme.loss : .clear, lineWidth: 1))
    }
    private var title: String {
        switch result {
        case .win: sp("Win", "Vittoria")
        case .loss: sp("Loss", "Sconfitta")
        case .draw: sp("Draw", "Pareggio")
        }
    }
    private var symbol: String {
        switch result {
        case .win: "checkmark.circle.fill"
        case .loss: "xmark.circle"
        case .draw: "equal.circle"
        }
    }
    private var foreground: Color {
        switch result {
        case .win: Theme.night
        case .loss: Theme.loss
        case .draw: .primary
        }
    }
    private var background: Color {
        switch result {
        case .win: Theme.lime
        case .loss: .clear
        case .draw: Theme.sunken
        }
    }
}
