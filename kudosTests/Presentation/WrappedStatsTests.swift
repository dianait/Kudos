import Foundation
import Testing
@testable import kudos

@Suite("WrappedStats")
struct WrappedStatsTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    private func item(
        _ text: String = "kudo",
        year: Int = 2026, month: Int = 1, day: Int = 10, hour: Int = 12,
        area: KudoArea? = nil, photo: Bool = false
    ) -> AccomplishmentItem {
        let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
        return AccomplishmentItem(
            id: UUID().uuidString, date: date, text: text, colorHex: "#FFFFFF",
            photoData: nil, area: area, hasPhoto: photo
        )
    }

    private func stats(_ items: [AccomplishmentItem], year: Int = 2026) -> WrappedStats {
        WrappedStats(items: items, year: year, calendar: calendar)
    }

    @Test func emptyYearHasNothingToShow() {
        let sut = stats([item(year: 2025)])

        #expect(sut.isEmpty)
        #expect(sut.total == 0)
        #expect(sut.topMonth == nil)
        #expect(sut.topMonthCount == 0)
        #expect(sut.areas.isEmpty)
        #expect(sut.firstText == nil)
    }

    @Test func countsOnlyTheRequestedYear() {
        let sut = stats([item(year: 2025), item(year: 2026), item(year: 2026, month: 2), item(year: 2027)])

        #expect(sut.year == 2026)
        #expect(sut.total == 2)
    }

    @Test func countsPhotosAndDistinctDays() {
        let sut = stats([
            item(day: 1, hour: 9, photo: true),
            item(day: 1, hour: 20),
            item(day: 2, photo: true),
        ])

        #expect(sut.withPhoto == 2)
        #expect(sut.activeDays == 2)
    }

    @Test func topMonthIsTheBusiestOne() {
        let sut = stats([item(month: 3), item(month: 7), item(month: 7, day: 11), item(month: 7, day: 12)])

        #expect(sut.topMonth == 7)
        #expect(sut.topMonthCount == 3)
    }

    @Test func topMonthTieGoesToTheEarliest() {
        let sut = stats([item(month: 9), item(month: 4), item(month: 9, day: 11), item(month: 4, day: 11)])

        #expect(sut.topMonth == 4)
        #expect(sut.topMonthCount == 2)
    }

    @Test func areasSkipUntaggedAndAreSortedByCount() {
        let sut = stats([
            item(area: .people),
            item(area: .work), item(area: .work), item(area: .work),
            item(area: .creativity), item(area: .creativity),
            item(area: nil),
        ])

        #expect(sut.areas.map(\.area) == [.work, .creativity, .people])
        #expect(sut.areas.map(\.count) == [3, 2, 1])
    }

    @Test func firstTextIsTheEarliestKudoWithText() {
        let sut = stats([
            item("second", month: 5),
            item("   ", month: 1, photo: true),
            item("first", month: 2),
        ])

        #expect(sut.firstText == "first")
    }

    @Test func noPhotosMeansNoPhotoIDs() {
        let sut = stats([item(month: 1), item(month: 2)])

        #expect(sut.photoIDs.isEmpty)
        #expect(sut.firstPhotoID == nil)
        #expect(sut.topMonthPhotoID == nil)
    }

    @Test func firstPhotoIsTheFirstKudoWithTextOnlyWhenItHasAPhoto() {
        let withPhoto = item("first", month: 1, photo: true)
        #expect(stats([withPhoto, item("later", month: 2, photo: true)]).firstPhotoID == withPhoto.id)

        // The first kudo with text has no photo: no background, even if a later one has.
        #expect(stats([item("first", month: 1), item("later", month: 2, photo: true)]).firstPhotoID == nil)
    }

    @Test func topMonthPhotoIsTheEarliestPhotoOfThatMonth() {
        let early = item(month: 7, day: 2, photo: true)
        let sut = stats([
            item(month: 3, photo: true),
            item(month: 7, day: 1),
            early,
            item(month: 7, day: 20, photo: true),
        ])

        #expect(sut.topMonth == 7)
        #expect(sut.topMonthPhotoID == early.id)
    }

    @Test func photosAreSpreadOverMonthsInDateOrder() {
        // Twelve photos in March and one in each of May and October.
        let march = (1...12).map { item(month: 3, day: $0, photo: true) }
        let may = item(month: 5, photo: true)
        let october = item(month: 10, photo: true)

        let sut = stats(march + [october, may, item(month: 6)])

        #expect(sut.photoIDs.count == WrappedStats.maxPhotos)
        #expect(sut.photoIDs.contains(may.id))
        #expect(sut.photoIDs.contains(october.id))
        // The rest are March's earliest, and everything is in date order.
        #expect(sut.photoIDs == march.prefix(7).map(\.id) + [may.id, october.id])
    }

    @Test func photosFromOtherYearsAreLeftOut() {
        let sut = stats([item(year: 2025, photo: true), item(year: 2026, photo: true)])

        #expect(sut.photoIDs.count == 1)
    }
}
