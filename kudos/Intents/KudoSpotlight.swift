import AppIntents
import CoreSpotlight
import os

/// Kudos in Spotlight search. Tapping a result runs `OpenKudoIntent`, which
/// shows that kudo on the carousel. The index is rebuilt from the store each
/// time the app leaves the screen, so edits and deletions show up too. It
/// stays on the device, and people can hide Kudos from search in
/// Settings › Search › Kudos.
enum KudoSpotlight {
    private static let logger = Logger(subsystem: "dev.dianait.kudosapp", category: "Spotlight")

    static func reindex(_ items: [AccomplishmentItem]) async {
        let entities = KudoSearch.indexable(items).map(KudoEntity.init(item:))
        do {
            try await CSSearchableIndex.default().deleteAppEntities(ofType: KudoEntity.self)
            try await CSSearchableIndex.default().indexAppEntities(entities)
        } catch {
            logger.error("Could not index kudos in Spotlight: \(error.localizedDescription, privacy: .public)")
        }
    }
}
