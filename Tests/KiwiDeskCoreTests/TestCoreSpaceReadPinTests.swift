import Foundation
import Testing

@testable import KiwiDeskCore

/// The display-UUID read both `makeTestCore` twins pin (#3442) still
/// answers a suite's stated override over its per-process memo. The
/// active-Space pin answers true, which cannot red on a host
/// sitting on a user Desktop; `SpaceReadSeamGuardTests`
/// holds its text, and a test pins the verdict on its own core
/// (#4156).
@Suite("Test-core display-UUID and topology pins")
@MainActor
struct TestCoreSpaceReadPinTests {
    @Test("a stated display-UUID override answers through the pin")
    func displayUUIDTakesTheOverride() {
        let core = makeTestCore()
        // A display no host holds, read once first so the memo holds
        // it: the override must still beat the memoized answer.
        let display = DisplayID(903_442)
        #expect(core.desktopMemory.readDisplayUUID(display) == nil)
        NativeSpaces.displayUUIDOverride = { _ in "UUID-PIN" }
        defer { NativeSpaces.displayUUIDOverride = nil }
        #expect(core.desktopMemory.readDisplayUUID(display) == "UUID-PIN")
    }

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

    /// `isPinned` is a hand list of the pins a snapshot reads; a pin
    /// it missed would hand its core no reading (#4171). The label
    /// census reds a new pin until it joins `isPinned` and this list;
    /// `pinnedCurrentSpace` stays out, since no snapshot reads it.
    @Test("each snapshot pin alone counts as a stated topology")
    func everySnapshotPinCounts() {
        var pins: [SpaceTopology] = []
        var one = SpaceTopology()
        one.pinnedSpaces = []
        pins.append(one)
        one = SpaceTopology()
        one.pinnedActiveSpace = 1
        pins.append(one)
        one = SpaceTopology()
        one.pinnedMainUUID = "UUID-PIN"
        pins.append(one)
        one = SpaceTopology()
        one.pinnedDesktopNumber = 1
        pins.append(one)
        let everyPinCounts = pins.allSatisfy { $0.isPinned }
        #expect(everyPinCounts)
        #expect(!SpaceTopology().isPinned)
        let labels = Set(
            Mirror(reflecting: SpaceTopology()).children.compactMap(\.label)
        )
        #expect(
            labels == [
                "pinnedSpaces", "pinnedActiveSpace", "pinnedMainUUID",
                "pinnedDesktopNumber", "pinnedCurrentSpace",
            ]
        )
    }
}
