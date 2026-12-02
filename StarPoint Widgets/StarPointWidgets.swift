import ActivityKit
import SwiftUI
import WidgetKit

// MARK: Home and lock screen widget

struct LiveMatchEntry: TimelineEntry {
    let date: Date
    let snapshot: LiveMatchSnapshot?
    /// Shown only while the Watch match is recent enough to be trusted as current.
    var live: LiveMatchSnapshot? { snapshot.flatMap { $0.isCurrent(at: date) ? $0 : nil } }
}

struct LiveMatchProvider: TimelineProvider {
    func placeholder(in context: Context) -> LiveMatchEntry { LiveMatchEntry(date: .now, snapshot: nil) }
    func getSnapshot(in context: Context, completion: @escaping (LiveMatchEntry) -> Void) {
        completion(LiveMatchEntry(date: .now, snapshot: LiveMatchShare.load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<LiveMatchEntry>) -> Void) {
        let snapshot = LiveMatchShare.load()
        var entries = [LiveMatchEntry(date: .now, snapshot: snapshot)]
        // Drop the live view once the snapshot goes stale, even without a new reload.
        if let snapshot, snapshot.isCurrent() {
            entries.append(LiveMatchEntry(date: snapshot.updatedAt.addingTimeInterval(LiveMatchSnapshot.freshness), snapshot: snapshot))
        }
        completion(Timeline(entries: entries, policy: .never))
    }
}

struct LiveMatchWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: LiveMatchEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular: rectangular
            case .accessoryCircular: circular
            case .accessoryInline: inline
            default: system
            }
        }
        .widgetURL(StarPointLink.liveMatch)
        .containerBackground(for: .widget) {
            if family == .systemSmall || family == .systemMedium { NightCourtSurface(cornerRadius: 0) } else { Color.clear }
        }
    }

    @ViewBuilder private var system: some View {
        if let live = entry.live {
            let small = family == .systemSmall
            VStack(alignment: .leading, spacing: small ? 6 : 10) {
                LiveStatusLine(snapshot: live, showsSetScore: small)
                Spacer(minLength: 0)
                LiveScoreRows(snapshot: live,
                              nameFont: small ? .caption.weight(.semibold) : .subheadline.weight(.semibold),
                              pointsFont: .scoreboard(small ? .headline : .title2, weight: .black),
                              showsCompletedSets: !small)
            }
            .environment(\.colorScheme, .dark)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(liveScoreAccessibility(live))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill").foregroundStyle(Theme.lime)
                    Text("StarPoint").font(.headline.width(.expanded)).foregroundStyle(.white)
                }
                Spacer(minLength: 0)
                Text(L10n.text("No match in progress", "Nessuna partita in corso")).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                Text(L10n.text("Start scoring on Apple Watch: the score appears here.", "Inizia a segnare sull'Apple Watch: il punteggio comparirà qui."))
                    .font(.caption).foregroundStyle(.white.opacity(0.65)).lineLimit(3)
            }
            .environment(\.colorScheme, .dark)
        }
    }

    @ViewBuilder private var rectangular: some View {
        if let live = entry.live {
            VStack(alignment: .leading, spacing: 2) {
                compactRow(live, .teamA).widgetAccentable()
                compactRow(live, .teamB)
                Text(live.phase == .decided ? L10n.text("Match decided", "Partita decisa") : "Set \(live.teamASets)–\(live.teamBSets) · Game \(live.teamAGames)–\(live.teamBGames)")
                    .font(.caption)
            }
            .lineLimit(1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(liveScoreAccessibility(live))
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Label("StarPoint", systemImage: "star.fill").font(.headline).widgetAccentable()
                Text(L10n.text("No match in progress", "Nessuna partita in corso")).font(.caption)
            }
        }
    }

    @ViewBuilder private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let live = entry.live, live.phase == .playing {
                VStack(spacing: 0) {
                    Text(live.teamAPoints).font(.scoreboard(.caption, weight: .black)).widgetAccentable()
                    Text(live.teamBPoints).font(.scoreboard(.caption, weight: .regular))
                }
                .monospacedDigit()
                .accessibilityLabel(liveScoreAccessibility(live))
            } else {
                Image(systemName: "star.fill").font(.title3)
                    .accessibilityLabel("StarPoint")
            }
        }
    }

    @ViewBuilder private var inline: some View {
        if let live = entry.live {
            // One short line has no room for four names: score only, Team A first as everywhere.
            Text(live.phase == .playing ? "\(live.teamAPoints)–\(live.teamBPoints) · Game \(live.teamAGames)–\(live.teamBGames)" : "Set \(live.teamASets)–\(live.teamBSets)")
        } else {
            Label(L10n.text("No match in progress", "Nessuna partita in corso"), systemImage: "star.fill")
        }
    }

    private func compactRow(_ live: LiveMatchSnapshot, _ team: Team) -> some View {
        // First names keep both players of a side on one lock-screen line; the
        // points sit apart so a long name shrinks instead of hiding the score.
        let names = TeamNames.short(live.playerNames(team))
        let name = names.isEmpty ? team.localizedName : names.joined(separator: " · ")
        return HStack(spacing: 6) {
            Text(name + (live.winner == team ? " ✓" : "")).minimumScaleFactor(0.6)
            Spacer(minLength: 2)
            if live.phase == .playing {
                Text(team == .teamA ? live.teamAPoints : live.teamBPoints).monospacedDigit()
            }
        }
        .font(.headline)
    }
}

struct LiveMatchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: LiveMatchWidgetKind.home, provider: LiveMatchProvider()) { entry in
            LiveMatchWidgetView(entry: entry)
        }
        .configurationDisplayName(L10n.text("Match in progress", "Partita in corso"))
        .description(L10n.text("The score of the match you are recording on Apple Watch.", "Il punteggio della partita che stai registrando sull'Apple Watch."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

// MARK: Live Activity

struct LiveMatchActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StarPointMatchAttributes.self) { context in
            VStack(alignment: .leading, spacing: 10) {
                LiveStatusLine(snapshot: context.state)
                LiveScoreRows(snapshot: context.state, nameFont: .footnote.weight(.semibold))
            }
            .padding(16)
            .environment(\.colorScheme, .dark)
            .activityBackgroundTint(Theme.night)
            .activitySystemActionForegroundColor(Theme.lime)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(liveScoreAccessibility(context.state))
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        LiveStatusLine(snapshot: state)
                        LiveScoreRows(snapshot: state, nameFont: .footnote.weight(.semibold), pointsFont: .scoreboard(.title3, weight: .black))
                    }
                    .environment(\.colorScheme, .dark)
                }
            } compactLeading: {
                Text(state.phase == .playing ? state.teamAPoints : "\(state.teamASets)")
                    .font(.scoreboard(.caption, weight: .black)).monospacedDigit().foregroundStyle(Theme.lime)
            } compactTrailing: {
                Text(state.phase == .playing ? state.teamBPoints : "\(state.teamBSets)")
                    .font(.scoreboard(.caption, weight: .black)).monospacedDigit().foregroundStyle(Theme.coral)
            } minimal: {
                Image(systemName: "star.fill").foregroundStyle(Theme.lime)
            }
            .widgetURL(StarPointLink.liveMatch)
            .keylineTint(Theme.lime)
        }
    }
}

@main
struct StarPointWidgets: WidgetBundle {
    var body: some Widget {
        LiveMatchWidget()
        LiveMatchActivityWidget()
    }
}
