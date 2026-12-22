import AppKit
import Testing

@testable import KiwiDeskCore

/// The test-core topology pins (#4171). The active-Space pin
/// answers true, which cannot red on a host sitting on a user
/// Desktop; `SpaceReadSeamGuardTests` holds its text, and a test
/// pins the verdict on its own core (#4156).
@Suite("Test-core topology pins")
@MainActor
struct TestCoreSpaceReadPinTests {
    /// A topology pinned on one core answers that core's reading,
    /// the GUI's door included, and no other core's (#4171).
    @Test("a core's topology pin answers its own reading alone")
    func topologyPinStaysOnItsCore() {
        let pinned = makeTestCore()
        let other = makeTestCore()
        pinned.desktopMemory.topology.pinnedSpaces = [
            NativeSpace(
                id: 904_171,
                displayUUID: "UUID-PIN",
                isCurrent: true,
                isUser: true,
                identity: nil
            )
        ]
        pinned.desktopMemory.topology.pinnedMainUUID = "UUID-PIN"
        #expect(pinned.desktopMemory.readDesktops().authority == 1)
        #expect(pinned.desktopReading().mainCurrentSpace == 904_171)
        #expect(other.desktopMemory.readDesktops().spaces.isEmpty)
    }

    /// A test core reads no host Desktop, whatever it leaves
    /// unpinned (#4216). Vacuous on a host without a screen or
    /// SkyLight, where `TestTopologyHostGuardTests` holds the text.
    @Test("an unpinned read on a test core is empty, never the host's")
    func unpinnedReadsAreEmpty() {
        let memory = makeTestCore().desktopMemory
        let bare = memory.topology
        #expect(bare.allSpaces().isEmpty)
        #expect(bare.activeSpaceID() == nil)
        #expect(bare.mainDisplayUUID() == nil)
        #expect(bare.activeDesktopNumber() == nil)
        // The host's own display, so a live read would answer.
        if let screen = NSScreen.screens.first?.kiwiDisplayID,
            let uuid = memory.readDisplayUUID(screen)
        {
            #expect(bare.currentSpace(displayUUID: uuid) == nil)
        }
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = [
            NativeSpace(
                id: 904_216,
                displayUUID: "UUID-PIN",
                isCurrent: true,
                isUser: true,
                identity: nil
            )
        ]
        let snapshot = core.desktopMemory.readDesktops()
        #expect(snapshot.spaces.map(\.id) == [904_216])
        #expect(snapshot.mainUUID == nil)
        #expect(snapshot.mainCurrentSpace == nil)
        #expect(snapshot.authority == nil)
    }
}
