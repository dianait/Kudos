import Foundation

/// What the user should know about iCloud sync of their kudos.
enum ICloudSyncStatus: Equatable {
    /// Signed in to iCloud and the synced store is open.
    case on
    /// The device has no iCloud account (or iCloud Drive is off for the app).
    case signedOut
    /// Signed in, but the store opened without sync.
    case unavailable

    static func resolve(isSignedInToICloud: Bool, isSyncActive: Bool) -> ICloudSyncStatus {
        guard isSignedInToICloud else { return .signedOut }
        return isSyncActive ? .on : .unavailable
    }

    /// Reads the current iCloud account and whether the store opened with sync.
    static func current() -> ICloudSyncStatus {
        resolve(
            isSignedInToICloud: FileManager.default.ubiquityIdentityToken != nil,
            isSyncActive: KudosStore.isCloudKitActive)
    }
}
