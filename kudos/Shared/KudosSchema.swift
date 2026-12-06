import Foundation
import SwiftData

/// The model every install had before iCloud sync. It must stay exactly as it
/// shipped: SwiftData recognises existing stores by this shape.
enum KudosSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [AccomplishmentEntity.self] }

    @Model
    final class AccomplishmentEntity {
        // swiftlint:disable:next cloudkit_unique_constraint - shipped V1 schema, must stay as it was for migration
        @Attribute(.unique) var id: String
        var date: Date
        var text: String
        var colorHex: String
        var photoData: Data?

        init(id: String, date: Date, text: String, colorHex: String, photoData: Data?) {
            self.id = id
            self.date = date
            self.text = text
            self.colorHex = colorHex
            self.photoData = photoData
        }
    }
}

/// CloudKit-compatible model: CloudKit rejects unique constraints and needs a
/// default for every non-optional attribute. Photos move to external storage so
/// they sync as assets instead of bloating each record. Duplicate ids are still
/// prevented in code (backup import checks existing ids).
enum KudosSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [AccomplishmentEntity.self] }

    @Model
    final class AccomplishmentEntity {
        var id: String = UUID().uuidString
        var date: Date = Date.now
        var text: String = ""
        var colorHex: String = "yellow"
        @Attribute(.externalStorage) var photoData: Data?

        init(
            id: String = UUID().uuidString,
            date: Date,
            text: String,
            colorHex: String,
            photoData: Data?
        ) {
            self.id = id
            self.date = date
            self.text = text
            self.colorHex = colorHex
            self.photoData = photoData
        }
    }
}

/// Adds the optional `areaRaw` (a `KudoArea` raw value). Optional with no
/// default needed, so CloudKit accepts it and V2 data migrates untouched.
enum KudosSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    static var models: [any PersistentModel.Type] { [AccomplishmentEntity.self] }

    @Model
    final class AccomplishmentEntity {
        var id: String = UUID().uuidString
        var date: Date = Date.now
        var text: String = ""
        var colorHex: String = "yellow"
        @Attribute(.externalStorage) var photoData: Data?
        var areaRaw: String?

        init(
            id: String = UUID().uuidString,
            date: Date,
            text: String,
            colorHex: String,
            photoData: Data?,
            areaRaw: String? = nil
        ) {
            self.id = id
            self.date = date
            self.text = text
            self.colorHex = colorHex
            self.photoData = photoData
            self.areaRaw = areaRaw
        }
    }
}

typealias AccomplishmentEntity = KudosSchemaV3.AccomplishmentEntity

enum KudosMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [KudosSchemaV1.self, KudosSchemaV2.self, KudosSchemaV3.self] }

    /// Only constraints, storage and a new optional field change, no data is transformed.
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: KudosSchemaV1.self, toVersion: KudosSchemaV2.self),
            .lightweight(fromVersion: KudosSchemaV2.self, toVersion: KudosSchemaV3.self)
        ]
    }
}
