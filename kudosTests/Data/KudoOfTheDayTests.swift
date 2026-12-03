import Foundation
import Testing
@testable import kudos

@Suite("Widget: kudo of the day")
struct KudoOfTheDayTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    @Test func noKudosPicksNothing() {
        #expect(KudoOfTheDay.index(count: 0, on: date(2026, 12, 2), calendar: calendar) == nil)
    }

    @Test func sameDayPicksTheSameKudo() {
        let morning = KudoOfTheDay.index(count: 9, on: date(2026, 12, 2, hour: 0), calendar: calendar)
        let night = KudoOfTheDay.index(count: 9, on: date(2026, 12, 2, hour: 23), calendar: calendar)
        #expect(morning == night)
    }

    @Test func indexIsAlwaysInRange() {
        for day in 1...31 {
            for count in 1...12 {
                let index = KudoOfTheDay.index(count: count, on: date(2026, 1, day), calendar: calendar)
                #expect(index.map { (0..<count).contains($0) } == true)
            }
        }
    }

    @Test func differentDaysVisitDifferentKudos() {
        let picks = Set((1...30).compactMap {
            KudoOfTheDay.index(count: 9, on: date(2026, 11, $0), calendar: calendar)
        })
        #expect(picks.count > 1)
    }
}
