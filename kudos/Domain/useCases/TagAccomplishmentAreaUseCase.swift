import Foundation

/// Picks the area of a text. Implemented on device with Apple Intelligence.
@MainActor
protocol AreaTagging {
    /// False when Apple Intelligence is off, not ready or not supported.
    var isAvailable: Bool { get }
    func area(for text: String) async throws -> KudoArea
}

/// Tags kudos by area. Without Apple Intelligence nothing is tagged and
/// `isAvailable` is false, so the UI hides the filter.
@MainActor
final class TagAccomplishmentAreaUseCase {
    private let repository: AccomplishmentRepositoryProtocol
    private let tagger: AreaTagging
    /// Launch and every return to the app start a run: never two at once.
    private var isRunning = false
    /// Texts the model failed on, not retried until the next launch.
    private var failedTexts: Set<String> = []

    init(repository: AccomplishmentRepositoryProtocol, tagger: AreaTagging) {
        self.repository = repository
        self.tagger = tagger
    }

    var isAvailable: Bool { tagger.isAvailable }

    /// Tags every kudo that has text and no area yet (new, edited or old ones).
    /// A text the model fails on is skipped and tried again on the next launch.
    /// Returns how many kudos got an area.
    @discardableResult
    func tagUntagged() async throws -> Int {
        guard tagger.isAvailable, !isRunning else { return 0 }
        isRunning = true
        defer { isRunning = false }
        let pending = try repository.fetchAllSortedByDateDescending()
            .filter { $0.area == nil && $0.hasText && !failedTexts.contains($0.text) }
        var tagged = 0
        for item in pending {
            guard let area = try? await tagger.area(for: item.text) else {
                failedTexts.insert(item.text)
                continue
            }
            try repository.updateArea(id: item.id, area: area)
            tagged += 1
        }
        return tagged
    }

    /// Manual change by the user. Nil removes the area.
    func setArea(_ area: KudoArea?, for item: AccomplishmentItem) throws {
        try repository.updateArea(id: item.id, area: area)
    }
}
