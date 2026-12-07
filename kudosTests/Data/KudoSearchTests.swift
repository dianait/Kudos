import Foundation
import Testing
@testable import kudos

@Suite("Kudo search for Siri and Shortcuts")
struct KudoSearchTests {
    private func item(_ id: String, _ text: String, day: Int) -> AccomplishmentItem {
        AccomplishmentItem(
            id: id,
            date: Date(timeIntervalSince1970: TimeInterval(day) * 86_400),
            text: text,
            colorHex: "yellow",
            photoData: nil
        )
    }

    private var items: [AccomplishmentItem] {
        [item("a", "Finished the thesis", day: 10), item("b", "Ran a 10K", day: 30), item("c", "", day: 20)]
    }

    @Test func spotlightSkipsKudosWithoutText() {
        let blank = item("d", "  \n", day: 5)
        #expect(KudoSearch.indexable(items + [blank]).map(\.id) == ["a", "b"])
    }

    @Test func emptySearchReturnsAllNewestFirst() {
        #expect(KudoSearch.matching(items, text: "  ").map(\.id) == ["b", "c", "a"])
    }

    @Test func textSearchIgnoresCaseAndAccents() {
        #expect(KudoSearch.matching(items, text: "THESIS").map(\.id) == ["a"])
        #expect(KudoSearch.matching(items, text: "10k").map(\.id) == ["b"])
        #expect(KudoSearch.matching(items, text: "marathon").isEmpty)
    }

    @Test func dateRangeIsInclusiveAndNewestFirst() {
        let start = Date(timeIntervalSince1970: 10 * 86_400)
        let end = Date(timeIntervalSince1970: 20 * 86_400)
        #expect(KudoSearch.matching(items, from: start, to: end).map(\.id) == ["c", "a"])
    }

    @Test func idsKeepTheRequestedOrderAndSkipMissing() {
        #expect(KudoSearch.withIds(["b", "zzz", "a"], in: items).map(\.id) == ["b", "a"])
    }

    @Test func countsOnlyTheCurrentYear() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = { (y: Int, m: Int, d: Int) in calendar.date(from: DateComponents(year: y, month: m, day: d))! }
        let kudos = [date(2025, 12, 31), date(2026, 1, 1), date(2026, 7, 15), date(2026, 12, 31)].enumerated().map {
            AccomplishmentItem(id: "\($0.offset)", date: $0.element, text: "k", colorHex: "yellow", photoData: nil)
        }
        #expect(KudoSearch.countInYear(of: date(2026, 3, 1), kudos, calendar: calendar) == 3)
        #expect(KudoSearch.countInYear(of: date(2027, 1, 1), kudos, calendar: calendar) == 0)
        #expect(KudoSearch.countInYear(of: date(2026, 3, 1), [], calendar: calendar) == 0)
    }
}
