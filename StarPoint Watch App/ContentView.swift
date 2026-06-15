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
            let fixedHeight: CGFloat = 24 + 28 + 38 + spacing * 3 + verticalPadding * 2
            let panelHeight = min(max(proxy.size.height - fixedHeight, compact ? 68 : 76), compact ? 84 : 94)

            VStack(spacing: spacing) {

                HStack(spacing: 5) {
                    pointButton(for: .teamA, display: display.teamA, height: panelHeight)
                    pointButton(for: .teamB, display: display.teamB, height: panelHeight)
                }

                scoreStrip(display: display)
                
                Spacer()

                HStack(spacing: 6) {
                    matchActionButton(
                        title: "Undo",
                        systemImage: "arrow.uturn.backward",
                        isEnabled: display.canUndo
                    ) {
                        session.undoLastPoint()
                        playTapHaptic()
                    }

                    Button {
                        isMatchActionsShown = true
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.body.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(.secondary.opacity(0.18), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(.white.opacity(0.08), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Match actions")
                }
            }
            .padding(.horizontal, 0)
            .padding(.vertical, 0)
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
        VStack(spacing: 12) {
            VStack(spacing: 5) {
                Image(systemName: "applewatch")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.green)
                Text("StarPoint")
                    .font(.headline.weight(.bold))
            }

            if session.match != nil {
                Button {
                    isMatchActive = true
                } label: {
                    Text("Resume")
                        .font(.title3.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 62)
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
                        .frame(maxWidth: .infinity, minHeight: 70)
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

    private func pointButton(for team: Team, display: TeamScoreDisplay, height: CGFloat) -> some View {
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
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(team == .teamA ? Color.blue : Color.orange)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(team.displayName) point")
    }

    private func matchActionButton(
        title: String,
        systemImage: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.bold))
                .labelStyle(.titleAndIcon)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(.secondary.opacity(0.18), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.white.opacity(0.08), lineWidth: 1)
                )
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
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

    private func scoreStrip(display: ScoreDisplay) -> some View {
        HStack(spacing: 5) {
            scoreBadge(title: "Games", value: display.gamesText)
            scoreBadge(title: "Sets", value: display.setsText)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 28)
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
}

#Preview {
    ContentView()
}
