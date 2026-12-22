import Foundation

/// What a year of kudos adds up to, for the Wrapped story. Pure counting over
/// the items: no model, works without Apple Intelligence.
struct WrappedStats: Equatable {
    struct AreaCount: Equatable {
        let area: KudoArea
        let count: Int
    }

    let year: Int
    let total: Int
    let withPhoto: Int
    /// Distinct calendar days with at least one kudo.
    let activeDays: Int
    /// 1...12, the month with the most kudos (earliest on a tie). Nil when empty.
    let topMonth: Int?
    let topMonthCount: Int
    /// Tagged areas only, most kudos first.
    let areas: [AreaCount]
    /// The first kudo of the year that has text.
    let firstText: String?
    /// That first kudo's id when it also has a photo, for the page background.
    let firstPhotoID: String?
    /// The earliest kudo with a photo in the top month.
    let topMonthPhotoID: String?
    /// Up to `maxPhotos` kudos with a photo, spread over the months of the
    /// year and in date order, for the "year in photos" page.
    let photoIDs: [String]

    static let maxPhotos = 9

    var isEmpty: Bool { total == 0 }

    init(items: [AccomplishmentItem], year: Int, calendar: Calendar = .current) {
        let interval = KudosStore.signposter.beginInterval("Wrapped stats")
        defer { KudosStore.signposter.endInterval("Wrapped stats", interval) }
        let inYear = items
            .filter { calendar.component(.year, from: $0.date) == year }
            .sorted { $0.date < $1.date }

        self.year = year
        total = inYear.count
        withPhoto = inYear.filter(\.hasPhoto).count
        activeDays = Set(inYear.map { calendar.startOfDay(for: $0.date) }).count

        var perMonth = [Int: Int]()
        for item in inYear { perMonth[calendar.component(.month, from: item.date), default: 0] += 1 }
        let top = perMonth.max { lhs, rhs in
            lhs.value == rhs.value ? lhs.key > rhs.key : lhs.value < rhs.value
        }
        topMonth = top?.key
        topMonthCount = top?.value ?? 0

        var perArea = [KudoArea: Int]()
        for item in inYear { if let area = item.area { perArea[area, default: 0] += 1 } }
        areas = KudoArea.allCases
            .compactMap { area in perArea[area].map { AreaCount(area: area, count: $0) } }
            .sorted { $0.count > $1.count }

        let first = inYear.first(where: \.hasText)
        firstText = first?.text
        firstPhotoID = first?.hasPhoto == true ? first?.id : nil

        let withPhotos = inYear.filter(\.hasPhoto)
        topMonthPhotoID = withPhotos.first { calendar.component(.month, from: $0.date) == top?.key }?.id
        photoIDs = Self.spreadOverMonths(withPhotos, calendar: calendar).map(\.id)
    }

    /// Takes the first photo of each month, then the second of each, and so
    /// on, so one busy month doesn't fill the whole page. Input and output
    /// are in date order.
    private static func spreadOverMonths(
        _ items: [AccomplishmentItem], calendar: Calendar
    ) -> [AccomplishmentItem] {
        let months = Dictionary(grouping: items) { calendar.component(.month, from: $0.date) }
            .sorted { $0.key < $1.key }
            .map(\.value)
        var picked = [AccomplishmentItem]()
        var round = 0
        while picked.count < maxPhotos, months.contains(where: { $0.count > round }) {
            for month in months where month.count > round && picked.count < maxPhotos {
                picked.append(month[round])
            }
            round += 1
        }
        return picked.sorted { $0.date < $1.date }
    }
}
