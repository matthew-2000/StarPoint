//
//  ContentView.swift
//  StarPoint Watch App
//
//  Created by Matteo Ercolino on 13/06/2026.
//

import SwiftUI

struct ContentView: View {
    @State private var match = Match.new()
    @State private var isResetConfirmationShown = false

    private var display: ScoreDisplay {
        ScoreDisplay(match: match)
    }

    var body: some View {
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
                    ScoreEngine.undoLastPoint(in: &match)
                }
                .disabled(!display.canUndo)
                .frame(maxWidth: .infinity)

                Button {
                    isResetConfirmationShown = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .imageScale(.medium)
                }
                .tint(.red)
                .accessibilityLabel("Reset match")
            }
            .buttonStyle(.bordered)
            .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .confirmationDialog("Reset match?", isPresented: $isResetConfirmationShown) {
            Button("Reset Match", role: .destructive) {
                ScoreEngine.reset(&match)
            }
            Button("Cancel", role: .cancel) { }
        }
    }

    private func pointButton(for team: Team, display: TeamScoreDisplay) -> some View {
        Button {
            ScoreEngine.addPoint(to: team, in: &match)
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
