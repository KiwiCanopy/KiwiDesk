import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiHub's Desktops side on a split screen (#3572 ruling 2): the
/// screen's lines grouped by area in reading order, each group's own
/// shown Space, the unfiled line last in no group, and the line the
/// side opens on (ruling 5). Display A unsplit with
/// Space 1; display B split side by side, Spaces 6 and 3 in its
/// left area (3 shown) and 4 and 5 in its right; B shows Desktop 20
/// and has a full-screen Space 22 elsewhere.
@Suite("Desktop overview by area (#3572)", .serialized)
@MainActor
struct DesktopOverviewAreaTests {
    private func makeCore() -> (KiwiCore, [PlacementID]) {
        let core = makeAuthorityCore()
        core.desktopMemory.topology.pinnedSpaces =
            authorityTopology(
                mainCurrent: 10,
                secondaryCurrent: 20
            ) + [authoritySpace(22, display: "UUID-B", isUser: false)]
        pinTwoDisplays(core)
        let wide = Display(
            id: DisplayID(2),
            name: "B",
            frame: CGRect(x: 100, y: 0, width: 3440, height: 1440)
        )
        connectAuthority(core, [authorityDisplay(1, "A"), wide])
        if let split = ScreenSplit.whole(width: 3440, height: 1440)
            .splitting(0, .sideBySide)
        {
            core.tiler.settings.displayAreas.store(
                split,
                on: wide.fingerprint,
                order: core.liveScreenOrder
            )
        }
        let areas = core.state.workspaces.placements(of: wide.id)
            .map(\.id)
        core.state.workspaces.ensureSpace(SpaceID(1))
        core.state.workspaces.assign(SpaceID(1), to: DisplayID(1))
        // Created right before left, so creation order alone would
        // list the right area's Spaces first.
        for (space, area) in [(4, 1), (6, 0), (5, 1), (3, 0)]
        where areas.count > area {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        if let left = areas.first {
            core.state.workspaces.show(SpaceID(3), on: left)
        }
        return (core, areas)
    }

    private func split(
        _ overview: DesktopOverview
    ) throws -> DesktopOverview.Screen {
        try #require(overview.screens.first { $0.display == DisplayID(2) })
    }

    @Test("lines group by area in reading order, here marked")
    func groupsInReadingOrder() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        let shown = try split(core.desktopOverview(on: areas[1]))
        #expect(shown.spaces.map(\.space) == ["6", "3", "4", "5"])
        #expect(shown.areas.map(\.lines) == [0..<2, 2..<4])
        #expect(shown.areas.map(\.position) == [[.left], [.right]])
        #expect(shown.areas.map(\.isHere) == [false, true])
        let keys = areas.compactMap {
            core.state.workspaces[placement: $0]?.key
        }
        #expect(shown.areas.map(\.key) == keys)
        // Each area marks the Space it shows, the left one's
        // picked, the right one's its first.
        #expect(
            shown.spaces.map(\.isShown) == [false, true, true, false]
        )
        // The unsplit screen has no groups.
        let plain = try #require(
            core.desktopOverview(on: areas[1]).screens.first {
                $0.display == DisplayID(1)
            }
        )
        #expect(plain.areas.isEmpty)
    }

    /// A window no Space holds, in macOS full screen on B.
    private func addUnfiled(_ core: KiwiCore, _ id: UInt32) {
        var entry = AwayWindow(
            id: WindowID(id),
            pid: 900_300,
            appName: "A",
            appBundleID: nil,
            nativeSpace: 22
        )
        entry.isUp = true
        core.state.awayWindows[WindowID(id)] = entry
    }

    @Test("area ranges run in order and cover all but unfiled")
    func rangesCoverTheLines() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        addUnfiled(core, 41)
        let screen = try split(core.desktopOverview(on: areas[0]))
        var next = 0
        for area in screen.areas {
            #expect(area.lines.lowerBound == next)
            next = area.lines.upperBound
        }
        #expect(next == screen.spaces.count - 1)
        #expect(screen.spaces.count == 5)
    }

    @Test("the side opens on the here area's shown line")
    func landingLine() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        func landing(_ here: PlacementID?) throws -> Int {
            try split(core.desktopOverview(on: here)).landingLine
        }
        #expect(try landing(areas[1]) == 2)
        #expect(try landing(areas[0]) == 1)
        // Opened over another screen: the first area's.
        #expect(try landing(core.hub(1)) == 1)
    }

    @Test("the unfiled line stays last, in no area")
    func unfiledStaysLast() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        addUnfiled(core, 40)
        let screen = try split(core.desktopOverview(on: areas[0]))
        let last = try #require(screen.spaces.last)
        #expect(last.space == nil)
        #expect(last.windows.map(\.id) == [WindowID(40)])
        #expect(screen.area(of: screen.spaces.count - 1) == nil)
        #expect(screen.areas.last?.lines.upperBound == screen.spaces.count - 1)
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
