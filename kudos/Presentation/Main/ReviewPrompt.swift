import Foundation

/// When to ask for an App Store rating: right after a kudo saved in the app,
/// once the jar shows Kudos is a habit, and at most once per app version.
/// The system prompt is also capped by Apple (three times a year) and may not
/// appear at all, so this only decides when asking is reasonable.
enum ReviewPrompt {
    static let minimumKudos = 10

    static func shouldAsk(kudoCount: Int, lastAskedVersion: String, currentVersion: String) -> Bool {
        kudoCount >= minimumKudos && !currentVersion.isEmpty && lastAskedVersion != currentVersion
    }

    static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }
}
