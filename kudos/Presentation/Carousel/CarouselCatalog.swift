import Foundation

/// Years, areas and counts for the carousel filters, worked out once per list
/// of kudos. The carousel's body runs on every frame of a drag; without this
/// it re-filtered and re-counted every kudo (several Calendar lookups each)
/// on each frame.
struct CarouselCatalog {
    /// Years with kudos, oldest first.
    let years: [Int]
    /// Areas with kudos, in `KudoArea` order.
    let areas: [KudoArea]
    private let items: [AccomplishmentItem]
    /// The year of `items[i]`, so filtering needs no Calendar.
    private let itemYears: [Int]
    private let countByYear: [Int: Int]
    private let countByArea: [KudoArea: Int]

    init(items: [AccomplishmentItem], calendar: Calendar = .current) {
        self.items = items
        itemYears = items.map { calendar.component(.year, from: $0.date) }

        var byYear = [Int: Int]()
        for year in itemYears { byYear[year, default: 0] += 1 }
        countByYear = byYear
        years = byYear.keys.sorted()

        var byArea = [KudoArea: Int]()
        for item in items { if let area = item.area { byArea[area, default: 0] += 1 } }
        countByArea = byArea
        areas = KudoArea.allCases.filter { byArea[$0] != nil }
    }

    func count(for year: Int) -> Int { countByYear[year] ?? 0 }

    func count(for area: KudoArea) -> Int { countByArea[area] ?? 0 }

    /// The kudos matching both filters (nil = any), in the original order.
    func filtered(year: Int?, area: KudoArea?) -> [AccomplishmentItem] {
        guard year != nil || area != nil else { return items }
        return items.indices.compactMap { index in
            if let year, itemYears[index] != year { return nil }
            if let area, items[index].area != area { return nil }
            return items[index]
        }
    }
}

/// Keeps the last catalog and filtered list, so re-renders with the same
/// kudos and filters reuse them. Comparing the same array is cheap: Swift
/// checks buffer identity before comparing elements.
@MainActor
final class CarouselCatalogCache {
    private var source: [AccomplishmentItem]?
    private var catalog = CarouselCatalog(items: [])
    private var filterKey: (year: Int?, area: KudoArea?)?
    private var filteredItems: [AccomplishmentItem] = []

    func catalog(for items: [AccomplishmentItem]) -> CarouselCatalog {
        if source != items {
            source = items
            catalog = CarouselCatalog(items: items)
            filterKey = nil
        }
        return catalog
    }

    func filtered(_ items: [AccomplishmentItem], year: Int?, area: KudoArea?) -> [AccomplishmentItem] {
        let catalog = catalog(for: items)
        if let filterKey, filterKey.year == year, filterKey.area == area { return filteredItems }
        filterKey = (year, area)
        filteredItems = catalog.filtered(year: year, area: area)
        return filteredItems
    }
}
