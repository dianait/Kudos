import Testing
import Foundation
@testable import kudos

@MainActor
private final class FakeAreaTagger: AreaTagging {
    var isAvailable = true
    var result: KudoArea = .work
    var failingTexts: Set<String> = []
    private(set) var taggedTexts: [String] = []

    func area(for text: String) async throws -> KudoArea {
        taggedTexts.append(text)
        if failingTexts.contains(text) { throw TestError.generic }
        return result
    }
}

@Suite("TagAccomplishmentAreaUseCase Tests")
@MainActor
struct TagAccomplishmentAreaUseCaseTests {
    private func item(_ id: String, text: String, photo: Data? = nil, area: KudoArea? = nil) -> AccomplishmentItem {
        AccomplishmentItem(id: id, date: Date(), text: text, colorHex: "blue", photoData: photo, area: area)
    }

    @Test("tags kudos that have text and no area")
    func tagsUntagged() async throws {
        let repository = FakeAccomplishmentRepository(items: [item("1", text: "Corrí 10 km")])
        let tagger = FakeAreaTagger()
        tagger.result = .health
        let sut = TagAccomplishmentAreaUseCase(repository: repository, tagger: tagger)

        let count = try await sut.tagUntagged()

        #expect(count == 1)
        #expect(repository.items.first?.area == .health)
    }

    @Test("skips tagged kudos and photo-only kudos")
    func skipsTaggedAndPhotoOnly() async throws {
        let repository = FakeAccomplishmentRepository(items: [
            item("1", text: "Ya con área", area: .people),
            item("2", text: "", photo: Data([1]))
        ])
        let tagger = FakeAreaTagger()
        let sut = TagAccomplishmentAreaUseCase(repository: repository, tagger: tagger)

        let count = try await sut.tagUntagged()

        #expect(count == 0)
        #expect(tagger.taggedTexts.isEmpty)
        #expect(repository.items.first?.area == .people)
    }

    @Test("does nothing without Apple Intelligence")
    func unavailable() async throws {
        let repository = FakeAccomplishmentRepository(items: [item("1", text: "Texto")])
        let tagger = FakeAreaTagger()
        tagger.isAvailable = false
        let sut = TagAccomplishmentAreaUseCase(repository: repository, tagger: tagger)

        #expect(sut.isAvailable == false)
        #expect(try await sut.tagUntagged() == 0)
        #expect(repository.items.first?.area == nil)
    }

    @Test("a text the model failed on is not sent again in the same session")
    func failureNotRetried() async throws {
        let repository = FakeAccomplishmentRepository(items: [item("1", text: "Falla")])
        let tagger = FakeAreaTagger()
        tagger.failingTexts = ["Falla"]
        let sut = TagAccomplishmentAreaUseCase(repository: repository, tagger: tagger)

        try await sut.tagUntagged()
        try await sut.tagUntagged()

        #expect(tagger.taggedTexts == ["Falla"])
    }

    @Test("a text the model fails on stays untagged and the others still get tagged")
    func failureIsSkipped() async throws {
        let repository = FakeAccomplishmentRepository(items: [
            item("1", text: "Falla"), item("2", text: "Funciona")
        ])
        let tagger = FakeAreaTagger()
        tagger.failingTexts = ["Falla"]
        let sut = TagAccomplishmentAreaUseCase(repository: repository, tagger: tagger)

        let count = try await sut.tagUntagged()

        #expect(count == 1)
        #expect(repository.items.first { $0.id == "1" }?.area == nil)
        #expect(repository.items.first { $0.id == "2" }?.area == .work)
    }

    @Test("setArea stores and clears the area by hand")
    func manualChange() throws {
        let original = item("1", text: "Texto")
        let repository = FakeAccomplishmentRepository(items: [original])
        let sut = TagAccomplishmentAreaUseCase(repository: repository, tagger: FakeAreaTagger())

        try sut.setArea(.creativity, for: original)
        #expect(repository.items.first?.area == .creativity)
        try sut.setArea(nil, for: original)
        #expect(repository.items.first?.area == nil)
    }

    @Test("area survives the backup round trip and an unknown value is dropped")
    func backupArea() {
        let tagged = item("1", text: "Texto", area: .learning)
        let backup = tagged.toBackup()
        #expect(backup.area == "learning")
        #expect(ImportBackupUseCase.validatedItem(from: backup)?.area == .learning)

        let unknown = AccomplishmentBackup(
            id: "2", date: Date(), text: "Texto", colorHex: "blue", photoBase64: nil, area: "robots"
        )
        #expect(ImportBackupUseCase.validatedItem(from: unknown)?.area == nil)
    }

    @Test("an old backup without the area key still decodes")
    func oldBackupDecodes() throws {
        let json = #"{"id":"1","date":"2026-01-01T00:00:00Z","text":"Hola","colorHex":"blue"}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(AccomplishmentBackup.self, from: Data(json.utf8))
        #expect(decoded.area == nil)
    }
}
