import Foundation
import FoundationModels

/// Guided generation: the model can only answer with one of these cases.
@Generable
enum GeneratedKudoArea: String, CaseIterable {
    case work, health, learning, people, creativity, other

    var area: KudoArea { KudoArea(rawValue: rawValue) ?? .other }
}

/// Tags with Apple's on-device model, so the text never leaves the iPhone.
@MainActor
final class OnDeviceAreaTagger: AreaTagging {
    private let model = SystemLanguageModel.default

    var isAvailable: Bool { model.isAvailable }

    func area(for text: String) async throws -> KudoArea {
        // A fresh session per kudo: one kudo must not influence the next.
        let session = LanguageModelSession(
            model: model,
            instructions: "Classify a personal achievement into the area of life it belongs to."
        )
        let response = try await session.respond(
            to: "Achievement: \(text)",
            generating: GeneratedKudoArea.self
        )
        return response.content.area
    }
}
