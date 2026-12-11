import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// On replug, the Space the user is in stays shown and focused
/// (#3860), the mirror of `UnplugFocusTests`.
@Suite("Replug keeps the focused Space (#3860)", .serialized)
@MainActor
struct ReplugFocusTests {
    private func expectShown(
        _ core: KiwiCore,
        _ space: String,
        on display: Display,
        at location: SourceLocation = #_sourceLocation
    ) {
        #expect(
            core.state.workspaces.activeSpace(on: display.id)
                == SpaceID(space),
            sourceLocation: location
        )
    }

    /// `space` is active with its window focused.
    private func expectIn(
        _ core: KiwiCore,
        _ space: String,
        of desk: ReplugDesk,
        at location: SourceLocation = #_sourceLocation
    ) {
        #expect(
            core.state.workspaces.activeSpace == SpaceID(space),
            sourceLocation: location
        )
        #expect(
            core.focusedWindowID == desk.window(of: space),
            sourceLocation: location
        )
    }

    @Test(
        "a returning main screen shows the focused Space",
        arguments: [
            ReplugDesk.Topology.mainTakesDesktop, .mainOwnDesktop,
        ],
        ["Code", "Docs"]
    )
    func mainKeeps(topology: ReplugDesk.Topology, space: String) throws {
        for order in ReplugDesk.Order.allCases {
            let desk = ReplugDesk(topology: topology)
            defer { desk.reset() }
            let core = try desk.undocked(on: space)
            try desk.replug(core, order: order)
            expectIn(core, space, of: desk)
            expectShown(core, space, on: desk.lg)
            expectShown(core, "Comms", on: desk.builtIn)
        }
    }

    /// An unplug sends no Desktop change, so its Desktop reading is
    /// still filed when the screen returns.
    @Test(
        "a second replug keeps it too",
        arguments: ReplugDesk.Topology.allCases,
        ReplugDesk.Order.allCases
    )
    func secondReplug(
        topology: ReplugDesk.Topology,
        order: ReplugDesk.Order
    ) throws {
        var desk = ReplugDesk(topology: topology)
        if topology == .secondary { desk.pins["Docs"] = desk.lg.fingerprint }
        defer { desk.reset() }
        let core = try desk.undocked(on: "Code")
        try desk.replug(core, order: order)
        desk.unplug(core)
        try desk.go(core, to: "Docs")
        try desk.replug(core, order: order)
        expectIn(core, "Docs", of: desk)
        expectShown(core, "Docs", on: desk.lg)
    }

    @Test(
        "a returning second screen shows the focused Space pinned to it",
        arguments: ReplugDesk.Order.allCases
    )
    func secondaryKeeps(order: ReplugDesk.Order) throws {
        var desk = ReplugDesk(topology: .secondary)
        desk.pins = [
            "Browse": desk.lg.fingerprint, "Docs": desk.lg.fingerprint,
        ]
        defer { desk.reset() }
        let core = try desk.undocked(on: "Browse")
        try desk.replug(core, order: order)
        expectIn(core, "Browse", of: desk)
        expectShown(core, "Browse", on: desk.lg)
        expectShown(core, "Code", on: desk.builtIn)
    }

    @Test(
        "a focused Space that stays on its screen stays shown there",
        arguments: ReplugDesk.Topology.allCases,
        ReplugDesk.Order.allCases
    )
    func stayerStays(
        topology: ReplugDesk.Topology,
        order: ReplugDesk.Order
    ) throws {
        let desk = ReplugDesk(topology: topology)
        defer { desk.reset() }
        let core = try desk.undocked(on: "Comms")
        try desk.replug(core, order: order)
        expectIn(core, "Comms", of: desk)
        expectShown(core, "Comms", on: desk.builtIn)
    }

    @Test("a Space chosen while the change settles is the one kept")
    func laterChoiceWins() throws {
        let desk = ReplugDesk()
        defer { desk.reset() }
        let core = try desk.undocked(on: "Docs")
        try desk.replug(core) { try desk.go(core, to: "Browse") }
        expectIn(core, "Browse", of: desk)
        expectShown(core, "Browse", on: desk.lg)
    }

    /// The rule is the replug's alone: the next swipe to a new
    /// Desktop still takes a Space no other Desktop shows (#1230).
    @Test("a swipe after the replug still takes a free Space")
    func swipeIsUnchanged() throws {
        let desk = ReplugDesk()
        defer { desk.reset() }
        let core = try desk.undocked(on: "Code")
        try desk.replug(core)
        let spaces = try #require(NativeSpaces.spacesOverride)
        NativeSpaces.spacesOverride =
            spaces.map {
                authoritySpace(
                    $0.id,
                    display: $0.displayUUID,
                    current: $0.displayUUID == "UUID-B",
                    identity: $0.identity
                )
            } + [authoritySpace(161, display: "UUID-LG", current: true)]
        core.handleDesktopChange()
        #expect(core.state.workspaces.activeSpace == SpaceID("Docs"))
    }

    /// Undocked again, the LG's filed reading is gone and the
    /// built-in's is not, so a swipe there is a swipe.
    @Test("a swipe after an unplug still takes a free Space")
    func undockedSwipeIsUnchanged() throws {
        let desk = ReplugDesk()
        defer { desk.reset() }
        let core = try desk.undocked(on: "Code")
        try desk.replug(core)
        desk.unplug(core)
        let left = try #require(NativeSpaces.spacesOverride?.first)
        NativeSpaces.spacesOverride = [
            authoritySpace(
                left.id,
                display: "UUID-B",
                identity: left.identity
            ),
            authoritySpace(161, display: "UUID-B", current: true),
        ]
        core.handleDesktopChange()
        #expect(core.desktopMemory.returnedScreens == nil)
        #expect(core.state.workspaces.activeSpace == SpaceID("Docs"))
    }

    /// The binding decides the profile; its own Spaces are all there
    /// is to show where it lacks the focused one.
    @Test(
        "a bound profile without the Space loads and shows its own",
        arguments: ReplugDesk.Order.allCases
    )
    func boundProfileDecides(order: ReplugDesk.Order) throws {
        let desk = ReplugDesk(topology: .mainOwnDesktop)
        defer { desk.reset() }
        let core = try desk.undocked(on: "Docs")
        try core.profiles.write(
            Profile(
                name: "Dock",
                monitorSets: [MonitorSet(monitors: desk.both)],
                spaces: [SpaceID("A"), SpaceID("B")],
                spaceModes: [SpaceID("A"): .bsp, SpaceID("B"): .bsp],
                settings: TilingSettings()
            )
        )
        desk.connect(docked: true)
        let key = try #require(NativeSpaces.desktopSnapshot().mainCurrentKey)
        let number = try #require(
            NativeSpaces.desktopSnapshot().authority
        )
        desk.connect(docked: false)
        core.desktopBindings[key] = DesktopBinding(
            profiles: ["Dock"],
            desktop: number
        )
        try desk.replug(core, order: order)
        #expect(core.profiles.currentName == "Dock")
        let shown = try #require(
            core.state.workspaces.activeSpace(on: desk.lg.id)
        )
        #expect(["A", "B"].contains(shown.raw))
        // Held with its window, so the user stays in it.
        #expect(core.state.heldSpaces[SpaceID("Docs")] != nil)
        #expect(core.state.workspaces.activeSpace == SpaceID("Docs"))
    }

    /// No Desktop notification at all: the settle files what the
    /// screens show, so the swipe after it is judged as one.
    @Test("a swipe after a silent replug is a swipe")
    func silentReplugThenSwipe() throws {
        let desk = ReplugDesk(topology: .secondary)
        defer { desk.reset() }
        let core = try desk.undocked(on: "Code")
        desk.connect(docked: true)
        core.handle(.displaysChanged([desk.builtIn, desk.lg]))
        core.settleMonitorChange()
        let other = try #require(
            NativeSpaces.spacesOverride?.first { $0.displayUUID == "UUID-LG" }
        )
        let main = try #require(NativeSpaces.desktopSnapshot().mainCurrentKey)
        NativeSpaces.spacesOverride = [
            authoritySpace(
                50,
                display: "UUID-B",
                identity: NativeSpaces.spacesOverride?.first?.identity
            ),
            authoritySpace(161, display: "UUID-B", current: true),
            other,
        ]
        core.handleDesktopChange()
        #expect(core.desktopMemory.virtualSpaces[main] == SpaceID("Code"))
        #expect(core.state.workspaces.activeSpace != SpaceID("Code"))
    }

    /// The dock and the lid: the one screen goes as the other comes.
    @Test(
        "a swap of the only screen keeps the Space",
        arguments: [false, true]
    )
    func sameCountSwap(desktopFirst: Bool) throws {
        let desk = ReplugDesk()
        defer { desk.reset() }
        let core = try desk.undocked(on: "Browse")
        desk.connect(docked: true)
        NativeSpaces.spacesOverride = NativeSpaces.spacesOverride?
            .filter { $0.displayUUID == "UUID-LG" }
        if desktopFirst { core.handleDesktopChange() }
        core.handle(.displaysChanged([desk.lg]))
        #expect(core.desktopMemory.returnedScreens == nil)
        core.handleDesktopChange()
        #expect(core.state.workspaces.activeSpace == SpaceID("Browse"))
    }

    /// The LG brings a Desktop of its own and becomes main, so the main
    /// screen's Desktop changes with nobody leaving the old one.
    @Test("a replug files no departure")
    func replugIsNoDeparture() throws {
        let desk = ReplugDesk(topology: .mainOwnDesktop)
        defer { desk.reset() }
        let core = try desk.undocked(on: "Code")
        let left = try #require(core.lastDesktop)
        core.desktopMemory.virtualSpaces[left] = SpaceID("Comms")
        try desk.replug(core)
        #expect(core.lastDesktop != left)
        #expect(core.desktopMemory.virtualSpaces[left] == SpaceID("Comms"))
    }

    /// The choice takes time; a swipe landing in it is judged by its
    /// own notification.
    @Test("a swipe during the profile choice stays a switch")
    func swipeDuringTheChoice() throws {
        let desk = ReplugDesk(topology: .secondary)
        defer { desk.reset() }
        let core = try desk.undocked(on: "Code")
        desk.connect(docked: true)
        let before = NativeSpaces.desktopSnapshot()
        core.settlingReturns {
            NativeSpaces.spacesOverride = [
                authoritySpace(50, display: "UUID-B"),
                authoritySpace(161, display: "UUID-B", current: true),
            ]
        }
        #expect(core.desktopMemory.settledSpaces == before.currentSpaces)
        #expect(!core.desktopsRearranged(in: NativeSpaces.desktopSnapshot()))
    }

    /// The switch handler's own apply supersedes the settle an unplug
    /// owes; the handler's reading stays the one filed (#888).
    @Test("superseding without a returned screen files nothing")
    func supersedeAloneFilesNothing() throws {
        let desk = ReplugDesk()
        defer { desk.reset() }
        let core = try desk.undocked(on: "Code")
        desk.connect(docked: true)
        core.handle(.displaysChanged([desk.builtIn, desk.lg]))
        core.settleMonitorChange()
        desk.connect(docked: false)
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(core.monitorSettlePending)
        let filed = core.desktopMemory.settledSpaces
        core.supersedeMonitorSettle()
        #expect(core.desktopMemory.settledSpaces == filed)
    }

    /// A screen named and never reported stops counting.
    @Test("a return no report answers ends")
    func unansweredReturnEnds() throws {
        let desk = ReplugDesk()
        defer { desk.reset() }
        let core = try desk.undocked(on: "Code")
        desk.connect(docked: true)
        let reading = NativeSpaces.desktopSnapshot()
        core.noteReturning(in: reading)
        #expect(core.desktopsRearranged(in: reading))
        core.desktopMemory.returnedScreens?.at =
            .now - KiwiCore.returnBound - .seconds(1)
        #expect(!core.desktopsRearranged(in: reading))
    }
}
