import Foundation

/// Equality compares every field, not only `id`: an edited kudo must differ
/// from its old version, or SwiftUI and Observation treat the change as no
/// change and keep showing the old text.
struct AccomplishmentItem: Identifiable, Equatable, Hashable {
    let id: String
    let date: Date
    let text: String
    let colorHex: String
    /// Nil in lists, which only need `hasPhoto`; filled for backups and new kudos.
    let photoData: Data?
    /// Nil while untagged: no Apple Intelligence, text not tagged yet, or a photo-only kudo.
    var area: KudoArea? = nil
    let hasPhoto: Bool

    init(
        id: String, date: Date, text: String, colorHex: String, photoData: Data?,
        area: KudoArea? = nil, hasPhoto: Bool? = nil
    ) {
        self.id = id
        self.date = date
        self.text = text
        self.colorHex = colorHex
        self.photoData = photoData
        self.area = area
        self.hasPhoto = hasPhoto ?? (photoData != nil)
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
