//
//  ContentView.swift
//  StarPoint
//
//  Created by Matteo Ercolino on 13/06/2026.
//

import SwiftUI

struct ContentView: View {
    private let storage = LocalMatchStore.shared
    private let settingsStorage = LocalMatchStore.shared

    @State private var syncTransport = WatchConnectivitySyncTransport()
    @State private var selectedTab: CompanionTab = .home
    @State private var activeMatch: Match?
    @State private var completedMatches: [CompletedMatch] = []
    @State private var settings = MatchSettings.default
    @State private var isResetSetupConfirmationShown = false
    @State private var isClearHistoryConfirmationShown = false

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView(
                    activeMatch: activeMatch,
                    lastMatch: completedMatches.last,
                    onNewMatch: { selectedTab = .newMatch }
                )
            }
            .tabItem {
                Label("Home", systemImage: "house")
            }
            .tag(CompanionTab.home)

            NavigationStack {
                NewMatchView(
                    settings: $settings,
                    onResetSetup: { isResetSetupConfirmationShown = true }
                )
            }
            .tabItem {
                Label("New Match", systemImage: "plus.circle")
            }
            .tag(CompanionTab.newMatch)

            NavigationStack {
                HistoryView(
                    matches: completedMatches,
                    onNewMatch: { selectedTab = .newMatch },
                    onClearHistory: { isClearHistoryConfirmationShown = true }
                )
            }
            .tabItem {
                Label("History", systemImage: "clock.arrow.circlepath")
            }
            .tag(CompanionTab.history)

            NavigationStack {
                SettingsView(
                    settings: $settings,
                    onResetSetup: { isResetSetupConfirmationShown = true }
                )
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape")
            }
            .tag(CompanionTab.settings)
        }
        .onAppear {
            configureSync()
            loadLocalMatches()
            syncTransport.activate()
            syncTransport.sendSettings(settings)
        }
        .onChange(of: settings) { _, newSettings in
            saveSettings(newSettings)
        }
        .confirmationDialog("Reset match setup?", isPresented: $isResetSetupConfirmationShown) {
            Button("Reset Setup", role: .destructive) {
                settings = .default
                saveSettings(.default)
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Player names and scoring defaults will return to Team A, Team B, and Star Point.")
        }
        .confirmationDialog("Clear match history?", isPresented: $isClearHistoryConfirmationShown) {
            Button("Clear History", role: .destructive) {
                storage.clearCompletedMatches()
                loadLocalMatches()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Completed matches stored on this iPhone will be removed.")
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
        activeMatch = storage.loadActiveMatch()
        completedMatches = storage.loadCompletedMatches()
    }

    private func saveSettings(_ newSettings: MatchSettings) {
        settingsStorage.saveMatchSettings(newSettings)
        syncTransport.sendSettings(newSettings)
    }
}

private enum CompanionTab: Hashable {
    case home
    case newMatch
    case history
    case settings
}

private struct HomeView: View {
    let activeMatch: Match?
    let lastMatch: CompletedMatch?
    let onNewMatch: () -> Void

    var body: some View {
        List {
            Section {
                CompanionHeroView()
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
            }

            Section(activeMatch == nil ? "Last Match" : "Current Match") {
                if let activeMatch {
                    MatchSummaryView(summary: MatchSummaryDisplay(match: activeMatch))
                } else if let lastMatch {
                    NavigationLink {
                        MatchDetailView(match: lastMatch)
                    } label: {
                        MatchSummaryView(summary: MatchSummaryDisplay(match: lastMatch))
                    }
                } else {
                    CompanionEmptyState(
                        title: "No Match",
                        systemImage: "applewatch",
                        message: "Set up players and scoring before the next match.",
                        actionTitle: "New Match",
                        actionSystemImage: "plus.circle.fill",
                        action: onNewMatch
                    )
                }
            }

            Section {
                Button(action: onNewMatch) {
                    Label("New Match", systemImage: "plus.circle.fill")
                        .font(.headline)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("StarPoint")
    }
}

private struct NewMatchView: View {
    @Binding var settings: MatchSettings
    let onResetSetup: () -> Void

    var body: some View {
        List {
            Section {
                MatchSetupSummaryView(settings: settings)
            }

            MatchSetupSections(settings: $settings)

            Section {
                Button(role: .destructive, action: onResetSetup) {
                    Label("Reset Setup", systemImage: "arrow.counterclockwise")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("New Match")
    }
}

private struct HistoryView: View {
    let matches: [CompletedMatch]
    let onNewMatch: () -> Void
    let onClearHistory: () -> Void

    var body: some View {
        List {
            if matches.isEmpty {
                Section {
                    CompanionEmptyState(
                        title: "No Completed Matches",
                        systemImage: "clock.arrow.circlepath",
                        message: "Finished matches saved on this iPhone will appear here.",
                        actionTitle: "New Match",
                        actionSystemImage: "plus.circle.fill",
                        action: onNewMatch
                    )
                }
            } else {
                Section {
                    ForEach(matches.reversed()) { match in
                        NavigationLink {
                            MatchDetailView(match: match)
                        } label: {
                            CompletedMatchRow(display: CompletedMatchDisplay(match: match))
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("History")
        .toolbar {
            if !matches.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive, action: onClearHistory) {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("Clear history")
                    .accessibilityHint("Removes completed matches stored on this iPhone after confirmation")
                }
            }
        }
    }
}

private struct MatchDetailView: View {
    let match: CompletedMatch

    private var display: MatchDetailDisplay {
        MatchDetailDisplay(match: match)
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text(display.title)
                        .font(.headline)
                        .lineLimit(2)
                    Text(display.finalScoreText)
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit()
                    Label(display.winnerText, systemImage: "trophy.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Final score")
                .accessibilityValue("\(display.title), \(display.finalScoreText), winner \(display.winnerText)")
            }

            Section("Teams") {
                detailRow("Team A", display.teamAText)
                detailRow("Team B", display.teamBText)
                detailRow("Team A Players", display.teamAPlayersText)
                detailRow("Team B Players", display.teamBPlayersText)
            }

            Section("Final Score") {
                detailRow("Sets", display.setsText)
                detailRow("Games", display.gamesText)
            }

            Section("Match") {
                detailRow("Scoring", display.scoringModeText)
                detailRow("Date", display.dateText)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(display.finalScoreText)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}

private struct SettingsView: View {
    @Binding var settings: MatchSettings
    let onResetSetup: () -> Void

    var body: some View {
        List {
            Section {
                MatchSetupSummaryView(settings: settings)
            }

            Section("Defaults") {
                Picker("Scoring", selection: $settings.scoringMode) {
                    ForEach(ScoringMode.allCases, id: \.self) { mode in
                        Text(mode.displayName)
                            .tag(mode)
                    }
                }
            }

            MatchSetupSections(settings: $settings, includesScoring: false)

            Section {
                Button(role: .destructive, action: onResetSetup) {
                    Label("Reset Defaults", systemImage: "arrow.counterclockwise")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Settings")
    }
}

private struct MatchSetupSections: View {
    @Binding var settings: MatchSettings
    var includesScoring = true

    var body: some View {
        Section("Team A") {
            TeamPlayersEditor(
                players: $settings.teamAPlayers,
                firstPrompt: "Player A1",
                secondPrompt: "Player A2"
            )
        }

        Section("Team B") {
            TeamPlayersEditor(
                players: $settings.teamBPlayers,
                firstPrompt: "Player B1",
                secondPrompt: "Player B2"
            )
        }

        if includesScoring {
            Section("Scoring") {
                Picker("Mode", selection: $settings.scoringMode) {
                    ForEach(ScoringMode.allCases, id: \.self) { mode in
                        Text(mode.displayName)
                            .tag(mode)
                    }
                }
            }
        }
    }
}

private struct MatchSetupSummaryView: View {
    let settings: MatchSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "person.2.fill")
                    .foregroundStyle(.green)
                Text("Match Setup")
                    .font(.headline)
                Spacer()
            }

            HStack(spacing: 12) {
                setupMetric(title: "Team A", value: settings.normalizedTeamAName)
                setupMetric(title: "Team B", value: settings.normalizedTeamBName)
            }

            setupMetric(title: "Scoring", value: settings.scoringMode.displayName)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Match setup")
        .accessibilityValue("Team A \(settings.normalizedTeamAName), Team B \(settings.normalizedTeamBName), scoring \(settings.scoringMode.displayName)")
    }

    private func setupMetric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TeamPlayersEditor: View {
    @Binding var players: TeamPlayers
    let firstPrompt: String
    let secondPrompt: String

    var body: some View {
        TextField(firstPrompt, text: $players.playerOneName)
            .textInputAutocapitalization(.words)
            .submitLabel(.next)
            .accessibilityLabel(firstPrompt)
        TextField(secondPrompt, text: $players.playerTwoName)
            .textInputAutocapitalization(.words)
            .submitLabel(.done)
            .accessibilityLabel(secondPrompt)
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
                    Text("Watch-first padel scoring.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

private struct CompanionEmptyState: View {
    let title: String
    let systemImage: String
    let message: String
    let actionTitle: String
    let actionSystemImage: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.title.weight(.semibold))
                .foregroundStyle(.secondary)
            VStack(spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button(action: action) {
                Label(actionTitle, systemImage: actionSystemImage)
                    .font(.headline)
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .accessibilityElement(children: .contain)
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
        .accessibilityElement(children: .combine)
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
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ContentView()
}
