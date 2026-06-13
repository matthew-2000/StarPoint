//
//  ContentView.swift
//  StarPoint Watch App
//
//  Created by Matteo Ercolino on 13/06/2026.
//

import SwiftUI
import WatchKit

struct ContentView: View {
    private let settingsStorage = UserDefaultsMatchSettingsStorage()

    @State private var syncTransport = WatchConnectivitySyncTransport()
    @State private var session = ActiveMatchSession()
    @State private var isMatchActive = false
    @State private var isMatchActionsShown = false
    @State private var isNewMatchConfirmationShown = false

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
            let panelHeight = max(compact ? 74 : 86, proxy.size.height * (compact ? 0.36 : 0.4))

            VStack(spacing: compact ? 5 : 7) {
                statusPill(display.statusText)

                HStack(spacing: 7) {
                    pointButton(for: .teamA, display: display.teamA, minHeight: panelHeight)
                    pointButton(for: .teamB, display: display.teamB, minHeight: panelHeight)
                }

                scoreStrip(display: display)

                HStack(spacing: 7) {
                    Button {
                        session.undoLastPoint()
                        playTapHaptic()
                    } label: {
                        Label("Undo", systemImage: "arrow.uturn.backward")
                            .labelStyle(.titleAndIcon)
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!display.canUndo)

                    Button {
                        isMatchActionsShown = true
                    } label: {
                        Image(systemName: "ellipsis")
                            .imageScale(.medium)
                            .frame(width: 36)
                    }
                    .accessibilityLabel("Match actions")
                }
                .buttonStyle(.bordered)
                .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, compact ? 5 : 7)
        }
        .confirmationDialog("Match actions", isPresented: $isMatchActionsShown) {
            Button("Reset Match", role: .destructive) {
                session.resetMatch()
            }
            Button("End Match", role: .destructive) {
                if let completedMatch = session.endMatch() {
                    syncTransport.sendCompletedMatch(completedMatch)
                }
                isMatchActive = false
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("End saves scored match.")
        }
    }

    private func configureSync() {
        syncTransport.onSettingsReceived = { settings in
            settingsStorage.saveMatchSettings(settings)
        }
    }

    private var startView: some View {
        VStack(spacing: 10) {
            VStack(spacing: 3) {
                Image(systemName: "tennisball.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
                Text("StarPoint")
                    .font(.headline.weight(.semibold))
            }

            if session.match != nil {
                Button {
                    isMatchActive = true
                } label: {
                    Text("Resume")
                        .font(.title3.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 64)
                }
                .buttonStyle(.borderedProminent)
            }

            if session.match == nil {
                Button {
                    session.startFreshMatch()
                    isMatchActive = true
                } label: {
                    Text("New Match")
                        .font(.title3.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 72)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button {
                    isNewMatchConfirmationShown = true
                } label: {
                    Text("New Match")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .confirmationDialog("Start new match?", isPresented: $isNewMatchConfirmationShown) {
            Button("Start New Match", role: .destructive) {
                session.startFreshMatch()
                isMatchActive = true
            }
            Button("Cancel", role: .cancel) { }
        }
    }

    private func pointButton(for team: Team, display: TeamScoreDisplay, minHeight: CGFloat) -> some View {
        Button {
            session.addPoint(to: team)
            playTapHaptic()
        } label: {
            VStack(spacing: 7) {
                Text(display.name)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text(display.pointsText)
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                Image(systemName: "plus.circle.fill")
                    .font(.caption.weight(.bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(team == .teamA ? Color.blue.gradient : Color.orange.gradient)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(team.displayName) point")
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
        .foregroundStyle(.green)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(.green.opacity(0.16), in: Capsule())
    }

    private func scoreStrip(display: ScoreDisplay) -> some View {
        HStack(spacing: 8) {
            scoreBadge(title: "Games", value: display.gamesText)
            scoreBadge(title: "Sets", value: display.setsText)
        }
        .frame(maxWidth: .infinity)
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
        .background(.secondary.opacity(0.14), in: Capsule())
    }

    private func playTapHaptic() {
        WKInterfaceDevice.current().play(.click)
    }
}

#Preview {
    ContentView()
}
