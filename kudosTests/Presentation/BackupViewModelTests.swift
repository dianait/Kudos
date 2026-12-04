import Testing
import Foundation
@testable import kudos

@Suite("BackupViewModel Tests")
@MainActor
struct BackupViewModelTests {

    private func makeSUT(repository: FakeAccomplishmentRepository = .init()) -> BackupViewModel {
        BackupViewModel(
            exportUseCase: ExportBackupUseCase(repository: repository),
            importUseCase: ImportBackupUseCase(repository: repository),
            dateProvider: { Date(timeIntervalSince1970: 0) }
        )
    }

    private func makeItem(id: String = "a", text: String = "Logro") -> AccomplishmentItem {
        AccomplishmentItem(id: id, date: Date(timeIntervalSince1970: 0), text: text, colorHex: "blue", photoData: nil)
    }

    private func writeTempFile(_ data: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("json")
        try data.write(to: url)
        return url
    }

    // MARK: - Export

    @Test("prepareExport creates a payload with a dated filename")
    func prepareExportCreatesPayload() async throws {
        let sut = makeSUT(repository: .init(items: [makeItem(text: "Mi logro")]))

        await sut.prepareExport()

        let data = try #require(sut.pendingExport?.data)
        #expect(String(decoding: data, as: UTF8.self).contains("Mi logro"))
        #expect(sut.pendingExport?.suggestedFilename.hasSuffix("-1970-01-01.json") == true)
        #expect(sut.isWorking == false)
        #expect(sut.errorMessage == nil)
    }

    @Test("prepareExport shows an error when the use case fails")
    func prepareExportFailure() async {
        let sut = makeSUT(repository: .init(fetchThrows: true))

        await sut.prepareExport()

        #expect(sut.pendingExport == nil)
        #expect(sut.errorMessage != nil)
        #expect(sut.isWorking == false)
    }

    // MARK: - Import

    @Test("handleImport passes the file contents and stores the result")
    func handleImportSuccess() async throws {
        let source = FakeAccomplishmentRepository(items: [makeItem(id: "a"), makeItem(id: "b")])
        let backup = try await ExportBackupUseCase(repository: source).execute()
        let target = FakeAccomplishmentRepository(items: [makeItem(id: "b")])
        let sut = makeSUT(repository: target)
        let url = try writeTempFile(backup)
        defer { try? FileManager.default.removeItem(at: url) }

        await sut.handleImport(from: url)

        #expect(target.lastInsertedIDs == ["a"])
        #expect(sut.importResult == ImportBackupResult(imported: 1, skipped: 1))
        #expect(sut.errorMessage == nil)
        #expect(sut.isWorking == false)
    }

    @Test("handleImport maps ImportBackupError to a message")
    func handleImportKnownError() async throws {
        let sut = makeSUT()
        let url = try writeTempFile(Data("x".utf8))
        defer { try? FileManager.default.removeItem(at: url) }

        await sut.handleImport(from: url)

        #expect(sut.importResult == nil)
        #expect(sut.errorMessage == Copies.Backup.importErrorInvalid)
    }

    @Test("handleImport reports a missing file without calling the use case")
    func handleImportMissingFile() async {
        let repository = FakeAccomplishmentRepository()
        let sut = makeSUT(repository: repository)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("no-existe-\(UUID().uuidString).json")

        await sut.handleImport(from: url)

        #expect(repository.lastInserted.isEmpty)
        #expect(sut.errorMessage != nil)
    }
}
