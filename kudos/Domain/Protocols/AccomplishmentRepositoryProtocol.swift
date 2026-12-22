@MainActor
protocol AccomplishmentRepositoryProtocol {
    func save(_ accomplishment: NewAccomplishment) throws
    /// The items only say `hasPhoto`: the bytes stay on disk until a view
    /// loads them by id.
    func fetchAllSortedByDateDescending() throws -> [AccomplishmentItem]
    /// With the photo bytes, for the backup. Reads them off the main actor.
    func fetchAllWithPhotos() async throws -> [AccomplishmentItem]
    func delete(_ accomplishment: AccomplishmentItem) throws
    func insert(items: [AccomplishmentItem]) throws
    func updateText(id: String, text: String) throws
    func updateArea(id: String, area: KudoArea?) throws
}
