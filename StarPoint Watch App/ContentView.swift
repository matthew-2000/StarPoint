//
//  ContentView.swift
//  StarPoint Watch App
//
//  Created by Matteo Ercolino on 13/06/2026.
//

import SwiftUI
import WatchKit

struct ContentView: View {
    private let settingsStorage = LocalMatchStore.shared

    @State private var syncTransport = WatchConnectivitySyncTransport()
    @State private var session = ActiveMatchSession()
    @State private var workout = WatchWorkoutController()
    @State private var isMatchActive = false
    @State private var isMatchActionsShown = false
    @State private var isNewMatchConfirmationShown = false
    @State private var isResetScoreConfirmationShown = false
    @State private var isEndMatchConfirmationShown = false
    @State private var isSetupShown = false
    @State private var preparedMatch: CompletedMatch?
    @State private var pendingCount = 0
    @State private var storageError: String?
    @State private var savedMatch: CompletedMatch?
    @State private var quickLineup: MatchSettings?
    @State private var lastPointTap: Date = .distantPast
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    /// A second point inside this window is a sweaty double touch, not a rally.
    private static let pointTapGuard: TimeInterval = 0.4

    private var isMatchFinished: Bool {
        session.match?.status == .complete
    }

    private var display: ScoreDisplay? {
        session.display
    }

    var body: some View {
        Group {
            if isMatchActive, let display {
                activeMatchView(display: display)
            } else {
                startView
            }
        }
        .onAppear {
            configureSync()
            syncTransport.activate()
            refreshLocalState()
            // After a relaunch mid-match, go straight back to the scoreboard.
            if session.match != nil { isMatchActive = true }
            syncWorkout()
        }
        .onReceive(NotificationCenter.default.publisher(for: .starPointSyncChanged)) { _ in refreshLocalState() }
        .onChange(of: session.match?.id) { _, _ in syncWorkout() }
        .onChange(of: session.match) { previous, current in
            if let current { syncTransport.sendLiveMatch(LiveMatchSnapshot(match: current)) }
            else if let previous { syncTransport.sendLiveMatch(LiveMatchSnapshot(match: previous, ended: true)) }
        }
        .onOpenURL { url in
            // The quick-match complication never replaces a match already being scored.
            guard StarPointLink.isQuickMatch(url) else { return }
            if session.match == nil {
                savedMatch = nil
                session.startFreshMatch()
                checkStorageError()
            }
            isMatchActive = session.match != nil
        }
        .sheet(isPresented: $isSetupShown) {
            WatchMatchSetupView {
                session.startFreshMatch()
                isMatchActive = session.match != nil
                checkStorageError()
            }
        }
        .sheet(item: $savedMatch) { match in
            WatchResultView(match: match, pendingCount: pendingCount)
        }
        .alert(L10n.text("Save failed", "Salvataggio non riuscito"), isPresented: Binding(get: { storageError != nil }, set: { if !$0 { dismissStorageError() } })) {
            Button("OK", role: .cancel) { dismissStorageError() }
        } message: { Text(storageError ?? "") }
    }

