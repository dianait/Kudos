import AppIntents
import Foundation

/// A kudo as Siri, Shortcuts and Spotlight see it: "Show my kudos from March".
struct KudoEntity: IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent_kudo_type")
    static let defaultQuery = KudoEntityQuery()

    let id: String

    @Property(title: "intent_kudo_text")
    var text: String

    @Property(title: "intent_kudo_date")
    var date: Date

    init(item: AccomplishmentItem) {
        id = item.id
        text = item.text
        date = item.date
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: text.isEmpty ? "intent_kudo_photo_only" : "\(text)",
            subtitle: "\(date.formatted(date: .abbreviated, time: .omitted))"
        )
    }
}

/// Pure filtering, kept apart from SwiftData so it can be unit tested.
enum KudoSearch {
    static let suggestedLimit = 10

    /// Newest first. Kudos without text only match an empty search.
    static func matching(_ items: [AccomplishmentItem], text query: String) -> [AccomplishmentItem] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = items.sorted { $0.date > $1.date }
        guard !query.isEmpty else { return sorted }
        return sorted.filter { $0.text.localizedStandardContains(query) }
    }

    static func matching(
        _ items: [AccomplishmentItem], from start: Date, to end: Date
    ) -> [AccomplishmentItem] {
        items.filter { $0.date >= start && $0.date <= end }.sorted { $0.date > $1.date }
    }

    /// Kudos dated in the same calendar year as `now`.
    static func countInYear(of now: Date, _ items: [AccomplishmentItem], calendar: Calendar = .current) -> Int {
        let year = calendar.component(.year, from: now)
        return items.filter { calendar.component(.year, from: $0.date) == year }.count
    }

    /// Kudos worth a Spotlight result: photo-only kudos have no text to find.
    static func indexable(_ items: [AccomplishmentItem]) -> [AccomplishmentItem] {
        items.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    static func withIds(_ ids: [String], in items: [AccomplishmentItem]) -> [AccomplishmentItem] {
        let byId = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { byId[$0] }
    }
}

struct KudoEntityQuery: EntityStringQuery {
    @MainActor
    private func allItems() throws -> [AccomplishmentItem] {
        let container = try KudosStore.appContainer.get()
        let repository = SwiftDataAccomplishmentRepository(modelContext: container.mainContext)
        return try repository.fetchAllSortedByDateDescending()
    }

    @MainActor
    func entities(for identifiers: [String]) async throws -> [KudoEntity] {
        KudoSearch.withIds(identifiers, in: try allItems()).map(KudoEntity.init(item:))
    }

    @MainActor
    func entities(matching string: String) async throws -> [KudoEntity] {
        KudoSearch.matching(try allItems(), text: string).map(KudoEntity.init(item:))
    }

    @MainActor
    func suggestedEntities() async throws -> [KudoEntity] {
        KudoSearch.matching(try allItems(), text: "")
            .prefix(KudoSearch.suggestedLimit)
            .map(KudoEntity.init(item:))
    }
}

/// "Find kudos from March" in Shortcuts: returns the kudos in a date range.
struct FindKudosIntent: AppIntent {
    static let title: LocalizedStringResource = "intent_find_kudos_title"
    static let description = IntentDescription("intent_find_kudos_description")

    @Parameter(title: "intent_find_kudos_from")
    var from: Date

    @Parameter(title: "intent_find_kudos_to")
    var to: Date

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<[KudoEntity]> {
        let container = try KudosStore.appContainer.get()
        let repository = SwiftDataAccomplishmentRepository(modelContext: container.mainContext)
        let items = try repository.fetchAllSortedByDateDescending()
        // Whole days, so "to" includes the day it names.
        let start = Calendar.current.startOfDay(for: from)
        let endDay = Calendar.current.startOfDay(for: to)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: endDay) ?? to
        let found = KudoSearch.matching(items, from: start, to: end)
        return .result(value: found.map(KudoEntity.init(item:)))
    }
}

/// "How many kudos this year?": Siri answers without opening the app, and
/// Shortcuts gets the number.
struct CountKudosIntent: AppIntent {
    static let title: LocalizedStringResource = "intent_count_kudos_title"
    static let description = IntentDescription("intent_count_kudos_description")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let container = try KudosStore.appContainer.get()
        let repository = SwiftDataAccomplishmentRepository(modelContext: container.mainContext)
        let count = KudoSearch.countInYear(of: .now, try repository.fetchAllSortedByDateDescending())
        guard count > 0 else { return .result(value: 0, dialog: "intent_count_kudos_none") }
        return .result(value: count, dialog: "intent_count_kudos_done \(count)")
    }
}

/// Opens the app on the carousel, on one kudo. As the entity's OpenIntent it
/// also handles taps on a kudo in Spotlight.
struct OpenKudoIntent: OpenIntent {
    static let title: LocalizedStringResource = "intent_open_kudo_title"
    static let description = IntentDescription("intent_open_kudo_description")
    static let openAppWhenRun = true

    @Parameter(title: "intent_open_kudo_kudo")
    var target: KudoEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        KudoOpenRequest.shared.kudoId = target.id
        return .result()
    }
}

/// Set by `OpenKudoIntent`; the main screen switches to the carousel, shows
/// that kudo and clears it.
@MainActor
@Observable
final class KudoOpenRequest {
    static let shared = KudoOpenRequest()
    var kudoId: String?
}
