@MainActor
protocol AccomplishmentRepositoryProtocol {
    func save(_ accomplishment: NewAccomplishment) throws
    func fetchAllSortedByDateDescending() throws -> [AccomplishmentItem]
    func delete(_ accomplishment: AccomplishmentItem) throws
    func insert(items: [AccomplishmentItem]) throws
    func updateText(id: String, text: String) throws
    func updateArea(id: String, area: KudoArea?) throws
}
