//
//  ContentView.swift
//  StarPoint Watch App
//
//  Created by Matteo Ercolino on 13/06/2026.
//

import SwiftUI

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
        VStack(spacing: 7) {
            Text(display.statusText)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            HStack(spacing: 8) {
                pointButton(for: .teamA, display: display.teamA)
                pointButton(for: .teamB, display: display.teamB)
            }

            VStack(spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    scoreColumn(display.teamA)
                    Text("-")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                    scoreColumn(display.teamB)
                }

                HStack(spacing: 14) {
                    scoreLine(title: "Games", value: display.gamesText)
                    scoreLine(title: "Sets", value: display.setsText)
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 8) {
                Button("Undo") {
                    session.undoLastPoint()
                }
                .disabled(!display.canUndo)
                .frame(maxWidth: .infinity)

                Button {
                    isMatchActionsShown = true
                } label: {
                    Image(systemName: "ellipsis")
                        .imageScale(.medium)
                }
                .accessibilityLabel("Match actions")
            }
            .buttonStyle(.bordered)
            .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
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
        }
    }

    private func configureSync() {
        syncTransport.onSettingsReceived = { settings in
            settingsStorage.saveMatchSettings(settings)
        }
    }

    private var startView: some View {
        VStack(spacing: 10) {
            Text("StarPoint")
                .font(.headline.weight(.semibold))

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

    private func pointButton(for team: Team, display: TeamScoreDisplay) -> some View {
        Button {
            session.addPoint(to: team)
        } label: {
            VStack(spacing: 4) {
                Text(display.name)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                Text("+")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
            }
            .frame(maxWidth: .infinity, minHeight: 64)
        }
        .buttonStyle(.borderedProminent)
        .tint(team == .teamA ? .blue : .orange)
        .accessibilityLabel("\(team.displayName) point")
    }

    private func scoreColumn(_ display: TeamScoreDisplay) -> some View {
        VStack(spacing: 1) {
            Text(display.name)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(display.pointsText)
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    private func scoreLine(title: String, value: String) -> some View {
        HStack(spacing: 3) {
            Text(title)
            Text(value)
                .monospacedDigit()
        }
    }
}

#Preview {
    ContentView()
}
