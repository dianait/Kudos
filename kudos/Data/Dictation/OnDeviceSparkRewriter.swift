import Foundation
import FoundationModels

/// Rewrites with Apple's on-device model (SystemLanguageModel), never the
/// cloud one: the dictated text stays on the iPhone.
@MainActor
final class OnDeviceSparkRewriter: SparkRewriting {
    private let model = SystemLanguageModel.default

    var isAvailable: Bool { model.isAvailable }

    func rewrite(_ transcript: String, level: SparkLevel, languageCode: String) async throws -> String {
        guard let prompt = level.prompt(for: transcript) else { return transcript }
        // A fresh session per rewrite: each level rewrites the original text, not an earlier try.
        let session = LanguageModelSession(
            model: model,
            instructions: SparkLevel.instructions(maxCharacters: Limits.maxCharacters, language: languageCode)
        )
        let response = try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.9))
        return SparkOutput.clean(response.content, maxCharacters: Limits.maxCharacters)
    }
}
