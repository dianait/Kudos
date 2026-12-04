import Foundation

struct BackupFile: Codable, Equatable {
    static let currentSchemaVersion: Int = 1

    let schemaVersion: Int
    let exportedAt: Date
    let appVersion: String?
    let accomplishments: [AccomplishmentBackup]
}

struct AccomplishmentBackup: Codable, Equatable {
    let id: String
    let date: Date
    let text: String
    let colorHex: String
    let photoBase64: String?
    /// Optional: backups made before areas existed have no such key.
    let area: String?
}

extension AccomplishmentItem {
    func toBackup() -> AccomplishmentBackup {
        AccomplishmentBackup(
            id: id,
            date: date,
            text: text,
            colorHex: colorHex,
            photoBase64: photoData?.base64EncodedString(),
            area: area?.rawValue
        )
    }
}
