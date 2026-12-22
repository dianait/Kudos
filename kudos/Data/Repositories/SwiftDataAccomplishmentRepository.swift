import SwiftData
import Foundation

@MainActor
final class SwiftDataAccomplishmentRepository: AccomplishmentRepositoryProtocol {
    private let modelContext: ModelContext
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func save(_ accomplishment: NewAccomplishment) throws {
        let entity = AccomplishmentEntity(from: accomplishment)
        modelContext.insert(entity)
        try saveOrRollback()
    }
    
    func fetchAllSortedByDateDescending() throws -> [AccomplishmentItem] {
        let interval = KudosStore.signposter.beginInterval("Fetch kudos")
        defer { KudosStore.signposter.endInterval("Fetch kudos", interval) }
        // No photoData: external storage keeps small photos inside the row.
        var descriptor = FetchDescriptor<AccomplishmentEntity>(
            sortBy: [SortDescriptor(\.date, order: .reverse)])
        descriptor.propertiesToFetch = [\.id, \.date, \.text, \.colorHex, \.areaRaw]
        let entities = try modelContext.fetch(descriptor)
        // Asked in the query, so no photo file is opened.
        var withPhotoDescriptor = FetchDescriptor<AccomplishmentEntity>(
            predicate: #Predicate { $0.photoData != nil })
        withPhotoDescriptor.propertiesToFetch = [\.id]
        let withPhoto = Set(try modelContext.fetch(withPhotoDescriptor).map(\.id))
        return entities.map { $0.toDomain(hasPhoto: withPhoto.contains($0.id)) }
    }

    func fetchAllWithPhotos() async throws -> [AccomplishmentItem] {
        try await Self.fetchAllWithPhotos(in: modelContext.container)
    }

    /// Opens one photo file per kudo: on its own context, off the main actor.
    @concurrent
    private nonisolated static func fetchAllWithPhotos(
        in container: ModelContainer
    ) async throws -> [AccomplishmentItem] {
        let interval = KudosStore.signposter.beginInterval("Fetch kudos with photos")
        defer { KudosStore.signposter.endInterval("Fetch kudos with photos", interval) }
        let descriptor = FetchDescriptor<AccomplishmentEntity>(
            sortBy: [SortDescriptor(\.date, order: .reverse)])
        return try ModelContext(container).fetch(descriptor).map { $0.toDomain() }
    }
    
    func delete(_ accomplishment: AccomplishmentItem) throws {
        let id = accomplishment.id
        var descriptor = FetchDescriptor<AccomplishmentEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        guard let entity = try modelContext.fetch(descriptor).first else { return }
        modelContext.delete(entity)
        try saveOrRollback()
    }

    func insert(items: [AccomplishmentItem]) throws {
        guard !items.isEmpty else { return }
        for item in items {
            let entity = AccomplishmentEntity(
                id: item.id,
                date: item.date,
                text: item.text,
                colorHex: item.colorHex,
                photoData: item.photoData,
                areaRaw: item.area?.rawValue
            )
            modelContext.insert(entity)
        }
        try saveOrRollback()
    }

    func updateText(id: String, text: String) throws {
        var descriptor = FetchDescriptor<AccomplishmentEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        guard let entity = try modelContext.fetch(descriptor).first else { return }
        // New text may belong to another area: clear it so it gets tagged again.
        if entity.text != text {
            entity.text = text
            entity.areaRaw = nil
        }
        try saveOrRollback()
    }

    func updateArea(id: String, area: KudoArea?) throws {
        var descriptor = FetchDescriptor<AccomplishmentEntity>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        guard let entity = try modelContext.fetch(descriptor).first else { return }
        entity.areaRaw = area?.rawValue
        try saveOrRollback()
    }

    /// Discards pending inserts/deletes when a save fails, so a failed
    /// operation never leaks into the next unrelated save.
    private func saveOrRollback() throws {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }
}
