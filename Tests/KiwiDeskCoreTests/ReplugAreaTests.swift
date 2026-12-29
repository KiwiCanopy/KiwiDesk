import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A split screen's return (#3860): the area the focused Space lands
/// in keeps it, and the others show what they showed on that Desktop.
@Suite("Replug restores the other areas (#3860)", .serialized)
@MainActor
struct ReplugAreaTests {
    /// The LG split side by side: `Code` left, `Docs` and `Browse`
    /// right.
    private func desk() throws -> ReplugDesk {
        var desk = ReplugDesk()
        let split = try #require(
            ScreenSplit.whole(width: 3440, height: 1440)
                .splitting(0, .sideBySide)
        )
        desk.settings.displayAreas.store(
            split,
            on: desk.lg.fingerprint,
            order: ScreenOrder(desk.both)
        )
        let right = ScreenAreaKey(
            fingerprint: desk.lg.fingerprint,
            areaID: 1
        ).description
        desk.pins = ["Docs": right, "Browse": right]
        return desk
    }

    /// Docked, the user in `Code` with `Browse` beside it.
    private func docked(_ desk: ReplugDesk) throws -> KiwiCore {
        let core = try desk.undocked(on: "Code")
        try desk.replug(core)
        #expect(shown(core, desk) == ["Code", "Docs"])
        try desk.go(core, to: "Browse")
        try desk.go(core, to: "Code")
        #expect(shown(core, desk) == ["Code", "Browse"])
        return core
    }

    private func shown(_ core: KiwiCore, _ desk: ReplugDesk) -> [String] {
        core.state.workspaces.placements(of: desk.lg.id).map {
            core.state.workspaces.activeSpace(on: $0.id)?.raw ?? "none"
        }
    }

    @Test(
        "the other area shows the Space it showed",
        arguments: ReplugDesk.Order.allCases
    )
    func otherAreaRemembers(order: ReplugDesk.Order) throws {
        let desk = try desk()
        defer { desk.reset() }
        let core = try docked(desk)
        desk.unplug(core)
        try desk.replug(core, order: order)
        #expect(shown(core, desk) == ["Code", "Browse"])
        #expect(core.state.workspaces.activeSpace == SpaceID("Code"))
        #expect(core.focusedWindowID == desk.window(of: "Code"))
    }

    /// The Desktop's cursor from an older swipe is not what the
    /// screen showed.
    @Test(
        "with the focus elsewhere, every area shows what it showed",
        arguments: ReplugDesk.Order.allCases
    )
    func focusOnTheOtherScreen(order: ReplugDesk.Order) throws {
        let desk = try desk()
        defer { desk.reset() }
        let core = try docked(desk)
        let key = try #require(
            core.desktopMemory.topology.desktopSnapshot().mainCurrentKey
        )
        core.desktopMemory.virtualSpaces[key] = SpaceID("Docs")
        try desk.go(core, to: "Comms")
        desk.unplug(core)
        try desk.replug(core, order: order)
        #expect(shown(core, desk) == ["Code", "Browse"])
        #expect(core.state.workspaces.activeSpace == SpaceID("Comms"))
        #expect(
            core.state.workspaces.activeSpace(on: desk.builtIn.id)
                == SpaceID("Comms")
        )
    }

    @Test("the focused Space outranks its area's memory")
    func focusOutranksMemory() throws {
        let desk = try desk()
        defer { desk.reset() }
        let core = try docked(desk)
        desk.unplug(core)
        try desk.go(core, to: "Docs")
        try desk.replug(core)
        #expect(shown(core, desk) == ["Code", "Docs"])
        #expect(core.state.workspaces.activeSpace == SpaceID("Docs"))
    }

    @Test("a lineup shown before the unplug is shown again")
    func lineupReturns() throws {
        let desk = try desk()
        defer { desk.reset() }
        let core = try docked(desk)
        let defined = core.execute(
            "define_lineup",
            args: [
                .string("Read"),
                .object([
                    "2/1": .string("Code"), "2/1#1": .string("Docs"),
                ]),
            ]
        )
        #expect(defined.isSuccess)
        #expect(
            core.execute("focus_lineup", args: [.string("Read")]).isSuccess
        )
        #expect(shown(core, desk) == ["Code", "Docs"])
        desk.unplug(core)
        try desk.replug(core)
        #expect(shown(core, desk) == ["Code", "Docs"])
    }

    /// The wall clock steps past the report, since `makeTestCore`
    /// freezes it and a tie reads as "since".
    @Test("a press or a commanded focus since leaves the areas alone")
    func laterActStandsDown() throws {
        for commanded in [false, true] {
            let desk = try desk()
            defer { desk.reset() }
            let core = try docked(desk)
            desk.unplug(core)
            let base = core.wallClock()
            core.wallClock = { base.addingTimeInterval(1) }
            try desk.replug(core) {
                core.wallClock = { base.addingTimeInterval(2) }
                if commanded {
                    core.focusWindow(
                        desk.window(of: "Comms"),
                        refocusRetile: false,
                        warp: false
                    )
                } else {
                    core.stampLeftClick(at: CGPoint(x: 10, y: 10))
                }
            }
            #expect(
                shown(core, desk) == ["Code", "Docs"],
                "commanded: \(commanded)"
            )
        }
    }

    @Test("a profile loaded while the change settles drops the debt")
    func supersedeDropsTheDebt() throws {
        let desk = try desk()
        defer { desk.reset() }
        let core = try docked(desk)
        desk.unplug(core)
        desk.connect(core, docked: true)
        core.handleDesktopChange()
        #expect(core.desktopMemory.returnedScreens != nil)
        core.handle(.displaysChanged([desk.builtIn, desk.lg]))
        core.execute("load_profile", args: [.string("Desk")])
        #expect(core.desktopMemory.returnedScreens == nil)
    }

    /// macOS reports in-between layouts (#1612): a screen that drops
    /// again before its memory was shown files nothing over it.
    @Test("a flapping replug keeps the memory")
    func flapKeepsTheMemory() throws {
        let desk = try desk()
        defer { desk.reset() }
        let core = try docked(desk)
        for docked in [false, true, false, true] {
            desk.connect(core, docked: docked)
            core.handle(
                .displaysChanged(
                    docked ? [desk.builtIn, desk.lg] : [desk.builtIn]
                )
            )
        }
        core.settleMonitorChange()
        #expect(shown(core, desk) == ["Code", "Browse"])
    }

    /// A first visit is filed by number until its stamp is confirmed,
    /// and an unplug renumbers.
    @Test("a Desktop stamped since is remembered by its stamp")
    func lateStampIsRead() throws {
        let desk = try desk()
        defer { desk.reset() }
        let core = try docked(desk)
        let key = try #require(
            core.desktopMemory.topology.desktopSnapshot().mainCurrentKey
        )
        let pinned = core.desktopMemory.topology.pinnedSpaces
        core.desktopMemory.topology.pinnedSpaces = pinned?.map {
            authoritySpace($0.id, display: $0.displayUUID, current: true)
        }
        core.handleDesktopChange()
        #expect(core.desktopMemory.shownDesktops.isEmpty)
        try desk.go(core, to: "Comms")
        desk.unplug(core)
        #expect(core.desktopMemory.virtualSpaces[key] == SpaceID("Code"))
        try desk.replug(core)
        #expect(shown(core, desk) == ["Code", "Browse"])
    }

    /// Management can stop and start on one core.
    @Test("a new session starts without the last one's screens")
    func seedStartsClean() throws {
        let desk = try desk()
        defer { desk.reset() }
        let core = try docked(desk)
        #expect(core.desktopMemory.settledSpaces != nil)
        #expect(core.desktopMemory.connectedScreens != nil)
        core.desktopMemory.returnedScreens = ReturnedScreens(
            uuids: ["UUID-LG"],
            shown: [:],
            wallAt: core.wallClock()
        )
        core.desktopMemory.seed(core.desktopMemory.topology.desktopSnapshot())
        #expect(core.desktopMemory.settledSpaces == nil)
        #expect(core.desktopMemory.connectedScreens == nil)
        #expect(core.desktopMemory.returnedScreens == nil)
    }
}
