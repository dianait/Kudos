import AppIntents
import Foundation

/// Opens Kudos on the editor, ready to write a kudo. Behind the widget's
/// "New kudo" button and the Control Center control. Compiled into the app
/// and the widget (Shared): the system runs it in the app, which it opens.
struct NewKudoIntent: AppIntent {
    static let title: LocalizedStringResource = "intent_new_kudo_title"
    static let description = IntentDescription("intent_new_kudo_description")
    static let openAppWhenRun = true
    // "Add a kudo" (AddKudoIntent) is the one people find in Shortcuts.
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        EditorOpenRequest.shared.isPending = true
        return .result()
    }
}

/// Set by `NewKudoIntent`; the main screen opens the editor and clears it.
@MainActor
@Observable
final class EditorOpenRequest {
    static let shared = EditorOpenRequest()
    var isPending = false
}
