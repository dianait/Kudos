import Foundation

/// Which kudo the widget shows on a given day: random-looking, but the same all
/// day. It changes at midnight, or when the number of kudos changes. Compiled
/// into the app (for tests) and the widget.
enum KudoOfTheDay {
    /// Index into a list of `count` kudos sorted in a stable order, or nil when
    /// there are none.
    static func index(count: Int, on date: Date, calendar: Calendar = .current) -> Int? {
        guard count > 0 else { return nil }
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        // Not Hasher: it is seeded per process, so the widget and its reloads
        // would disagree. A fixed mix of the date is the same everywhere.
        var seed = UInt64(components.year ?? 0) &* 10_000
            &+ UInt64(components.month ?? 0) &* 100
            &+ UInt64(components.day ?? 0)
        seed = (seed ^ (seed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        seed = (seed ^ (seed >> 27)) &* 0x94D0_49BB_1331_11EB
        seed ^= seed >> 31
        return Int(seed % UInt64(count))
    }
}
