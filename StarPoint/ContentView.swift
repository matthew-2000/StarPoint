//
//  ContentView.swift
//  StarPoint
//
//  Created by Matteo Ercolino on 13/06/2026.
//

import SwiftUI

struct ContentView: View {
    private let storage = UserDefaultsActiveMatchStorage()
    private let settingsStorage = UserDefaultsMatchSettingsStorage()

    @State private var syncTransport = WatchConnectivitySyncTransport()
    @State private var matchSummary: MatchSummaryDisplay?
    @State private var matchSummaryTitle = "Current Match"
    @State private var completedMatchCount = 0
    @State private var completedMatchDisplays: [CompletedMatchDisplay] = []
    @State private var settings = MatchSettings.default

    var body: some View {
        NavigationStack {
            List {
                Section {
                    CompanionHeroView()
                        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                }

                Section(matchSummaryTitle) {
                    if let matchSummary {
                        MatchSummaryView(summary: matchSummary)
                    } else {
                        ContentUnavailableView(
                            "No Match",
                            systemImage: "applewatch",
                            description: Text("Start or finish matches on Apple Watch.")
                        )
                    }
                }

                Section("Match History") {
                    if completedMatchDisplays.isEmpty {
                        ContentUnavailableView(
                            "No Completed Matches",
                            systemImage: "clock.arrow.circlepath",
                            description: Text("Completed matches will appear here.")
                        )
                    } else {
                        Label("\(completedMatchCount) saved matches", systemImage: "clock.arrow.circlepath")

                        ForEach(completedMatchDisplays) { match in
                            CompletedMatchRow(display: match)
                        }
                    }
                }

                Section("Settings") {
                    TextField("Team A", text: $settings.teamAName)
                        .textInputAutocapitalization(.words)
                    TextField("Team B", text: $settings.teamBName)
                        .textInputAutocapitalization(.words)

                    Picker("Scoring", selection: $settings.scoringMode) {
                        ForEach(ScoringMode.allCases, id: \.self) { mode in
                            Text(mode.displayName)
                                .tag(mode)
                        }
                    }

                    Text("Saved locally. Apple Watch uses these settings when sync is available.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("StarPoint")
            .onAppear {
                configureSync()
                loadLocalMatches()
                syncTransport.activate()
                syncTransport.sendSettings(settings)
            }
            .onChange(of: settings) { _, newSettings in
                settingsStorage.saveMatchSettings(newSettings)
                syncTransport.sendSettings(newSettings)
            }
        }
    }

    private func configureSync() {
        syncTransport.onCompletedMatchReceived = { match in
            storage.saveCompletedMatch(match)
            loadLocalMatches()
        }
    }

    private func loadLocalMatches() {
        settings = settingsStorage.loadMatchSettings()

        let completedMatches = storage.loadCompletedMatches()
        completedMatchCount = completedMatches.count
        completedMatchDisplays = completedMatches
            .reversed()
            .map { CompletedMatchDisplay(match: $0) }

        if let activeMatch = storage.loadActiveMatch() {
            matchSummary = MatchSummaryDisplay(match: activeMatch)
            matchSummaryTitle = "Current Match"
        } else if let lastMatch = completedMatches.last {
            matchSummary = MatchSummaryDisplay(match: lastMatch)
            matchSummaryTitle = "Last Match"
        } else {
            matchSummary = nil
            matchSummaryTitle = "Current Match"
        }
    }
}

private struct CompanionHeroView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: "applewatch")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.green)
                    .frame(width: 52, height: 52)
                    .background(.green.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 5) {
                    Text("StarPoint")
                        .font(.title.weight(.bold))
                    Text("Padel scoring from your wrist.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            Text("Score fast on Apple Watch. Use iPhone for setup and match review.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                heroBadge("Watch-first", systemImage: "applewatch")
                heroBadge("Local", systemImage: "lock.fill")
            }
        }
        .padding(.vertical, 8)
    }

    private func heroBadge(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.green)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.green.opacity(0.10), in: Capsule())
    }
}

private struct CompletedMatchRow: View {
    let display: CompletedMatchDisplay

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(display.teamsText)
                    .font(.headline)
                Spacer()
                Text(display.dateText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 14) {
                historyMetric(title: "Sets", value: display.setsText)
                historyMetric(title: "Games", value: display.gamesText)
                Text(display.scoringModeText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func historyMetric(title: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .foregroundStyle(.secondary)
            Text(value)
                .monospacedDigit()
        }
        .font(.caption.weight(.medium))
    }
}

private struct MatchSummaryView: View {
    let summary: MatchSummaryDisplay

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(summary.title)
                .font(.headline)
            Text(summary.statusText)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 16) {
                scoreMetric(title: "Points", value: summary.pointsText)
                scoreMetric(title: "Games", value: summary.gamesText)
                scoreMetric(title: "Sets", value: summary.setsText)
            }
        }
        .padding(.vertical, 4)
    }

    private func scoreMetric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.body.weight(.semibold))
                .monospacedDigit()
        }
    }
}

#Preview {
    ContentView()
}
