import Foundation
import Testing

@testable import KiwiDeskCore

/// A fresh install's first load seeds `gui.json` midway (#91), after
/// the app-wide ledger was read. The ledger it settles on must be
/// the one the seeded file gives the next launch (#4009 ▸ V4-9).
@Suite("Fresh install's app-wide ledger (#4009)", .serialized)
@MainActor
struct FreshInstallAppWideTests {
    private func directory() -> URL {
        testTemporaryDirectory
            .appendingPathComponent("kiwi-fresh-wide-\(UUID().uuidString)")
    }

    @Test("the first load settles on what the seeded file stores")
    func firstLoadMatchesSeed() throws {
        let folder = directory()
        let core = makeTestCore(configDirectory: folder)
        #expect(!core.guiConfigStore.exists)
        core.loadConfig()
        let seeded = try #require(core.guiConfigStore.load())
        #expect(core.isGuiManaged)
        #expect(
            core.appWideLedger.settled
                == (seeded.appWide ?? AppWideSettings())
        )
        #expect(core.appWideLedger.isStored == (seeded.appWide != nil))
    }

    /// The next launch reads the seeded file alone: the first load
    /// must not have settled anything it would not.
    @Test("a relaunch on the seeded file settles on the same ledger")
    func relaunchAgrees() {
        let folder = directory()
        let first = makeTestCore(configDirectory: folder)
        first.loadConfig()
        let next = makeTestCore(configDirectory: folder)
        next.loadConfig()
        #expect(next.appWideLedger.settled == first.appWideLedger.settled)
        #expect(next.appWideLedger.live == first.appWideLedger.live)
        #expect(next.appWideLedger.isStored == first.appWideLedger.isStored)
    }
}
