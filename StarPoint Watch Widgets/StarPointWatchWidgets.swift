import SwiftUI
import WidgetKit

/// Watch complication that opens StarPoint straight into a quick match.
/// It shows no score: active scoring lives in the app, which handles the link.
struct QuickMatchEntry: TimelineEntry {
    let date: Date
}

struct QuickMatchProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickMatchEntry { QuickMatchEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (QuickMatchEntry) -> Void) { completion(QuickMatchEntry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickMatchEntry>) -> Void) {
        completion(Timeline(entries: [QuickMatchEntry(date: .now)], policy: .never))
    }
}

struct QuickMatchComplicationView: View {
    @Environment(\.widgetFamily) private var family
    var entry: QuickMatchEntry

    var body: some View {
        content
            .widgetURL(StarPointLink.quickMatch)
            .containerBackground(for: .widget) { Theme.night }
            .accessibilityLabel(L10n.text("Start a StarPoint quick match", "Avvia una partita rapida StarPoint"))
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryRectangular:
            HStack(spacing: 8) {
                mark.font(.title3)
                VStack(alignment: .leading, spacing: 1) {
                    Text("StarPoint").font(.headline.width(.expanded)).widgetAccentable()
                    Text(L10n.text("Quick match", "Partita rapida")).font(.caption)
                }
                Spacer(minLength: 0)
            }
        case .accessoryInline:
            Label(L10n.text("Quick match", "Partita rapida"), systemImage: "star.fill")
        case .accessoryCorner:
            mark.font(.title3)
                .widgetLabel(L10n.text("Play", "Gioca"))
        default:
            ZStack {
                AccessoryWidgetBackground()
                mark.font(.title3)
            }
        }
    }

    private var mark: some View {
        Image(systemName: "star.fill")
            .fontWeight(.black)
            .foregroundStyle(Theme.lime)
            .widgetAccentable()
    }
}

struct QuickMatchComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StarPointQuickMatch", provider: QuickMatchProvider()) { entry in
            QuickMatchComplicationView(entry: entry)
        }
        .configurationDisplayName(L10n.text("Quick match", "Partita rapida"))
        .description(L10n.text("Opens StarPoint and starts a match with your saved players and rules.", "Apre StarPoint e avvia una partita con giocatori e regole salvati."))
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct StarPointWatchWidgets: WidgetBundle {
    var body: some Widget {
        QuickMatchComplication()
    }
}
