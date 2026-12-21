import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// What a held Space brings to its origin number (#4137): its
/// tiling toggle, stack flip and visits, replacing what another
/// arrangement's Space left under that number. The DELL's 3 is held
/// as 5 on `HeldSpaceDesk`'s built-in, whose profile has a 3 too.
@Suite("Held Space homecoming (#4137)", .serialized)
@MainActor
struct HeldSpaceHomecomingTests {
    private let desk = HeldSpaceDesk()
    private let home = SpaceID(3)
    private let held = SpaceID(5)

    private func undocked() throws -> KiwiCore {
        let core = try desk.docked()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces[held]?.name == home)
        // The built-in profile's own 3 has made its choices.
        core.state.tilingToggles = [home: true]
        core.desktopMemory.tilingToggleDesktop = [home: 9]
        core.desktopMemory.tilingToggles = [6: [home: true], 8: [home: true]]
        core.desktopMemory.stackFlips = [4: [home: .top], 8: [home: .top]]
        return core
    }

    private func redock(_ core: KiwiCore) throws {
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        try #require(core.state.heldSpaces.isEmpty)
        try #require(core.state.workspaces[held] == nil)
    }

    @Test("its toggle and flip replace the number's on every Desktop")
    func broughtChoicesWin() throws {
        let core = try undocked()
        core.state.tilingToggles[held] = false
        core.desktopMemory.tilingToggleDesktop[held] = 4
        core.desktopMemory.tilingToggles[6]?[held] = false
        core.desktopMemory.stackFlips[4]?[held] = .left
        try redock(core)
        #expect(core.state.tilingToggles == [home: false])
        #expect(core.desktopMemory.tilingToggleDesktop == [home: 4])
        #expect(core.desktopMemory.tilingToggles == [6: [home: false]])
        #expect(core.desktopMemory.stackFlips == [4: [home: .left]])
    }

    @Test("with none of its own, the number is back to normal")
    func absenceWins() throws {
        let core = try undocked()
        try redock(core)
        #expect(core.state.tilingToggles.isEmpty)
        #expect(core.desktopMemory.tilingToggleDesktop.isEmpty)
        #expect(core.desktopMemory.tilingToggles.isEmpty)
        #expect(core.desktopMemory.stackFlips.isEmpty)
    }

    @Test("its visits come home under the number")
    func visitsComeHome() throws {
        let core = try undocked()
        let key = SpaceHistory.Key.allScreens
        core.spaceHistory.trails = SpaceHistory()
        for space in [SpaceID(1), held, SpaceID(2)] {
            core.spaceHistory.trails.visit(space, under: key)
        }
        try redock(core)
        // The re-dock may file visits of its own behind these.
        let list = core.spaceHistory.trails.entries(under: key).list
        #expect(Array(list.prefix(3)) == [SpaceID(1), home, SpaceID(2)])
    }

    /// Tiling off and hidden on the DELL, 3 has no layout to bring
    /// its windows back: the built-in 3's own window, tiled until
    /// now, and a returning one each need a capture there (#3008).
    @Test("a hidden Space coming home keeps its windows' way back")
    func parkedWindowsComeAlong() throws {
        let core = try undocked()
        let (main, side) = twoScreens(core)
        defer { Self.restoreScreens() }
        let (own, returning) = (WindowID(40), WindowID(10))
        core.state.windows.upsert(desk.window(40))
        core.state.workspaces.add(own, to: home)
        core.execute("focus_space", args: [.string("4")])
        core.state.tilingToggles[held] = false
        let onMain = GeometryUtils.axVisibleFrame(of: main)
        core.tiler.seedStash(
            returning,
            frame: onMain.insetBy(dx: 300, dy: 200)
        )
        core.tiler.forgetStash(own)
        try redock(core)
        try #require(core.state.isTilingOff(home))
        try #require(core.state.workspaces.display(of: home) == desk.dell.id)
        try #require(!core.state.workspaces.visibleSpaces.contains(home))
        let onSide = GeometryUtils.axVisibleFrame(of: side)
        for window in [own, returning] {
            let capture = core.tiler.stashOriginal(window)
            #expect(capture.map { onSide.contains($0) } == true)
        }
    }

    private static let savedList = ScreenList.override
    private static let savedFrames = GeometryUtils.appKitVisibleFrameOverride

    /// The built-in and the DELL side by side, through the screen
    /// seams; animation off, since a fake screen has no display link.
    private func twoScreens(_ core: KiwiCore) -> (NSScreen, NSScreen) {
        let main = FakeScreen(desk.builtIn.id, x: 0)
        let side = FakeScreen(desk.dell.id, x: 1000)
        ScreenList.override = { [main, side] }
        GeometryUtils.appKitVisibleFrameOverride = { $0.frame }
        core.tiler.visibleBounds = { GeometryUtils.axVisibleFrame(of: $0) }
        core.tiler.animation.isEnabled = false
        return (main, side)
    }

    private static func restoreScreens() {
        ScreenList.override = savedList
        GeometryUtils.appKitVisibleFrameOverride = savedFrames
    }
}

/// A screen AppKit never drew: its number and a frame of its own,
/// since AppKit traps on an undrawn screen's frame.
private final class FakeScreen: NSScreen {
    private let number: UInt32
    private let rect: CGRect

    init(_ display: DisplayID, x: CGFloat) {
        number = display.raw
        rect = CGRect(x: x, y: 0, width: 1000, height: 800)
        super.init()
    }

    override var frame: NSRect { rect }
    override var visibleFrame: NSRect { rect }

    override var deviceDescription: [NSDeviceDescriptionKey: Any] {
        [NSDeviceDescriptionKey("NSScreenNumber"): NSNumber(value: number)]
    }
}
