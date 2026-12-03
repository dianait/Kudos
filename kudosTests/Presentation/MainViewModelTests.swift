import Testing
import Foundation
import ImageIO
import UIKit
@testable import kudos

@Suite("MainViewModel Tests")
@MainActor
struct MainViewModelTests {

    private func makeSUT(
        saveUseCase: MockSaveAccomplishmentUseCase? = nil,
        editUseCase: MockEditAccomplishmentUseCase? = nil,
        repository: FakeAccomplishmentRepository? = nil
    ) -> MainViewModel {
        MainViewModel(
            saveAccomplishmentUseCase: saveUseCase ?? MockSaveAccomplishmentUseCase(),
            editAccomplishmentUseCase: editUseCase ?? MockEditAccomplishmentUseCase(),
            repository: repository ?? FakeAccomplishmentRepository()
        )
    }

    // MARK: - photoPicked

    @Test("photoPicked stores a re-encoded JPEG")
    func photoPickedStoresJPEG() async {
        let sut = makeSUT()

        await sut.photoPicked(TestImages.png(width: 10, height: 8))

        let data = try? #require(sut.selectedPhotoData)
        #expect(data?.starts(with: [0xFF, 0xD8]) == true)
        #expect(sut.errorMessage == nil)
    }

    @Test("photoPicked with unreadable data shows an error")
    func photoPickedInvalidShowsError() async {
        let sut = makeSUT()

        await sut.photoPicked(Data("no es una imagen".utf8))

        #expect(sut.selectedPhotoData == nil)
        #expect(sut.errorMessage != nil)
    }

    // MARK: - imageSelected

    @Test("imageSelected stores a sanitized JPEG no larger than the max dimension")
    func imageSelectedStoresSanitizedJPEG() async throws {
        let sut = makeSUT()
        let image = try #require(UIImage(data: TestImages.png(width: 3000, height: 1500)))

        await sut.imageSelected(image)

        let data = try #require(sut.selectedPhotoData)
        #expect(data.starts(with: [0xFF, 0xD8]))
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        let width = try #require(properties[kCGImagePropertyPixelWidth] as? Int)
        #expect(width <= PhotoSanitizer.maxOutputDimension)
        #expect(sut.errorMessage == nil)
    }

    @Test("imageSelected with an image that cannot be encoded shows the same error as photoPicked")
    func imageSelectedUnencodableShowsError() async {
        let sut = makeSUT()

        await sut.imageSelected(UIImage())

        #expect(sut.selectedPhotoData == nil)
        #expect(sut.errorMessage == Copies.Camera.photoLoadFailed)
    }

    // MARK: - edit

    @Test("edit calls use case, reloads and returns true")
    func editSucceeds() {
        let editUseCase = MockEditAccomplishmentUseCase()
        let item = makeItem()
        let sut = makeSUT(editUseCase: editUseCase, repository: .init(items: [item]))

        let result = sut.edit(item, newText: "Corregido")

        #expect(result)
        #expect(editUseCase.lastText == "Corregido")
        #expect(sut.accomplishments.count == 1)
        #expect(sut.errorMessage == nil)
    }

    @Test("edit sets errorMessage and returns false on failure")
    func editFails() {
        let sut = makeSUT(editUseCase: MockEditAccomplishmentUseCase(shouldThrow: true))

        let result = sut.edit(makeItem(), newText: "")

        #expect(!result)
        #expect(sut.errorMessage != nil)
    }

    // MARK: - loadAccomplishments

    @Test("loadAccomplishments sets accomplishments from repository")
    func loadSetsAccomplishments() {
        let items = [makeItem(), makeItem()]
        let sut = makeSUT(repository: .init(items: items))

        sut.loadAccomplishments()

        #expect(sut.accomplishments.count == 2)
    }

    @Test("loadAccomplishments sets errorMessage on failure")
    func loadSetsErrorOnFailure() {
        let sut = makeSUT(repository: .init(fetchThrows: true))

        sut.loadAccomplishments()

        #expect(sut.errorMessage != nil)
    }

    // MARK: - save

    @Test("save with text calls use case with no photo")
    func saveWithTextCallsUseCaseWithNoPhoto() {
        let useCase = MockSaveAccomplishmentUseCase()
        let sut = makeSUT(saveUseCase: useCase)
        sut.text = "Mi logro"

        sut.save()

        #expect(useCase.executeCallCount == 1)
        #expect(useCase.lastPhotoData == nil)
        #expect(useCase.lastText == "Mi logro")
    }

    @Test("save with photo calls use case with photo data")
    func saveWithPhotoCallsUseCaseWithPhotoData() {
        let useCase = MockSaveAccomplishmentUseCase()
        let photoData = Data([0x89, 0x50])
        let sut = makeSUT(saveUseCase: useCase)
        sut.selectedPhotoData = photoData

        sut.save()

        #expect(useCase.executeCallCount == 1)
        #expect(useCase.lastPhotoData == photoData)
    }

    @Test("save resets state and shows saved message on success")
    func saveResetsStateOnSuccess() {
        let sut = makeSUT()
        sut.text = "Mi logro"
        sut.selectedPhotoData = nil

        sut.save()

        #expect(sut.text == "")
        #expect(sut.mode == .view)
        #expect(sut.showSavedMessage == true)
        #expect(sut.errorMessage == nil)
        #expect(sut.selectedPhotoData == nil)
    }

