# SwiftData in Kudos

Kudos stores `AccomplishmentEntity` with SwiftData, in an App Group store shared with the widget and Siri, synced to the user's **private iCloud database** (CloudKit). The model and its versions live in `kudos/Shared/KudosSchema.swift` (`KudosSchemaV1` → `V3`, `KudosMigrationPlan`, lightweight stages only).

## Every model change

- **Real user data.** Kudos is on the App Store: a broken store loses people's kudos. Never change the model without Diana's explicit OK.
- Add a new `KudosSchemaVn` (copy the latest, change it there) and a stage in `KudosMigrationPlan`. Never edit a shipped version in place.
- Lightweight stages cover: new optional or defaulted attribute, storage changes (`.externalStorage`), removed attributes. Renames and value transforms need `.custom` with `willMigrate`/`didMigrate`.
- Test the migration with a store created by the previous App Store build, on a device, before release (CI can't do this).

## CloudKit constraints (break them and local data fails too)

- No `@Attribute(.unique)` or `#Unique` (V1 had it; V2 removed it for iCloud).
- Every attribute has a default value or is optional; every relationship is optional.
- Sync is eventual: code must work when a kudo from another device hasn't arrived yet, and when one arrives later (`ContentView` reacts to remote changes).

## Everyday rules

- Save explicitly (`saveOrRollback()` in the repository); autosave timing is unpredictable. No need to check `hasChanges` first.
- `ModelContext` and `@Model` instances never cross actors. Pass `ModelContainer` or `PersistentIdentifier`/the kudo `id` and re-fetch.
- A new object's `persistentModelID` is temporary until the first save.
- `@Query` only inside views. Elsewhere (repository, intents, widget) use `FetchDescriptor`.
- Counts: `fetchCount`. Large lists: set `propertiesToFetch` so photo bytes aren't loaded (`toDomain(hasPhoto:)` already avoids reading `photoData`).
- `.externalStorage` is a hint, and only for `Data`.
- No property named `description` in a `@Model`; property observers on `@Model` are ignored.
- The in-memory fallback container (store failed to open) shows a warning; anything saved there is lost on quit.

Sources: [SwiftData Pro](https://github.com/twostraws/SwiftData-Agent-Skill) by Paul Hudson (MIT), core rules and CloudKit notes, adapted.
