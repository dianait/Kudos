import Testing
import Foundation
@testable import kudos

@Suite("AddAccomplishmentUseCase Tests")
@MainActor
struct AddAccomplishmentUseCaseTests {

    @Test("Saves accomplishment with validated text and a valid color")
    func savesWithValidText() throws {
        let repository = FakeAccomplishmentRepository()
        let sut = AddAccomplishmentUseCase(repository: repository)

        try sut.execute(text: "Terminé el proyecto")

        let saved = try #require(repository.lastSaved)
        #expect(saved.text == "Terminé el proyecto")
        #expect(AccomplishmentColor.availableColorStrings.contains(saved.color))
        #expect(saved.photoData == nil)
    }

    @Test("Trims whitespace from text before saving")
    func trimsWhitespaceBeforeSaving() throws {
        let repository = FakeAccomplishmentRepository()
        let sut = AddAccomplishmentUseCase(repository: repository)

        try sut.execute(text: "  Mi logro  ")

        #expect(repository.lastSaved?.text == "Mi logro")
    }

    @Test("Throws emptyText for empty string")
    func throwsEmptyTextForEmptyString() {
        let sut = AddAccomplishmentUseCase(repository: FakeAccomplishmentRepository())

        #expect(throws: ValidationError.emptyText) {
            try sut.execute(text: "")
        }
    }

    @Test("Throws emptyText for whitespace-only string")
    func throwsEmptyTextForWhitespace() {
        let sut = AddAccomplishmentUseCase(repository: FakeAccomplishmentRepository())

        #expect(throws: ValidationError.emptyText) {
            try sut.execute(text: "   ")
        }
    }

    @Test("Throws textTooLong when text exceeds max characters")
    func throwsTextTooLongWhenTextExceedsMax() {
        let sut = AddAccomplishmentUseCase(repository: FakeAccomplishmentRepository())
        let longText = String(repeating: "a", count: Limits.maxCharacters + 1)

        #expect(throws: ValidationError.textTooLong(maxLength: Limits.maxCharacters)) {
            try sut.execute(text: longText)
        }
    }

    @Test("Does not save when validation fails")
    func doesNotSaveWhenValidationFails() {
        let repository = FakeAccomplishmentRepository()
        let sut = AddAccomplishmentUseCase(repository: repository)

        try? sut.execute(text: "")

        #expect(repository.lastSaved == nil)
    }

    // MARK: - With photo

    private let samplePhoto = Data([0x89, 0x50, 0x4E, 0x47])

    @Test("Saves photo data with nil text when caption is missing or blank", arguments: ["", "   ", "\n\t"])
    func savesPhotoWithBlankCaptionAsNil(caption: String) throws {
        let repository = FakeAccomplishmentRepository()
        let sut = AddAccomplishmentUseCase(repository: repository)

        try sut.execute(text: caption, photoData: samplePhoto)

        let saved = try #require(repository.lastSaved)
        #expect(saved.photoData == samplePhoto)
        #expect(saved.text == nil)
        #expect(AccomplishmentColor.availableColorStrings.contains(saved.color))
    }

    @Test("Saves photo with trimmed caption as text")
    func savesPhotoWithTrimmedCaption() throws {
        let repository = FakeAccomplishmentRepository()
        let sut = AddAccomplishmentUseCase(repository: repository)

        try sut.execute(text: "  Mi foto  ", photoData: samplePhoto)

        #expect(repository.lastSaved?.text == "Mi foto")
        #expect(repository.lastSaved?.photoData == samplePhoto)
    }

    @Test("Throws textTooLong and does not save when photo caption exceeds max characters")
    func throwsTextTooLongForPhotoCaption() {
        let repository = FakeAccomplishmentRepository()
        let sut = AddAccomplishmentUseCase(repository: repository)
        let longCaption = String(repeating: "a", count: Limits.maxCharacters + 1)

        #expect(throws: ValidationError.textTooLong(maxLength: Limits.maxCharacters)) {
            try sut.execute(text: longCaption, photoData: samplePhoto)
        }
        #expect(repository.lastSaved == nil)
    }
}
