import Foundation
import Testing

@testable import KiwiDeskCore

/// A fresh install's first load seeds `gui.json` midway (#91),
/// after the app-wide ledger was read, and stores no app-wide group:
/// the #1741/#3237 crossing it leaves owed ends at the relaunch's
/// first profile apply (#4009 ▸ V4-9 ▸ Ruling). That crossing must
/// end on the values the first launch ran with, so a change to the
/// shipped pace cannot move a new user's speeds on launch two.
@Suite("Fresh install's app-wide ledger (#4009)", .serialized)
@MainActor
struct FreshInstallAppWideTests {
    private func directory() -> URL {
        testTemporaryDirectory
            .appendingPathComponent("kiwi-fresh-wide-\(UUID().uuidString)")
    }

    @Test("the first load runs on the defaults and stores no group")
    func firstLoadOnDefaults() throws {
        let core = makeTestCore(configDirectory: directory())
        #expect(!core.guiConfigStore.exists)
        core.loadConfig()
        let seeded = try #require(core.guiConfigStore.load())
        #expect(core.isGuiManaged)
        #expect(seeded.appWide == nil)
        #expect(core.appWideLedger.settled == AppWideSettings())
        #expect(core.appWideLedger.live == AppWideSettings())
        #expect(!core.appWideLedger.owes)
    }

    @Test("the relaunch's crossing ends on the first launch's values")
    func relaunchCrossingKeepsTheValues() throws {
        let folder = directory()
        let first = makeTestCore(configDirectory: folder)
        first.loadConfig()
        let next = makeTestCore(configDirectory: folder)
        next.loadConfig()
        #expect(next.appWideLedger.owes)
        next.adoptAppWide(
            from: Profile(
                name: "first",
                monitorSets: [MonitorSet(monitors: ["A:1x1"])],
                spaceModes: ["1": .bsp],
                settings: TilingSettings(),
                savedAt: Date(timeIntervalSince1970: 1_780_000_000)
            )
        )
        #expect(!next.appWideLedger.owes)
        #expect(next.appWideLedger.settled == first.appWideLedger.settled)
        #expect(next.appWideLedger.live == first.appWideLedger.live)
        let stored = try #require(next.guiConfigStore.load()?.appWide)
        #expect(stored == first.appWideLedger.settled)
    }
}
