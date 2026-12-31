import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiHub's Spaces side reads every screen at once (#1229): a
/// column per screen in physical order, the Spaces on the Desktop it
/// shows and their members, and nothing of a Desktop no screen shows
/// (#4229). Two screens: Built-in (A, main,
/// Desktops 10 and 11) right of DELL (B, Desktops 20 and 21).
@Suite("Spaces side reading", .serialized)
@MainActor
struct DesktopOverviewTests {
    /// The process-global seam as this test found it (tests.md).
    private let savedMainID: (() -> DisplayID)?

    init() { savedMainID = PositionalDisplays.mainIDOverride }

    private func makeCore() -> KiwiCore {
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
                // Left of Built-in and below it: left to right comes
                // first, so a sort by height alone reds.
                Display(
                    id: DisplayID(2),
                    name: "DELL",
                    frame: CGRect(x: -100, y: -50, width: 100, height: 100)
                ),
            ]
        )
        for space in ["1", "2", "5"] {
            core.state.workspaces.ensureSpace(SpaceID(space))
        }
        core.state.workspaces.assign("1", to: DisplayID(1))
        core.state.workspaces.assign("2", to: DisplayID(1))
        core.state.workspaces.assign("5", to: DisplayID(2))
        core.state.workspaces.activate("1")
        return core
    }

    private func reset() {
        PositionalDisplays.mainIDOverride = savedMainID
    }

    private func track(
        _ core: KiwiCore,
        _ id: UInt32,
        in space: SpaceID,
        fullScreen: Bool = false
    ) {
        var window = ManagedWindow(
            id: WindowID(id),
            pid: 900_300,
            appName: "A"
        )
        window.isFullscreen = fullScreen
        core.state.apply(.windowCreated(window))
        core.state.workspaces.add(WindowID(id), to: space)
    }

    private func away(
        _ core: KiwiCore,
        _ id: UInt32,
        on native: UInt64,
        in space: SpaceID?
    ) {
        var entry = AwayWindow(
            id: WindowID(id),
            pid: 900_300,
            appName: "A",
            appBundleID: nil,
            nativeSpace: native
        )
        entry.isUp = true
        core.state.awayWindows[WindowID(id)] = entry
        if let space {
            core.state.rememberedSpaces[WindowID(id)] = .departed(space)
        }
    }

    @Test("columns run left to right, marked main and here, never moved")
    func screensInPhysicalOrder() {
        let core = makeCore()
        defer { reset() }
        let overview = core.desktopOverview(on: core.hub(1))
        #expect(overview.screens.map(\.name) == ["DELL", "Built-in"])
        #expect(overview.screens.map(\.isMain) == [false, true])
        #expect(overview.screens.map(\.isHere) == [false, true])
    }

    /// The facts stay whole: the view leaves out what is off (#4460).
    @Test("a line carries its own icon and layout, whatever is shown")
    func linesCarryTheirIcon() throws {
        let core = makeCore()
        defer { reset() }
        core.tiler.settings.spaceIcons[SpaceID("1")] = "house"
        core.tiler.settings.spaceIcons[SpaceID("5")] = "3"
        core.execute("kiwihub.set_space_parts", args: [])
        let overview = core.desktopOverview(on: core.hub(1))
        #expect(overview.spaceParts.isEmpty)
        let lines = overview.screens.flatMap(\.spaces)
        let icons = Dictionary(
            uniqueKeysWithValues: lines.compactMap { line in
                line.space.map { ($0.raw, line.icon) }
            }
        )
        #expect(icons["1"] == .symbol("house"))
        // No icon, never the ID a second time.
        #expect(icons["2"] == .some(nil))
        #expect(icons["5"] == .text("3", tinted: true))
        #expect(lines.allSatisfy { $0.mode != nil })
        core.execute("kiwihub.set_space_parts", args: [.string("layout")])
        #expect(core.desktopOverview(on: nil).spaceParts == [.layout])
    }

    /// macOS numbers twins by its own order, not position (#3496).
    @Test("numbered twins carry their position; other screens none")
    func twinPositions() {
        let core = makeCore()
        defer { reset() }
        #expect(
            core.desktopOverview(on: nil).screens.map(\.position)
                == [nil, nil]
        )
        core.state.workspaces.upsertDisplay(authorityDisplay(1, "Twin (1)"))
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(2),
                name: "Twin (2)",
                frame: CGRect(x: -100, y: -50, width: 100, height: 100)
            )
        )
        let screens = core.desktopOverview(on: nil).screens
        #expect(screens.map(\.name) == ["Twin (2)", "Twin (1)"])
        #expect(screens.map(\.position) == [.left, .right])
    }

    @Test("each screen lists its own Spaces and their members")
    func spacesPerScreen() {
        let core = makeCore()
        defer { reset() }
        track(core, 1, in: "1")
        track(core, 2, in: "1", fullScreen: true)
        let screens = core.desktopOverview(on: core.hub(1)).screens
        #expect(screens[0].spaces.map(\.space) == ["5"])
        #expect(screens.map(\.isBehindFullScreen) == [false, false])
        let builtIn = screens[1]
        #expect(builtIn.spaces.map(\.space) == ["1", "2"])
        #expect(builtIn.spaces.map(\.isShown) == [true, false])
        let line = builtIn.spaces[0]
        #expect(line.windows.map(\.id) == [WindowID(1), WindowID(2)])
        #expect(line.windows.map(\.block) == [nil, .fullScreen])
        #expect(builtIn.spaces[1].windows.isEmpty)
    }

    @Test("a window on a Desktop no screen shows is listed nowhere")
    func hiddenDesktopIsAbsent() {
        let core = makeCore()
        defer { reset() }
        track(core, 1, in: "1")
        away(core, 7, on: 11, in: "2")
        away(core, 8, on: 11, in: nil)
        away(core, 9, on: 21, in: "5")
        let overview = core.desktopOverview(on: core.hub(1))
        #expect(overview.windows.map(\.id) == [WindowID(1)])
        #expect(
            overview.screens.flatMap(\.spaces).allSatisfy {
                $0.space != nil
            }
        )
    }
}

extension KiwiCore {
    /// The area a test opens KiwiHub over on display `id`: its
    /// first area, the whole screen while it is not split (#3572).
    fileprivate func hub(_ id: UInt32) -> PlacementID {
        hubArea(DisplayID(id))
    }

    fileprivate func hubArea(_ display: DisplayID) -> PlacementID {
        state.workspaces.placementOrWhole(of: display)
    }
}
