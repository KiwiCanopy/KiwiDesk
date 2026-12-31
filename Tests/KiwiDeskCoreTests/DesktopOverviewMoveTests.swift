import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The Spaces side's doors name only the Space and read its screen
/// at the press (#4233): a jump goes to the Space, or, behind a
/// full-screen Space, to the Desktop the screen holds then. Two
/// screens: Built-in (A, Desktops 10 and 11, full-screen Space 12)
/// and DELL (B, Desktops 20 and 21).
/// `WMBridge.classResolverOverride` is process-global, so serialized.
@Suite("Spaces side moves", .serialized)
@MainActor
struct DesktopOverviewMoveTests {
    /// The process-global seam as this test found it (tests.md).
    private let savedMainID: (() -> DisplayID)?

    init() { savedMainID = PositionalDisplays.mainIDOverride }

    private func show(_ core: KiwiCore, _ front: UInt64) {
        core.desktopMemory.topology.pinnedSpaces =
            authorityTopology(mainCurrent: front, secondaryCurrent: 20)
            + [
                authoritySpace(
                    12,
                    display: "UUID-A",
                    current: front == 12,
                    isUser: false
                )
            ]
        core.desktopMemory.fileShown(core.desktopMemory.readDesktops())
        core.refileTilingToggles()
    }

    @MainActor
    private final class Presses { var ids: Set<Int32> = [] }

    /// Desktop switches press macOS's shortcut, whose id counts from
    /// 118 for Desktop 1.
    private func makeCore() -> (KiwiCore, Presses) {
        WMBridge.classResolverOverride = { _ in nil }
        let core = makeAuthorityCore()
        // After the build, which installs the machine's own main.
        PositionalDisplays.mainIDOverride = { DisplayID(1) }
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        pinTwoDisplays(core)
        connectAuthority(
            core,
            [
                authorityDisplay(1, "Built-in"),
                authorityDisplay(2, "DELL", x: -100),
            ]
        )
        for space in ["1", "2", "5"] {
            core.state.workspaces.ensureSpace(SpaceID(space))
        }
        core.state.workspaces.assign("1", to: DisplayID(1))
        core.state.workspaces.assign("2", to: DisplayID(1))
        core.state.workspaces.assign("5", to: DisplayID(2))
        core.state.workspaces.activate("1")
        show(core, 10)
        let presses = Presses()
        let keys = core.desktopMemory.keyPress
        keys.isAvailable = { true }
        keys.read = {
            presses.ids.insert($0)
            return .init(isOn: true, key: 18, flags: 0)
        }
        keys.post = { _ in true }
        keys.after = { _, _ in }
        return (core, presses)
    }

    private func reset() {
        PositionalDisplays.mainIDOverride = savedMainID
        WMBridge.classResolverOverride = nil
    }

    @Test("a move files the window in the Space")
    func moveFiles() {
        let (core, _) = makeCore()
        defer { reset() }
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: WindowID(1), pid: 900_300, appName: "A")
            )
        )
        core.state.workspaces.add(WindowID(1), to: "1")
        #expect(core.overviewMove(WindowID(1), into: "2", follow: false))
        #expect(core.state.workspaces.space(of: WindowID(1)) == "2")
        #expect(core.state.workspaces.activeSpace == "1")
        #expect(core.overviewMove(WindowID(1), into: "1", follow: false))
        #expect(core.overviewMove(WindowID(1), into: "2", follow: true))
        #expect(core.state.workspaces.activeSpace == "2")
    }

    @Test("a jump to a shown screen's Space switches no Desktop")
    func jumpFocusesTheSpace() {
        let (core, presses) = makeCore()
        defer { reset() }
        core.overviewJump(to: "2", lastFocused: nil)
        #expect(core.state.workspaces.activeSpace == "2")
        #expect(presses.ids.isEmpty)
    }

    @Test(
        "behind a full-screen Space a jump goes to the Desktop held then",
        arguments: [(UInt64(10), Int32(118)), (11, 119)]
    )
    func jumpReadsTheHeldDesktop(_ held: UInt64, _ shortcut: Int32) {
        let (core, presses) = makeCore()
        defer { reset() }
        show(core, held)
        show(core, 12)
        core.overviewJump(to: "2", lastFocused: nil)
        #expect(presses.ids == [shortcut])
    }

    @Test("behind a full-screen Space a jump prefers the last window")
    func jumpGoesToTheLastFocused() {
        let (core, presses) = makeCore()
        defer { reset() }
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: WindowID(1), pid: 900_300, appName: "A")
            )
        )
        core.state.workspaces.add(WindowID(1), to: "2")
        show(core, 12)
        core.overviewJump(to: "2", lastFocused: WindowID(1))
        #expect(core.state.workspaces.activeSpace == "2")
        #expect(presses.ids.isEmpty)
    }

    /// B's Desktop is shown while A's is not.
    @Test("a full-screen Space on one screen leaves the other's jump")
    func jumpReadsTheSpacesScreen() {
        let (core, presses) = makeCore()
        defer { reset() }
        show(core, 12)
        core.overviewJump(to: "5", lastFocused: nil)
        #expect(core.state.workspaces.activeSpace == "5")
        #expect(presses.ids.isEmpty)
    }
}
