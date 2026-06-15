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
    @State private var isMatchActive = false
    @State private var isMatchActionsShown = false
    @State private var isNewMatchConfirmationShown = false
    @State private var isResetScoreConfirmationShown = false
    @State private var isEndMatchConfirmationShown = false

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
        }
    }

    private func activeMatchView(display: ScoreDisplay) -> some View {
        GeometryReader { proxy in
            let compact = proxy.size.height < 215
            let spacing: CGFloat = compact ? 4 : 5
            let verticalPadding: CGFloat = compact ? 4 : 6
            let statusHeight: CGFloat = compact ? 20 : 24
            let scoreHeight: CGFloat = compact ? 24 : 28
            let actionHeight: CGFloat = compact ? 34 : 38
            let fixedHeight = statusHeight + scoreHeight + actionHeight + spacing * 3 + verticalPadding * 2
            let panelHeight = min(max(proxy.size.height - fixedHeight, compact ? 62 : 76), compact ? 78 : 94)

            VStack(spacing: spacing) {
                HStack(spacing: 6) {
                    statusPill(display.statusText)

                    Spacer(minLength: 4)

                    Text("Sets \(display.setsText)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(.secondary)
                }
                .frame(height: statusHeight)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Match status")
                .accessibilityValue("\(display.statusText), sets \(display.setsText)")

                HStack(spacing: 5) {
                    pointButton(for: .teamA, display: display.teamA, height: panelHeight, isCompact: compact)
                    pointButton(for: .teamB, display: display.teamB, height: panelHeight, isCompact: compact)
                }

                scoreStrip(display: display, height: scoreHeight)
                
                Spacer()

                HStack(spacing: 6) {
                    matchActionButton(
                        title: "Undo",
                        systemImage: "arrow.uturn.backward",
                        isEnabled: display.canUndo,
                        height: actionHeight
                    ) {
                        session.undoLastPoint()
                        playTapHaptic()
                    }

                    Button {
                        isMatchActionsShown = true
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.body.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: actionHeight)
                            .background(.secondary.opacity(0.18), in: RoundedRectangle(cornerRadius: compact ? 14 : 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: compact ? 14 : 16, style: .continuous)
                                    .stroke(.white.opacity(0.08), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Match actions")
                    .accessibilityHint("Shows reset and end match actions")
                }
            }
            .padding(.horizontal, 0)
            .padding(.vertical, 0)
        }
        .confirmationDialog("Match actions", isPresented: $isMatchActionsShown) {
            Button("Reset Score", role: .destructive) {
                isResetScoreConfirmationShown = true
            }
            Button("End and Save", role: .destructive) {
                isEndMatchConfirmationShown = true
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Choose a match action.")
        }
        .confirmationDialog("Reset score?", isPresented: $isResetScoreConfirmationShown) {
            Button("Reset Score", role: .destructive) {
                session.resetMatch()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This keeps the teams and scoring mode, but clears all points, games, sets, and undo history.")
        }
        .confirmationDialog("End match?", isPresented: $isEndMatchConfirmationShown) {
            Button("End and Save", role: .destructive) {
                endActiveMatch()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Scored matches are saved to local history. Empty matches are discarded.")
        }
    }

    private func configureSync() {
        syncTransport.onSettingsReceived = { settings in
            settingsStorage.saveMatchSettings(settings)
        }
    }

    private var startView: some View {
        GeometryReader { proxy in
            let compact = proxy.size.height < 215
            let spacing: CGFloat = compact ? 6 : 12
            let horizontalPadding: CGFloat = compact ? 8 : 10

            VStack(spacing: spacing) {
                if session.match == nil || !compact {
                    VStack(spacing: compact ? 2 : 5) {
                        if !compact {
                            Image(systemName: "applewatch")
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(.green)
                        }
                        Text("StarPoint")
                            .font((compact ? Font.callout : Font.headline).weight(.bold))
                    }
                }

                if let match = session.match {
                    resumeSummary(MatchSummaryDisplay(match: match), isCompact: compact)

                    if compact {
                        HStack(spacing: 6) {
                            Button {
                                isMatchActive = true
                            } label: {
                                Text("Resume")
                                    .font(.body.weight(.bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .frame(maxWidth: .infinity, minHeight: 52)
                            }
                            .buttonStyle(.borderedProminent)
                            .accessibilityHint("Returns to the active match on this Watch")

                            Button {
                                isNewMatchConfirmationShown = true
                            } label: {
                                Label("New", systemImage: "plus")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 74, height: 52)
                            }
                            .buttonStyle(.bordered)
                            .accessibilityLabel("New Match")
                            .accessibilityHint("Replaces the active match after confirmation")
                        }
                    } else {
                        Button {
                            isMatchActive = true
                        } label: {
                            Label("Resume", systemImage: "play.fill")
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 62)
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityHint("Returns to the active match on this Watch")

                        Button {
                            isNewMatchConfirmationShown = true
                        } label: {
                            Text("New Match")
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 40)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityHint("Replaces the active match after confirmation")
                    }
                } else {
                    Button {
                        session.startFreshMatch()
                        isMatchActive = true
                    } label: {
                        Text("New Match")
                            .font((compact ? Font.body : Font.title3).weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: compact ? 60 : 70)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityHint("Starts a quick match with saved local settings")
                }
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, compact ? 4 : 8)
        }
        .confirmationDialog("Start new match?", isPresented: $isNewMatchConfirmationShown) {
            Button("Start New Match", role: .destructive) {
                session.startFreshMatch()
                isMatchActive = true
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This replaces the active match on this Watch.")
        }
    }

    private func pointButton(for team: Team, display: TeamScoreDisplay, height: CGFloat, isCompact: Bool) -> some View {
        Button {
            session.addPoint(to: team)
            playTapHaptic()
        } label: {
            VStack(spacing: 2) {
                Text(display.name)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(display.pointsText)
                    .font(.system(size: isCompact ? 34 : 38, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                RoundedRectangle(cornerRadius: isCompact ? 14 : 16, style: .continuous)
                    .fill(team == .teamA ? Color.blue : Color.orange)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(display.name) point")
        .accessibilityValue(display.pointsText)
        .accessibilityHint("Adds one point for \(display.name)")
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
                .font(.caption.weight(.bold))
                .labelStyle(.titleAndIcon)
                .frame(maxWidth: .infinity, minHeight: height)
                .background(.secondary.opacity(0.18), in: RoundedRectangle(cornerRadius: height < 38 ? 14 : 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: height < 38 ? 14 : 16, style: .continuous)
                        .stroke(.white.opacity(0.08), lineWidth: 1)
                )
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityHint(isEnabled ? "Restores the previous score" : "No point to undo")
    }

    private func statusPill(_ status: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkle")
                .font(.caption2.weight(.bold))
            Text(status)
                .font(.caption2.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(.mint)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .frame(height: 24)
        .background(.green.opacity(0.16), in: Capsule())
    }

    private func scoreStrip(display: ScoreDisplay, height: CGFloat) -> some View {
        HStack(spacing: 5) {
            scoreBadge(title: "Games", value: display.gamesText)
            scoreBadge(title: "Sets", value: display.setsText)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
    }

    private func scoreBadge(title: String, value: String) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .foregroundStyle(.secondary)
            Text(value)
                .fontWeight(.bold)
                .monospacedDigit()
        }
        .font(.caption2.weight(.semibold))
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(.secondary.opacity(0.16), in: Capsule())
    }

    private func playTapHaptic() {
        WKInterfaceDevice.current().play(.click)
    }

    private func endActiveMatch() {
        if let completedMatch = session.endMatch() {
            syncTransport.sendCompletedMatch(completedMatch)
        }
        isMatchActive = false
    }

    private func resumeSummary(_ summary: MatchSummaryDisplay, isCompact: Bool) -> some View {
        VStack(spacing: isCompact ? 3 : 5) {
            Text(summary.title)
                .font((isCompact ? Font.caption2 : Font.caption).weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.65)

            HStack(spacing: 6) {
                resumeMetric(title: "Pts", value: summary.pointsText)
                resumeMetric(title: isCompact ? "Gms" : "Games", value: summary.gamesText)
                resumeMetric(title: "Sets", value: summary.setsText)
            }

            Text(summary.statusText)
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
                .fontWeight(.bold)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .font(.caption2)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ContentView()
}