    private func activeMatchView(display: ScoreDisplay) -> some View {
        GeometryReader { proxy in
            let compact = proxy.size.height < 215
            let spacing: CGFloat = compact ? 4 : 5
            let statusHeight: CGFloat = compact ? 20 : 24
            let scoreHeight: CGFloat = compact ? 24 : 28
            let showsStatus = display.pressurePoint != nil || shouldShowStatusPill(display.statusText) || session.match.map({ ScoreEngine.gamePointState(for: $0) == .starPoint }) == true
            // On 40 mm a status line costs the room the action row needs: the row gives
            // up a few points instead of sliding off the bottom edge.
            let actionHeight: CGFloat = compact && showsStatus ? 38 : 44
            let gaps = spacing * (showsStatus ? 3 : 2)
            let fixedHeight = (showsStatus ? statusHeight : 0) + scoreHeight + actionHeight + gaps
            let panelHeight = min(max(proxy.size.height - fixedHeight, compact ? 56 : 76), compact ? 88 : 112)

            VStack(spacing: spacing) {

                HStack(spacing: 5) {
                    pointButton(for: .teamA, display: display.teamA, height: panelHeight, isCompact: compact, isUnderPressure: display.pressurePoint?.team == .teamA)
                    pointButton(for: .teamB, display: display.teamB, height: panelHeight, isCompact: compact, isUnderPressure: display.pressurePoint?.team == .teamB)
                }

                if let pressure = display.pressurePoint {
                    HStack {
                        Spacer()
                        statusPill(pressureText(pressure, display: display), height: statusHeight, isHighlighted: true)
                        Spacer()
                    }
                    .frame(height: statusHeight)
                } else if shouldShowStatusPill(display.statusText) || session.match.map({ ScoreEngine.gamePointState(for: $0) == .starPoint }) == true {
                    HStack {
                        Spacer()
                        statusPill(statusLabel(display), height: statusHeight)
                        Spacer()
                    }
                    .frame(height: statusHeight)
                }

                scoreStrip(display: display, height: scoreHeight, isCompact: compact)

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    matchActionButton(
                        title: L10n.text("Undo", "Annulla"),
                        systemImage: "arrow.uturn.backward",
                        isEnabled: display.canUndo,
                        height: actionHeight
                    ) {
                        session.undoLastPoint()
                        checkStorageError()
                        // A distinct tap so an undo is felt apart from a point without looking.
                        WKInterfaceDevice.current().play(.directionDown)
                    }

                    if isMatchFinished {
                        Button {
                            isEndMatchConfirmationShown = true
                        } label: {
                            Label(L10n.text("Save", "Salva"), systemImage: "checkmark")
                                .font(.body.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .foregroundStyle(WatchStyle.ink)
                                .frame(maxWidth: .infinity, minHeight: actionHeight)
                                .background(WatchStyle.lime, in: RoundedRectangle(cornerRadius: compact ? 14 : 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.text("End and Save", "Termina e salva"))
                        .accessibilityHint(L10n.text("Saves the finished match", "Salva la partita finita"))
                    } else {
                        Button {
                            isMatchActionsShown = true
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.body.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: actionHeight)
                                .background(WatchStyle.surface, in: RoundedRectangle(cornerRadius: compact ? 14 : 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: compact ? 14 : 16, style: .continuous)
                                        .stroke(Theme.line, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.text("Match actions", "Azioni partita"))
                        .accessibilityHint(L10n.text("Shows reset and end match actions", "Mostra le azioni per azzerare e terminare"))
                    }
                }
            }
            .padding(.horizontal, 0)
            .padding(.vertical, 0)
        }
        .confirmationDialog(L10n.text("Match actions", "Azioni partita"), isPresented: $isMatchActionsShown) {
            Button(L10n.text("Reset Score", "Azzera punteggio"), role: .destructive) {
                isResetScoreConfirmationShown = true
            }
            Button(L10n.text("End and Save", "Termina e salva")) {
                isEndMatchConfirmationShown = true
            }
            Button(L10n.text("Cancel", "Annulla"), role: .cancel) { }
        } message: {
            Text(L10n.text("Choose a match action.", "Scegli un’azione."))
        }
        .confirmationDialog(L10n.text("Reset score?", "Azzerare il punteggio?"), isPresented: $isResetScoreConfirmationShown) {
            Button(L10n.text("Reset Score", "Azzera punteggio"), role: .destructive) {
                session.resetMatch()
                checkStorageError()
            }
            Button(L10n.text("Cancel", "Annulla"), role: .cancel) { }
        } message: {
            Text(L10n.text("Clears the score and undo history.", "Azzera punteggio e cronologia."))
        }
        .confirmationDialog(L10n.text("End match?", "Terminare la partita?"), isPresented: $isEndMatchConfirmationShown) {
            Button(L10n.text("End and Save", "Termina e salva")) {
                endActiveMatch()
            }
            Button(L10n.text("Cancel", "Annulla"), role: .cancel) { }
        } message: {
            Text(L10n.text("Saves the recorded score.", "Salva il punteggio registrato."))
        }
    }

    private func configureSync() {
        syncTransport.onSettingsReceived = { settings in
            settingsStorage.saveMatchSettings(settings)
        }
    }

    private var startView: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack(spacing: 5) {
                    Image(systemName: "sparkle").foregroundStyle(WatchStyle.lime)
                    Text("StarPoint").font(.system(.headline, weight: .heavy).width(.expanded))
                }
                .accessibilityElement(children: .combine)
                if let match = session.match {
                    VStack(spacing: 8) {
                        WatchLineup(teamA: match.playerNames(.teamA), teamB: match.playerNames(.teamB))
                        resumeSummary(MatchSummaryDisplay(match: match), isCompact: true)
                    }
                        .padding(8)
                        .background(NightCourtSurface(cornerRadius: 16, showsCourt: false))
                    Button {
                        isMatchActive = true
                    } label: {
                        Label(L10n.text("Resume", "Riprendi"), systemImage: "play.fill")
                    }
                    .buttonStyle(WatchPrimaryButtonStyle())
                    Button(L10n.text("New match", "Nuova partita")) { isNewMatchConfirmationShown = true }
                        .buttonStyle(WatchSecondaryButtonStyle())
                } else {
                    if let preparedMatch {
                        WatchLineup(teamA: preparedMatch.playerNames(.teamA), teamB: preparedMatch.playerNames(.teamB))
                        .padding(10)
                        .background(NightCourtSurface(cornerRadius: 14, showsCourt: false))
                        Button(L10n.text("Play prepared match", "Gioca partita pronta")) {
                            session.startFreshMatch(configuration: preparedMatch)
                            if session.match != nil {
                                settingsStorage.clearConfiguredMatch()
                                self.preparedMatch = nil
                                isMatchActive = true
                            }
                            checkStorageError()
                        }
                        .buttonStyle(WatchPrimaryButtonStyle())
                    }
                    if preparedMatch == nil {
                        // The quick match uses the saved players: show who is on which button first.
                        if let quickLineup {
                            WatchLineup(teamA: quickLineup.playerNames(.teamA), teamB: quickLineup.playerNames(.teamB))
                                .padding(10)
                                .background(NightCourtSurface(cornerRadius: 14, showsCourt: false))
                        }
                        quickMatchButton.buttonStyle(WatchPrimaryButtonStyle())
                    } else {
                        quickMatchButton.buttonStyle(WatchSecondaryButtonStyle())
                    }
                    Button(L10n.text("Players & rules", "Giocatori e regole")) { isSetupShown = true }
                        .buttonStyle(WatchSecondaryButtonStyle())
                }
                Toggle(isOn: Binding(get: { workout.isEnabled }, set: { workout.isEnabled = $0; syncWorkout() })) {
                    Label(L10n.text("Record workout", "Registra allenamento"), systemImage: "figure.tennis")
                        .font(.caption.weight(.semibold))
                }
                .tint(WatchStyle.lime)
                .accessibilityHint(L10n.text("Keeps StarPoint on screen during the match and saves a tennis workout in Fitness", "Tiene StarPoint in primo piano durante la partita e salva un allenamento tennis in Fitness"))
                if let reason = workout.unavailableReason {
                    Text(reason).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                if pendingCount > 0 {
                    Label("\(pendingCount) " + L10n.text("pending", "in attesa"), systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption2).foregroundStyle(.secondary)
                        .accessibilityLabel(L10n.text("Matches saved locally, waiting for iPhone", "Partite salvate, in attesa di iPhone"))
                }
            }
            .padding(.horizontal, 4)
        }
        .confirmationDialog(L10n.text("Save and start new?", "Salvare e ricominciare?"), isPresented: $isNewMatchConfirmationShown) {
            Button(L10n.text("Save and configure", "Salva e configura")) {
                endActiveMatch()
                if session.match == nil { savedMatch = nil; isSetupShown = true }
            }
            Button(L10n.text("Cancel", "Annulla"), role: .cancel) { }
        } message: {
            Text(isMatchFinished
                 ? L10n.text("The finished match will be saved.", "La partita finita verrà salvata.")
                 : L10n.text("The current score will be saved as interrupted.", "Il punteggio corrente verrà salvato come partita interrotta."))
        }
    }

    private var quickMatchButton: some View {
        Button {
            session.startFreshMatch()
            isMatchActive = session.match != nil
            checkStorageError()
        } label: {
            Label(L10n.text("Quick match", "Partita rapida"), systemImage: "play.fill")
                .frame(maxWidth: .infinity)
        }
    }

    /// The workout follows the active match: started with it, ended when it is saved or cleared.
    private func syncWorkout() {
        let active = session.match != nil
        Task { await workout.sync(matchIsActive: active) }
    }

    private func refreshLocalState() {
        let configuration = settingsStorage.loadConfiguredMatch()
        if let configuration, settingsStorage.loadCompletedMatches().contains(where: { $0.id == configuration.id && $0.status != .planned }) {
            _ = settingsStorage.clearConfiguredMatch()
            preparedMatch = nil
        } else { preparedMatch = configuration }
        pendingCount = syncTransport.pendingTransferCount
        let settings = settingsStorage.loadMatchSettings()
        quickLineup = settings.playerNames(.teamA).isEmpty && settings.playerNames(.teamB).isEmpty ? nil : settings
    }

    private func dismissStorageError() {
        storageError = nil
        session.clearError()
        settingsStorage.clearError()
    }

    private func checkStorageError() {
        storageError = session.errorMessage ?? settingsStorage.lastError
    }

    private func pointButton(for team: Team, display: TeamScoreDisplay, height: CGFloat, isCompact: Bool, isUnderPressure: Bool) -> some View {
        Button {
            let now = Date()
            guard now.timeIntervalSince(lastPointTap) >= Self.pointTapGuard else { return }
            lastPointTap = now
            let previousSets = (session.match?.teamA.sets ?? 0) + (session.match?.teamB.sets ?? 0)
            let previousGames = (session.match?.teamA.games ?? 0) + (session.match?.teamB.games ?? 0)
            let previousPressure = session.display?.pressurePoint
            session.addPoint(to: team)
            checkStorageError()
            let pressure = session.display?.pressurePoint
            if let match = session.match, match.status == .complete {
                WKInterfaceDevice.current().play(.success)
            } else if case .matchPoint = pressure, pressure != previousPressure {
                WKInterfaceDevice.current().play(.notification)
            } else if let match = session.match, match.teamA.sets + match.teamB.sets != previousSets || match.teamA.games + match.teamB.games != previousGames {
                WKInterfaceDevice.current().play(.directionUp)
            } else { playTapHaptic() }
        } label: {
            VStack(spacing: 1) {
                // First names, one per line: both players stay visible on the narrow button.
                VStack(spacing: 0) {
                    ForEach(Array(buttonNames(team).enumerated()), id: \.offset) { _, name in
                        Text(name)
                            .font(.system(size: isCompact ? 10 : 11, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .accessibilityHidden(true)

                Text(display.pointsText)
                    .font(.scoreboard(size: isCompact ? 28 : 34))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            // Wrist down (Always On) the buttons turn into outlines: the score stays
            // readable without two bright panels lighting the dimmed screen.
            .foregroundStyle(isLuminanceReduced ? WatchStyle.teamColor(team) : WatchStyle.ink)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                RoundedRectangle(cornerRadius: isCompact ? 14 : 16, style: .continuous)
                    .fill(isLuminanceReduced ? Color.clear : WatchStyle.teamColor(team))
            )
            .overlay(
                RoundedRectangle(cornerRadius: isCompact ? 14 : 16, style: .continuous)
                    .strokeBorder(isLuminanceReduced ? WatchStyle.teamColor(team) : .white,
                                  lineWidth: isLuminanceReduced ? (isUnderPressure ? 3 : 1.5) : (isUnderPressure ? 3 : 0))
            )
        }
        .buttonStyle(.plain)
        .disabled(session.match?.status != .active)
        .accessibilityLabel(L10n.text("Point for ", "Punto per ") + spokenTeam(team))
        .accessibilityValue(display.pointsText)
        .accessibilityHint(L10n.text("Adds one point for ", "Aggiunge un punto a ") + spokenTeam(team))
    }

    private func buttonNames(_ team: Team) -> [String] {
        let names = TeamNames.short(session.match?.playerNames(team) ?? [])
        return names.isEmpty ? [team.localizedName] : names
    }

    private func spokenTeam(_ team: Team) -> String {
        TeamNameStack.spoken(session.match?.playerNames(team) ?? [], team: team)
    }

    /// Points a status at the team it concerns: ◀ for the left (A) button, ▶ for the right (B) one.
    private func pointing(_ text: String, at team: Team) -> String {
        team == .teamA ? "◀︎ " + text : text + " ▶︎"
    }

    private func matchActionButton(
        title: String,
        systemImage: String,
        isEnabled: Bool,
        height: CGFloat,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.body.weight(.bold))
                .labelStyle(.iconOnly)
                .frame(maxWidth: .infinity, minHeight: height)
                .background(WatchStyle.surface, in: RoundedRectangle(cornerRadius: height < 38 ? 14 : 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: height < 38 ? 14 : 16, style: .continuous)
                        .stroke(Theme.line, lineWidth: 1)
                )
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
        .accessibilityHint(isEnabled ? L10n.text("Restores the previous score", "Ripristina il punteggio precedente") : L10n.text("No point to undo", "Nessun punto da annullare"))
    }

    private func shouldShowStatusPill(_ status: String) -> Bool {
        let hiddenStatuses = [
            "Star Point",
            "Advantage",
            "Golden Point"
        ]

        return !hiddenStatuses.contains(status)
    }

    /// Advantages point at the team's button instead of repeating its player names.
    private func statusLabel(_ display: ScoreDisplay) -> String {
        if let match = session.match, match.status == .complete, let winner = winner(of: match) {
            return pointing("🏆 " + L10n.text("Match won", "Partita vinta"), at: winner)
        }
        if let match = session.match, match.status == .active, !ScoreEngine.isTieBreak(in: match) {
            switch ScoreEngine.gamePointState(for: match) {
            case let .advantage(team):
                return pointing(L10n.text("Advantage", "Vantaggio"), at: team)
            case let .secondAdvantage(team):
                return pointing(match.scoringMode == .starPoint ? L10n.text("2nd advantage", "2° vantaggio") : L10n.text("Advantage", "Vantaggio"), at: team)
            default: break
            }
        }
        return localizedStatus(display.statusText)
    }

    private func winner(of match: Match) -> Team? {
        if match.teamA.sets >= match.rules.setsToWin { return .teamA }
        if match.teamB.sets >= match.rules.setsToWin { return .teamB }
        return nil
    }

    private func localizedStatus(_ status: String) -> String {
        if status == "Deuce" { return L10n.text("Deuce", "Parità") }
        if status == "Tie-break" { return "Tie-break" }
        if status.hasPrefix("Second Advantage ") {
            return L10n.text("Second Advantage ", "Secondo vantaggio ") + status.dropFirst("Second Advantage ".count)
        }
        if status.hasPrefix("Advantage ") {
            return L10n.text("Advantage ", "Vantaggio ") + status.dropFirst("Advantage ".count)
        }
        if status.hasPrefix("Complete - ") {
            return L10n.text("Complete · ", "Completata · ") + status.dropFirst("Complete - ".count)
        }
        return status
    }

    private func statusPill(_ status: String, height: CGFloat, isHighlighted: Bool = false) -> some View {
        Text(status)
            .font(.caption2.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .foregroundStyle(isHighlighted ? WatchStyle.ink : WatchStyle.lime)
            .padding(.horizontal, 9)
            .frame(height: height)
            .background(isHighlighted ? AnyShapeStyle(Color.white) : AnyShapeStyle(WatchStyle.lime.opacity(0.16)), in: Capsule())
    }

    private func pressureText(_ pressure: ScoreEngine.PressurePoint, display: ScoreDisplay) -> String {
        let isStarPoint = session.match.map { ScoreEngine.gamePointState(for: $0) == .starPoint } == true
        let label: String
        switch pressure {
        case .matchPoint: label = "Match point"
        case .setPoint: label = "Set point"
        }
        return pointing((isStarPoint ? "★ " : "") + label, at: pressure.team)
    }

    private func scoreStrip(display: ScoreDisplay, height: CGFloat, isCompact: Bool) -> some View {
        HStack(spacing: 5) {
            scoreBadge(title: "G", value: display.gamesText, accessibilityTitle: L10n.text("Games", "Game"))
            scoreBadge(title: "S", value: display.setsText, accessibilityTitle: L10n.text("Sets", "Set"))
            if let startedAt = session.match?.startedAt {
                HStack(spacing: 3) {
                    if !isCompact {
                        Image(systemName: "timer").foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    Text(startedAt, style: .timer)
                        .fontWeight(.bold)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, isCompact ? 4 : 6)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity)
                .layoutPriority(1)
                .background(WatchStyle.surface, in: Capsule())
                .accessibilityElement(children: .combine)
                .accessibilityLabel(L10n.text("Elapsed time", "Tempo di gioco"))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
    }

    private func scoreBadge(title: String, value: String, accessibilityTitle: String) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.caption2, weight: .heavy))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .font(.caption2.weight(.semibold))
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        // Games and sets keep their natural width so the match clock is never cut off.
        .fixedSize()
        .background(WatchStyle.surface, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityValue(value)
    }

    private func playTapHaptic() {
        WKInterfaceDevice.current().play(.click)
    }

    private func endActiveMatch() {
        if let completedMatch = session.endMatch() {
            syncTransport.sendCompletedMatch(completedMatch)
            savedMatch = completedMatch
        }
        isMatchActive = session.match != nil
        refreshLocalState()
        checkStorageError()
    }

    private func resumeSummary(_ summary: MatchSummaryDisplay, isCompact: Bool) -> some View {
        VStack(spacing: isCompact ? 3 : 5) {
            HStack(spacing: 6) {
                resumeMetric(title: L10n.text("Pts", "Pti"), value: summary.pointsText)
                resumeMetric(title: L10n.text("Games", "Game"), value: summary.gamesText)
                resumeMetric(title: L10n.text("Sets", "Set"), value: summary.setsText)
            }

            Text(localizedStatus(summary.statusText))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, isCompact ? 2 : 6)
        .frame(maxWidth: .infinity)
    }

    private func resumeMetric(title: String, value: String) -> some View {
        VStack(spacing: 1) {
            Text(title)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.caption, weight: .heavy))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .font(.caption2)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ContentView()
}
