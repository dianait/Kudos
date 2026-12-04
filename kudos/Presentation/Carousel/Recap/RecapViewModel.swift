import Foundation
import Observation

@MainActor
@Observable
final class RecapViewModel {
    enum State: Equatable {
        case idle
        case loading
        case done(String)
        case empty
        case failed
    }

    let year: Int
    /// nil = the whole year.
    var month: Int?
    private(set) var state: State = .idle

    private let generator: RecapGenerator
    private let items: [AccomplishmentItem]

    init(generator: RecapGenerator, items: [AccomplishmentItem], year: Int, month: Int? = nil) {
        self.generator = generator
        self.items = items
        self.year = year
        self.month = month
    }

    func generate() async {
        state = .loading
        do {
            state = .done(try await generator.recap(for: items, year: year, month: month))
        } catch RecapError.noKudos {
            state = .empty
        } catch {
            state = .failed
        }
    }
}
