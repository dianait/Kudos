import Foundation

@MainActor
final class AddAccomplishmentUseCase {
    private let repository: AccomplishmentRepositoryProtocol

    init(repository: AccomplishmentRepositoryProtocol) {
        self.repository = repository
    }

    /// With a photo, an empty caption is allowed and saved as `nil`. Without one, the text is required.
    func execute(text: String, photoData: Data? = nil) throws {
        let validatedText: String?
        if photoData != nil {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            validatedText = trimmed.isEmpty ? nil : try AccomplishmentValidator.validateText(trimmed)
        } else {
            validatedText = try AccomplishmentValidator.validateText(text)
        }
        let accomplishment = NewAccomplishment(
            text: validatedText,
            photoData: photoData,
            color: AccomplishmentColor.randomColorString(),
            date: Date()
        )
        try repository.save(accomplishment)
    }
}
