import Testing
import Foundation
@testable import kudos

@Suite("AddPhotoAccomplishmentUseCase Tests")
@MainActor
struct AddPhotoAccomplishmentUseCaseTests {

    private let samplePhoto = Data([0x89, 0x50, 0x4E, 0x47])

    @Test("Saves photo data with nil text when no caption provided")
    func savesPhotoWithNilCaption() throws {
        let repository = FakeAccomplishmentRepository()
        let sut = AddPhotoAccomplishmentUseCase(repository: repository)

        try sut.execute(photoData: samplePhoto, caption: nil)

        let saved = try #require(repository.lastSaved)
        #expect(saved.photoData == samplePhoto)
        #expect(saved.text == nil)
        #expect(AccomplishmentColor.availableColorStrings.contains(saved.color))
    }

    @Test("Saves photo with trimmed caption as text")
    func savesPhotoWithTrimmedCaption() throws {
        let repository = FakeAccomplishmentRepository()
        let sut = AddPhotoAccomplishmentUseCase(repository: repository)

        try sut.execute(photoData: samplePhoto, caption: "  Mi foto  ")

        #expect(repository.lastSaved?.text == "Mi foto")
    }

    @Test("Treats whitespace-only caption as nil text")
    func treatsWhitespaceCaptionAsNil() throws {
        let repository = FakeAccomplishmentRepository()
        let sut = AddPhotoAccomplishmentUseCase(repository: repository)

        try sut.execute(photoData: samplePhoto, caption: "   ")

        #expect(repository.lastSaved?.text == nil)
    }

    @Test("Treats empty caption as nil text")
    func treatsEmptyCaptionAsNil() throws {
        let repository = FakeAccomplishmentRepository()
        let sut = AddPhotoAccomplishmentUseCase(repository: repository)

        try sut.execute(photoData: samplePhoto, caption: "")

        #expect(repository.lastSaved?.text == nil)
    }

    @Test("Throws textTooLong when caption exceeds max characters")
    func throwsTextTooLongWhenCaptionExceedsMax() {
        let sut = AddPhotoAccomplishmentUseCase(repository: FakeAccomplishmentRepository())
        let longCaption = String(repeating: "a", count: Limits.maxCharacters + 1)

        #expect(throws: ValidationError.textTooLong(maxLength: Limits.maxCharacters)) {
            try sut.execute(photoData: samplePhoto, caption: longCaption)
        }
    }

    @Test("Does not save when caption validation fails")
    func doesNotSaveWhenValidationFails() {
        let repository = FakeAccomplishmentRepository()
        let sut = AddPhotoAccomplishmentUseCase(repository: repository)
        let longCaption = String(repeating: "a", count: Limits.maxCharacters + 1)

        try? sut.execute(photoData: samplePhoto, caption: longCaption)

        #expect(repository.lastSaved == nil)
    }
}
