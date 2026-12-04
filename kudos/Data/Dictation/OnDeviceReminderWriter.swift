import Foundation
import FoundationModels

/// Writes the weekly reminder with Apple's on-device model: the kudos never
/// leave the iPhone.
@MainActor
final class OnDeviceReminderWriter: ReminderWriting {
    private let model = SystemLanguageModel.default

    var isAvailable: Bool { model.isAvailable }

    func body(forKudos texts: [String], languageCode: String) async throws -> String {
        let language = languageCode == "es" ? "Spanish" : "English"
        let session = LanguageModelSession(
            model: model,
            instructions: """
            You write the body of a short, warm notification for a personal achievements app. \
            Write in \(language), one sentence of at most \(WeeklyReminderComposer.maxBodyCharacters) characters, \
            at most one emoji. Say how many kudos the user saved this week and mention one of them. \
            Do not invent anything. Reply with the sentence only.
            """
        )
        let list = texts.map { "- \($0)" }.joined(separator: "\n")
        let prompt = "Kudos this week (\(texts.count)):\n\(list)"
        let response = try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.7))
        return response.content
    }
}