    @Test("save sets errorMessage on failure")
    func saveSetsErrorOnFailure() {
        let sut = makeSUT(saveUseCase: .init(shouldThrow: true))
        sut.text = "Mi logro"

        sut.save()

        #expect(sut.errorMessage != nil)
        #expect(sut.showSavedMessage == false)
    }

    @Test("save reloads accomplishments on success")
    func saveReloadsAccomplishments() {
        let items = [makeItem()]
        let sut = makeSUT(repository: .init(items: items))
        sut.text = "Mi logro"

        sut.save()

        #expect(sut.accomplishments.count == 1)
    }

    @Test(
        "save is a no-op when there is no content to save",
        arguments: [
            (text: "", hasPhoto: false),
            (text: "   ", hasPhoto: false),
            (text: "\n\t  ", hasPhoto: false)
        ] as [(text: String, hasPhoto: Bool)]
    )
    func saveNoOpWhenEmpty(text: String, hasPhoto: Bool) {
        let useCase = MockSaveAccomplishmentUseCase()
        let sut = makeSUT(saveUseCase: useCase)
        sut.text = text
        sut.selectedPhotoData = hasPhoto ? Data([0x01]) : nil

        sut.save()

        #expect(useCase.executeCallCount == 0)
        #expect(sut.errorMessage == nil)
        #expect(sut.showSavedMessage == false)
    }

    @Test("save called twice with content then empty does not surface an error")
    func saveTwiceNoErrorOnSecondEmptyCall() {
        let useCase = MockSaveAccomplishmentUseCase()
        let sut = makeSUT(saveUseCase: useCase)
        sut.text = "Mi logro"

        sut.save()
        sut.save()

        #expect(useCase.executeCallCount == 1)
        #expect(sut.errorMessage == nil)
    }

    // MARK: - delete

    @Test("delete calls repository and reloads accomplishments")
    func deleteDelegatesAndReloads() {
        let repository = FakeAccomplishmentRepository(items: [makeItem()])
        let sut = makeSUT(repository: repository)

        sut.delete(makeItem())

        #expect(repository.deleteCallCount == 1)
        #expect(sut.accomplishments.count == 1)
    }

    @Test("delete sets errorMessage on failure")
    func deleteSetsErrorOnFailure() {
        let sut = makeSUT(repository: .init(deleteThrows: true))

        sut.delete(makeItem())

        #expect(sut.errorMessage != nil)
    }

    // MARK: - hideSavedMessage

    @Test("hideSavedMessage sets showSavedMessage to false")
    func hideSavedMessageClearsFlag() {
        let sut = makeSUT()
        sut.showSavedMessage = true

        sut.hideSavedMessage()

        #expect(sut.showSavedMessage == false)
    }

    // MARK: - accomplishmentsCount

    @Test("accomplishmentsCount reflects accomplishments array")
    func accomplishmentsCountMatchesArray() {
        let sut = makeSUT(repository: .init(items: [makeItem(), makeItem(), makeItem()]))
        sut.loadAccomplishments()

        #expect(sut.accomplishmentsCount == 3)
    }

    // MARK: - didImportBackup

    @Test("didImportBackup stores result, shows message and reloads accomplishments")
    func didImportBackupReloadsAndShowsMessage() {
        let items = [makeItem(), makeItem()]
        let sut = makeSUT(repository: .init(items: items))
        let result = ImportBackupResult(imported: 2, skipped: 1)

        sut.didImportBackup(result)

        #expect(sut.lastImportResult == result)
        #expect(sut.showImportedMessage == true)
        #expect(sut.accomplishments.count == 2)
    }

    @Test("hideImportedMessage clears flag and result")
    func hideImportedMessageClearsState() {
        let sut = makeSUT()
        sut.showImportedMessage = true
        sut.lastImportResult = ImportBackupResult(imported: 1, skipped: 0)

        sut.hideImportedMessage()

        #expect(sut.showImportedMessage == false)
        #expect(sut.lastImportResult == nil)
    }
}

private func makeItem() -> AccomplishmentItem {
    AccomplishmentItem(id: UUID().uuidString, date: Date(), text: "Logro", colorHex: "blue", photoData: nil)
}

@MainActor
private final class MockSaveAccomplishmentUseCase: SaveAccomplishmentUseCaseProtocol {
    var executeCallCount = 0
    var lastText: String?
    var lastPhotoData: Data?
    private let shouldThrow: Bool

    init(shouldThrow: Bool = false) { self.shouldThrow = shouldThrow }

    func execute(text: String, photoData: Data?) throws {
        if shouldThrow { throw TestError.generic }
        executeCallCount += 1
        lastText = text
        lastPhotoData = photoData
    }
}

@MainActor
private final class MockEditAccomplishmentUseCase: EditAccomplishmentUseCaseProtocol {
    var lastText: String?
    private let shouldThrow: Bool

    init(shouldThrow: Bool = false) { self.shouldThrow = shouldThrow }

    func execute(item: AccomplishmentItem, newText: String) throws {
        if shouldThrow { throw TestError.generic }
        lastText = newText
    }
}
