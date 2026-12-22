import Foundation
import Testing

@testable import KiwiDesk

/// A row gated on the window-management bridge is indexed only
/// where the bridge is up: hidden without it, never greyed (#1145).
/// The sticky reach has no row at all (#4233): Lua and the CLI
/// alone set it.
@Suite("Desktop bridge rows in search")
@MainActor
struct DesktopBridgeRowSearchTests {
    /// The capability-PRESENT branch: every other suite indexes
    /// with no Desktop reach.
    @Test("a bridge-gated row is indexed only with the bridge")
    func indexedOnlyWithTheBridge() {
        let bridged = DesktopCapability(
            drive: true,
            move: false,
            switch: false
        )
        #expect(
            !SettingsSearchIndex.indexes(
                .shortcuts(.desktopCue),
                reach: .noDesktops
            )
        )
        #expect(
            SettingsSearchIndex.indexes(
                .shortcuts(.desktopCue),
                reach: bridged
            )
        )
    }

    @Test("the sticky reach has no Settings row")
    func stickyReachIsLuaOnly() {
        #expect(SettingKey.borders(.stickyDesktopReach).placement == .luaOnly)
    }
}
