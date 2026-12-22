import Foundation
@testable import kudos

enum TestError: Error { case generic }

/// In-memory `AccomplishmentRepositoryProtocol` double shared by all tests.
@MainActor
final class FakeAccomplishmentRepository: AccomplishmentRepositoryProtocol {
    private(set) var items: [AccomplishmentItem]
    private(set) var lastSaved: NewAccomplishment?
    private(set) var lastInserted: [AccomplishmentItem] = []
    private(set) var lastTextUpdate: (id: String, text: String)?
    private(set) var deleteCallCount = 0
    var lastInsertedIDs: [String] { lastInserted.map(\.id) }

    private let fetchThrows: Bool
    private let insertThrows: Bool
    private let deleteThrows: Bool

    init(
        items: [AccomplishmentItem] = [],
        fetchThrows: Bool = false,
        insertThrows: Bool = false,
        deleteThrows: Bool = false
    ) {
        self.items = items
        self.fetchThrows = fetchThrows
        self.insertThrows = insertThrows
        self.deleteThrows = deleteThrows
    }

    func save(_ accomplishment: NewAccomplishment) throws {
        lastSaved = accomplishment
        items.append(AccomplishmentItem(
            id: UUID().uuidString,
            date: accomplishment.date,
            text: accomplishment.text ?? "",
            colorHex: accomplishment.color,
            photoData: accomplishment.photoData
        ))
    }

    func fetchAllSortedByDateDescending() throws -> [AccomplishmentItem] {
        if fetchThrows { throw TestError.generic }
        return items
    }

    func fetchAllWithPhotos() async throws -> [AccomplishmentItem] {
        try fetchAllSortedByDateDescending()
    }

    func delete(_ accomplishment: AccomplishmentItem) throws {
        if deleteThrows { throw TestError.generic }
        deleteCallCount += 1
        items.removeAll { $0.id == accomplishment.id }
    }

    func insert(items newItems: [AccomplishmentItem]) throws {
        if insertThrows { throw TestError.generic }
        lastInserted.append(contentsOf: newItems)
        items.append(contentsOf: newItems)
    }

    func updateArea(id: String, area: KudoArea?) throws {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let old = items[index]
        items[index] = AccomplishmentItem(
            id: old.id, date: old.date, text: old.text, colorHex: old.colorHex,
            photoData: old.photoData, area: area
        )
    }

    func updateText(id: String, text: String) throws {
        lastTextUpdate = (id, text)
    }
}
