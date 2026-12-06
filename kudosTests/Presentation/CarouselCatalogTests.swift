import Foundation
import Testing
@testable import kudos

@Suite("CarouselCatalog")
@MainActor
struct CarouselCatalogTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    private func item(_ id: String, year: Int, area: KudoArea? = nil) -> AccomplishmentItem {
        let date = calendar.date(from: DateComponents(year: year, month: 6, day: 15, hour: 12))!
        return AccomplishmentItem(id: id, date: date, text: id, colorHex: "#FFFFFF", photoData: nil, area: area)
    }

    private var items: [AccomplishmentItem] {
        [
            item("a", year: 2026, area: .work),
            item("b", year: 2024),
            item("c", year: 2026, area: .health),
            item("d", year: 2025, area: .work),
        ]
    }

    @Test func yearsAreSortedWithTheirCounts() {
        let sut = CarouselCatalog(items: items, calendar: calendar)

        #expect(sut.years == [2024, 2025, 2026])
        #expect(sut.count(for: 2026) == 2)
        #expect(sut.count(for: 2024) == 1)
        #expect(sut.count(for: 2030) == 0)
    }

    @Test func areasFollowKudoAreaOrderAndSkipUntagged() {
        let sut = CarouselCatalog(items: items, calendar: calendar)

        #expect(sut.areas == [.work, .health])
        #expect(sut.count(for: KudoArea.work) == 2)
        #expect(sut.count(for: KudoArea.people) == 0)
    }

    @Test func filtersKeepTheOriginalOrder() {
        let sut = CarouselCatalog(items: items, calendar: calendar)

        #expect(sut.filtered(year: nil, area: nil).map(\.id) == ["a", "b", "c", "d"])
        #expect(sut.filtered(year: 2026, area: nil).map(\.id) == ["a", "c"])
        #expect(sut.filtered(year: nil, area: .work).map(\.id) == ["a", "d"])
        #expect(sut.filtered(year: 2026, area: .work).map(\.id) == ["a"])
        #expect(sut.filtered(year: 2024, area: .work).isEmpty)
    }

    @Test func emptyListHasNothing() {
        let sut = CarouselCatalog(items: [], calendar: calendar)

        #expect(sut.years.isEmpty)
        #expect(sut.areas.isEmpty)
        #expect(sut.filtered(year: 2026, area: nil).isEmpty)
    }

    @Test func cacheFollowsNewItemsAndFilters() {
        let cache = CarouselCatalogCache()
        let first = items

        #expect(cache.filtered(first, year: nil, area: .work).map(\.id) == ["a", "d"])
        #expect(cache.filtered(first, year: nil, area: .health).map(\.id) == ["c"])

        // A new list (an edited kudo is a different item) is picked up even with the same filters.
        var second = first
        second[2] = item("c", year: 2026, area: .work)
        #expect(cache.filtered(second, year: nil, area: .work).map(\.id) == ["a", "c", "d"])
    }
}
