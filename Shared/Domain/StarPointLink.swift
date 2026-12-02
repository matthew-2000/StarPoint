import Foundation

/// Deep links shared by the apps and their widgets.
enum StarPointLink {
    static let scheme = "starpoint"
    /// Opens the Watch app and starts a quick match unless one is already active.
    static let quickMatch = URL(string: "starpoint://quick-match")!
    /// Opens the iPhone app on the match currently scored on Watch.
    static let liveMatch = URL(string: "starpoint://live-match")!

    static func isQuickMatch(_ url: URL) -> Bool { url.scheme == scheme && url.host == "quick-match" }
}
