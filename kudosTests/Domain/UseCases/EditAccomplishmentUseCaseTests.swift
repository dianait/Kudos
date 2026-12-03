import Testing
import Foundation
@testable import kudos

@Suite("EditAccomplishmentUseCase Tests")
@MainActor
struct EditAccomplishmentUseCaseTests {

    @Test("updates trimmed text of a text kudo")
    func updatesTrimmedText() throws {
        let repository = FakeAccomplishmentRepository(items: [])
        let sut = EditAccomplishmentUseCase(repository: repository)

        try sut.execute(item: makeItem(id: "a"), newText: "  Nuevo texto \n")

        #expect(repository.lastTextUpdate?.id == "a")
        #expect(repository.lastTextUpdate?.text == "Nuevo texto")
    }

    @Test("rejects empty text on a text-only kudo")
    func rejectsEmptyTextWithoutPhoto() {
        let repository = FakeAccomplishmentRepository(items: [])
        let sut = EditAccomplishmentUseCase(repository: repository)

        #expect(throws: ValidationError.emptyText) {
            try sut.execute(item: makeItem(id: "a"), newText: "   ")
        }
        #expect(repository.lastTextUpdate == nil)
    }

    @Test("allows clearing the caption of a photo kudo")
    func allowsEmptyCaptionWithPhoto() throws {
        let repository = FakeAccomplishmentRepository(items: [])
        let sut = EditAccomplishmentUseCase(repository: repository)

        try sut.execute(item: makeItem(id: "p", photo: Data([0x01])), newText: "  ")

        #expect(repository.lastTextUpdate?.text == "")
    }

    @Test("rejects text over the limit", arguments: [false, true])
    func rejectsTooLongText(hasPhoto: Bool) {
        let repository = FakeAccomplishmentRepository(items: [])
        let sut = EditAccomplishmentUseCase(repository: repository)
        let tooLong = String(repeating: "a", count: AccomplishmentValidator.maxTextLength + 1)

        #expect(throws: ValidationError.textTooLong(maxLength: AccomplishmentValidator.maxTextLength)) {
            try sut.execute(item: makeItem(id: "a", photo: hasPhoto ? Data([0x01]) : nil), newText: tooLong)
        }
        #expect(repository.lastTextUpdate == nil)
    }

    private func makeItem(id: String, photo: Data? = nil) -> AccomplishmentItem {
        AccomplishmentItem(id: id, date: Date(), text: "Antes", colorHex: "blue", photoData: photo)
    }
}


@Suite("AccomplishmentItem")
struct AccomplishmentItemTests {
    private let original = AccomplishmentItem(
        id: "a", date: Date(timeIntervalSince1970: 0), text: "Antes", colorHex: "blue", photoData: nil
    )

    @Test("An edited kudo is not equal to its old version")
    func editedTextIsAChange() {
        let edited = AccomplishmentItem(
            id: original.id, date: original.date, text: "Después",
            colorHex: original.colorHex, photoData: original.photoData
        )

        #expect(edited != original)
        #expect([edited] != [original])
    }

    @Test("The same kudo is equal and hashes the same")
    func sameKudoIsEqual() {
        let copy = AccomplishmentItem(
            id: original.id, date: original.date, text: original.text,
            colorHex: original.colorHex, photoData: original.photoData
        )

        #expect(copy == original)
        #expect(copy.hashValue == original.hashValue)
    }
}
