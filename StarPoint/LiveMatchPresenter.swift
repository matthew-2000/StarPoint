import ActivityKit
import Foundation
import WidgetKit

/// Shows the Watch's live score on iPhone: shared widget snapshot plus a Live Activity.
/// Everything here is display-only; the archive only changes through durable results.
@MainActor
final class LiveMatchPresenter {
    static let shared = LiveMatchPresenter()
    private init() {}

    func receive(_ snapshot: LiveMatchSnapshot) {
        guard LiveMatchShare.save(snapshot) else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: LiveMatchWidgetKind.home)
        Task { await updateActivity(snapshot) }
    }

    /// Called when the app comes to the foreground, the only moment iOS lets an app
    /// start a Live Activity without a push server.
    func refresh() {
        guard let snapshot = LiveMatchShare.load() else { return }
        if !snapshot.isCurrent() {
            Task { await endAll(except: nil, final: snapshot.phase == .ended ? snapshot : nil) }
            return
        }
        Task { await updateActivity(snapshot) }
    }

    private func updateActivity(_ snapshot: LiveMatchSnapshot) async {
        await endAll(except: snapshot.phase == .ended ? nil : snapshot.matchID, final: nil)
        let activity = Activity<StarPointMatchAttributes>.activities.first { $0.attributes.matchID == snapshot.matchID }
        let content = ActivityContent(state: snapshot, staleDate: snapshot.updatedAt.addingTimeInterval(30 * 60))
        switch snapshot.phase {
        case .ended:
            await activity?.end(content, dismissalPolicy: .after(.now.addingTimeInterval(15 * 60)))
        case .playing, .decided:
            if let activity {
                await activity.update(content)
            } else if ActivityAuthorizationInfo().areActivitiesEnabled {
                // Fails quietly in the background; the next foreground refresh retries.
                _ = try? Activity.request(attributes: StarPointMatchAttributes(matchID: snapshot.matchID), content: content)
            }
        }
    }

    private func endAll(except matchID: UUID?, final: LiveMatchSnapshot?) async {
        for activity in Activity<StarPointMatchAttributes>.activities where activity.attributes.matchID != matchID {
            let state = final.flatMap { $0.matchID == activity.attributes.matchID ? $0 : nil } ?? activity.content.state
            await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .immediate)
        }
    }
}
