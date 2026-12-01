import SwiftUI

func sp(_ english: String, _ italian: String) -> String { L10n.text(english, italian) }

/// Formatting locale matching the language chosen by L10n, so dates follow the Italian/English copy.
var appLocale: Locale { L10n.locale }

enum CourtStyle {
    static let ink = Color(red: 0.045, green: 0.16, blue: 0.17)
    static let lime = Color(red: 0.80, green: 0.96, blue: 0.29)
    static let teal = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.38, green: 0.82, blue: 0.72, alpha: 1)
            : UIColor(red: 0.08, green: 0.46, blue: 0.43, alpha: 1)
    })
    static let tealFill = Color(red: 0.08, green: 0.46, blue: 0.43)
    static let orange = Color(red: 0.84, green: 0.34, blue: 0.14)
    static let background = Color(uiColor: .systemGroupedBackground)
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
}

struct CourtLines: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let court = rect.insetBy(dx: 8, dy: 8)
        path.addRect(court)
        path.move(to: CGPoint(x: court.midX, y: court.minY))
        path.addLine(to: CGPoint(x: court.midX, y: court.maxY))
        for fraction in [0.24, 0.76] {
            let y = court.minY + court.height * fraction
            path.move(to: CGPoint(x: court.minX, y: y))
            path.addLine(to: CGPoint(x: court.maxX, y: y))
        }
        path.move(to: CGPoint(x: court.minX, y: court.midY))
        path.addLine(to: CGPoint(x: court.maxX, y: court.midY))
        return path
    }
}

struct SectionHeading: View {
    let title: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(.title2, design: .rounded, weight: .bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PlayerAvatar: View {
    let player: Player
    var size: CGFloat = 52
    var body: some View {
        Text(player.initials)
            .font(.system(size: size * 0.34, weight: .bold, design: .rounded))
            .foregroundStyle(CourtStyle.lime)
            .frame(width: size, height: size)
            .background(CourtStyle.ink, in: RoundedRectangle(cornerRadius: size * 0.34))
            .accessibilityHidden(true)
    }
}

struct MetricLine: View {
    let value: String
    let title: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct CourtButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(CourtStyle.ink)
            .padding(.vertical, 16).padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(CourtStyle.lime.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 18))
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

struct MatchScoreboard: View {
    let match: CompletedMatch
    var compact = false
    /// When set, the card states the result from this player's side (usually the owner).
    var perspectivePlayerID: UUID? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 20) {
            HStack {
                Text(match.completedAt, format: .dateTime.day().month(.abbreviated).year().locale(appLocale)).font(.caption.weight(.semibold))
                Spacer()
                if let result = personalResult {
                    PersonalResultBadge(result: result)
                } else {
                    Text(match.status.localizedName).font(.caption.weight(.semibold))
                }
            }.foregroundStyle(.secondary)
            scoreRow(match.teamAName, score: match.teamASets, won: match.outcome == .teamA)
            scoreRow(match.teamBName, score: match.teamBSets, won: match.outcome == .teamB)
            if !match.sets.isEmpty && !compact {
                SetTable(match: match)
            } else if !match.sets.isEmpty {
                HStack(spacing: 12) {
                    ForEach(Array(match.sets.enumerated()), id: \.offset) { _, set in
                        Text("\(set.teamAGames)–\(set.teamBGames)")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold)).monospacedDigit()
                    }
                }.foregroundStyle(.secondary)
            }
            if match.teamAGames > 0 || match.teamBGames > 0 {
                Text(sp("Current games", "Game correnti") + " \(match.teamAGames)–\(match.teamBGames)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            if match.outcome == .draw { Text(sp("Draw", "Pareggio")).font(.caption.weight(.semibold)).foregroundStyle(CourtStyle.teal) }
            if match.source == .legacy && match.sets.isEmpty { Text(sp("Historical aggregate score", "Punteggio storico riepilogativo")).font(.caption).foregroundStyle(.secondary) }
            if let metadata = match.importMetadata, metadata.chronologyUncertain {
                Label(sp("Chronology to verify", "Cronologia da verificare"), systemImage: "calendar.badge.exclamationmark").font(.caption).foregroundStyle(.secondary)
            }
            if !compact {
                Text(match.importMetadata?.scoringModeKnown == false ? sp("Scoring not recorded", "Punteggio non registrato") : match.scoringMode.displayName).font(.caption.weight(.semibold)).foregroundStyle(CourtStyle.teal)
            }
        }
        .padding(compact ? 18 : 24)
        .background(CourtStyle.surface, in: RoundedRectangle(cornerRadius: 24))
        .accessibilityElement(children: .combine)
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

    private func scoreRow(_ name: String, score: Int, won: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: won ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(won ? CourtStyle.teal : Color.secondary.opacity(0.4))
            Text(name).font(compact ? .subheadline.weight(.semibold) : .title3.weight(.bold)).frame(maxWidth: .infinity, alignment: .leading)
            Text(match.granularity == .outcome && match.teamASets == 0 && match.teamBSets == 0 ? (won ? sp("W", "V") : "—") : "\(score)")
                .font(.system(compact ? .title2 : .largeTitle, design: .rounded, weight: .bold)).monospacedDigit()
        }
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
    private var foreground: Color { result == .win ? CourtStyle.ink : .primary }
    private var background: Color { result == .win ? CourtStyle.lime : Color.secondary.opacity(0.15) }
}

/// Scoreboard-style grid: one column per set, tie-break points as superscript-like captions.
struct SetTable: View {
    let match: CompletedMatch
    var body: some View {
        Grid(alignment: .center, horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                Text("").gridColumnAlignment(.leading)
                ForEach(Array(match.sets.enumerated()), id: \.offset) { index, _ in
                    Text(sp("Set", "Set") + " \(index + 1)").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                }
            }
            row(.teamA, name: match.teamAName)
            row(.teamB, name: match.teamBName)
        }
        .padding(12)
        .background(CourtStyle.background, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sp("Set scores", "Punteggi dei set"))
        .accessibilityValue(match.sets.enumerated().map { index, set in
            sp("Set", "Set") + " \(index + 1): \(set.teamAGames)–\(set.teamBGames)"
        }.joined(separator: ", "))
    }

    private func row(_ team: Team, name: String) -> some View {
        GridRow {
            Text(name).font(.caption.weight(.semibold)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            ForEach(Array(match.sets.enumerated()), id: \.offset) { _, set in
                let games = team == .teamA ? set.teamAGames : set.teamBGames
                let other = team == .teamA ? set.teamBGames : set.teamAGames
                let tieBreak = team == .teamA ? set.teamATieBreakPoints : set.teamBTieBreakPoints
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(games)").font(.system(.title3, design: .rounded, weight: games > other ? .black : .medium)).monospacedDigit()
                    if let tieBreak { Text("\(tieBreak)").font(.caption2.weight(.semibold)).foregroundStyle(.secondary) }
                }
                .frame(minWidth: 40, minHeight: 36)
                .background(games > other ? CourtStyle.teal.opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }
}
