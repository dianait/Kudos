import Foundation

// The @Model itself lives in Shared/KudosSchema.swift (versioned, shared with
// the widget); these mappings are app-only.

extension AccomplishmentEntity {
    /// With `hasPhoto` the photo bytes are not read (external storage loads a
    /// file per photo on access).
    func toDomain(hasPhoto: Bool? = nil) -> AccomplishmentItem {
        AccomplishmentItem(
            id: id,
            date: date,
            text: text,
            colorHex: colorHex,
            photoData: hasPhoto == nil ? photoData : nil,
            area: areaRaw.flatMap(KudoArea.init(rawValue:)),
            hasPhoto: hasPhoto
        )
    }
}

extension AccomplishmentEntity {
    convenience init(from new: NewAccomplishment) {
        self.init(
            date: new.date,
            text: new.text ?? "",
            colorHex: new.color,
            photoData: new.photoData
        )
    }
}
