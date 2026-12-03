import Foundation
import FoundationModels

/// Writes recaps with Apple's on-device model (SystemLanguageModel), never the
/// cloud one: the kudos stay on the iPhone.
@MainActor
final class OnDeviceRecapWriter: RecapWriting {
    private let model = SystemLanguageModel.default

    var isAvailable: Bool { model.isAvailable }

    func write(prompt: String, instructions: String) async throws -> String {
        let session = LanguageModelSession(model: model, instructions: instructions)
        let response = try await session.respond(to: prompt)
        return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
