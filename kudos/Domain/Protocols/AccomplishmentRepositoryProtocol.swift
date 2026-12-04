@MainActor
protocol AccomplishmentRepositoryProtocol {
    func save(_ accomplishment: NewAccomplishment) throws
    /// Without `includingPhotos` the items only say `hasPhoto`: the bytes stay
    /// on disk until a view loads them by id.
    func fetchAllSortedByDateDescending(includingPhotos: Bool) throws -> [AccomplishmentItem]
    func delete(_ accomplishment: AccomplishmentItem) throws
    func insert(items: [AccomplishmentItem]) throws
    func updateText(id: String, text: String) throws
    func updateArea(id: String, area: KudoArea?) throws
}

extension AccomplishmentRepositoryProtocol {
    func fetchAllSortedByDateDescending() throws -> [AccomplishmentItem] {
        try fetchAllSortedByDateDescending(includingPhotos: false)
    }
}
