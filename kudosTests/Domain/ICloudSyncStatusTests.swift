import Testing
@testable import kudos

@Suite("iCloud sync status")
struct ICloudSyncStatusTests {
    @Test("No iCloud account means signed out, whatever the store did")
    func signedOut() {
        #expect(ICloudSyncStatus.resolve(isSignedInToICloud: false, isSyncActive: true) == .signedOut)
        #expect(ICloudSyncStatus.resolve(isSignedInToICloud: false, isSyncActive: false) == .signedOut)
    }

    @Test("Signed in and sync active is on")
    func on() {
        #expect(ICloudSyncStatus.resolve(isSignedInToICloud: true, isSyncActive: true) == .on)
    }

    @Test("Signed in but store opened without sync is unavailable")
    func unavailable() {
        #expect(ICloudSyncStatus.resolve(isSignedInToICloud: true, isSyncActive: false) == .unavailable)
    }
}
