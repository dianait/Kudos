import Foundation

/// Equality compares every field, not only `id`: an edited kudo must differ
/// from its old version, or SwiftUI and Observation treat the change as no
/// change and keep showing the old text.
struct AccomplishmentItem: Identifiable, Equatable, Hashable {
    let id: String
    let date: Date
    let text: String
    let colorHex: String
    let photoData: Data?
    
    var hasPhoto: Bool {
        photoData != nil
    }

    var hasText: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
