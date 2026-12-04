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
    /// Nil while untagged: no Apple Intelligence, text not tagged yet, or a photo-only kudo.
    var area: KudoArea? = nil
    
    var hasPhoto: Bool {
        photoData != nil
    }

    var hasText: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Fixed list of areas a kudo can belong to. The raw value is what is stored
/// and what the backup file contains, so never rename a case.
enum KudoArea: String, CaseIterable, Codable, Hashable {
    case work, health, learning, people, creativity, other
}
