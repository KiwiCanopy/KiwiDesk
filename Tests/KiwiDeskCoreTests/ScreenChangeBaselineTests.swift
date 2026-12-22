import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Which Desktops the next switch is judged against around a screen
/// change (#3860): the ones the display report and the settle filed,
/// never a profile apply's.
@Suite("Screen change baseline (#3860)", .serialized)
@MainActor
struct ScreenChangeBaselineTests {
    /// The LG is main on a Desktop of its own and shows `Code`; the
    /// built-in shows `Comms`.
    private func docked(_ desk: ReplugDesk) throws -> KiwiCore {
        let core = try desk.undocked(on: "Code")
        try desk.replug(core)
        try desk.go(core, to: "Code")
        #expect(core.state.workspaces.activeSpace(on: desk.lg.id) == "Code")
        return core
    }

    private func current(_ core: KiwiCore) throws -> DesktopKey {
        try #require(
            core.desktopMemory.topology.desktopSnapshot().mainCurrentKey
        )
    }

    /// The user swipes the built-in, alone, to another Desktop.
    private func swipe(_ core: KiwiCore) {
        let shown = core.desktopMemory.topology.pinnedSpaces?
            .first { $0.displayUUID == "UUID-B" }
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(
                shown?.id ?? 50,
                display: "UUID-B",
                identity: shown?.identity
            ),
            authoritySpace(161, display: "UUID-B", current: true),
        ]
    }

    /// macOS sends no Desktop change on an unplug, so the report says
    /// which Desktop the next swipe leaves.
    @Test(
        "a swipe ahead of an unplug's settle leaves the built-in's",
        arguments: [false, true]
    )
    func swipeAheadOfTheSettle(loadsProfile: Bool) throws {
        let desk = ReplugDesk(topology: .mainOwnDesktop)
        defer { desk.reset() }
        let core = try docked(desk)
        let lgDesktop = try current(core)
        desk.connect(core, docked: false)
        let builtIn = try current(core)
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(core.monitorSettlePending)
        #expect(core.desktopMemory.virtualSpaces[lgDesktop] == "Code")
        if loadsProfile {
            core.execute("load_profile", args: [.string("Desk")])
            #expect(!core.monitorSettlePending)
        }
        try desk.go(core, to: "Docs")
        swipe(core)
        core.handleDesktopChange()
        #expect(core.desktopMemory.virtualSpaces[lgDesktop] == "Code")
        #expect(core.desktopMemory.virtualSpaces[builtIn] == "Docs")
    }

    /// A hook runs inside the switch handler; its apply supersedes the
    /// settle and leaves the handler's reading filed (#888).
    @Test("a profile a hook loads mid-switch files no Desktops")
    func hookLoadFilesNothing() throws {
        let desk = ReplugDesk(topology: .mainOwnDesktop)
        defer { desk.reset() }
        let core = try docked(desk)
        desk.connect(core, docked: false)
        core.handle(.displaysChanged([desk.builtIn]))
        swipe(core)
        let arrived = try current(core)
        var loaded = false
        let sink = core.bus.addSink { event, _ in
            guard event == .spaceChange, !loaded else { return }
            loaded = true
            // macOS has moved on before the hook's apply runs.
            desk.connect(core, docked: false)
            core.execute("load_profile", args: [.string("Desk")])
        }
        defer { core.bus.removeSink(sink) }
        #expect(core.monitorSettlePending)
        core.handleDesktopChange()
        #expect(loaded)
        #expect(!core.monitorSettlePending)
        #expect(core.lastDesktop == arrived)
    }

    /// The choice takes time; a swipe landing in it keeps its own
    /// notification, on both paths that choose.
    @Test(
        "a swipe during the profile choice stays a switch",
        arguments: [false, true]
    )
    func swipeDuringTheChoice(sameCount: Bool) throws {
        let desk = ReplugDesk(topology: .mainOwnDesktop)
        defer { desk.reset() }
        let core =
            sameCount
            ? try desk.undocked(on: "Code") : try docked(desk)
        if sameCount {
            // The LG alone, for the built-in alone: a swap.
            desk.connect(core, docked: true)
            core.desktopMemory.topology.pinnedSpaces?
                .removeAll { $0.displayUUID != "UUID-LG" }
            core.handle(.displaysChanged([desk.lg]))
        }
        desk.connect(core, docked: false)
        let before = core.desktopMemory.topology.desktopSnapshot()
        let left = try current(core)
        core.onNewScreenSetup = { [unowned core] _, _ in swipe(core) }
        core.handle(.displaysChanged([desk.builtIn]))
        if !sameCount { core.settleMonitorChange() }
        #expect(core.desktopMemory.settledSpaces == before.currentSpaces)
        let space = try #require(core.state.workspaces.activeSpace)
        core.handleDesktopChange()
        #expect(core.desktopMemory.virtualSpaces[left] == space)
        #expect(core.state.workspaces.activeSpace != space)
    }

    /// macOS may move the Desktops after the report and send no
    /// notification until the settle is past: the settle files what
    /// it found, so that notification is no swipe.
    @Test("the settle refreshes a reading the report took too early")
    func settleRefreshesTheReport() throws {
        let desk = ReplugDesk()
        defer { desk.reset() }
        let core = try desk.undocked(on: "Code")
        desk.connect(core, docked: true)
        let arrived = core.desktopMemory.topology.pinnedSpaces
        // The LG is reported; its Desktops are not listed yet.
        core.desktopMemory.topology.pinnedSpaces = arrived?
            .filter { $0.displayUUID == "UUID-B" }
        core.handle(.displaysChanged([desk.builtIn, desk.lg]))
        core.desktopMemory.topology.pinnedSpaces = arrived
        core.settleMonitorChange()
        core.handleDesktopChange()
        #expect(core.state.workspaces.activeSpace == "Code")
        #expect(core.focusedWindowID == desk.window(of: "Code"))
    }

    /// The Desktop and its native Space move together, so a swipe
    /// ahead of the settle files a sticky window under the Desktop
    /// it really left (#1564).
    @Test("the report files the Desktop with its Space")
    func reportFilesTheCursorToo() throws {
        let desk = ReplugDesk(topology: .mainOwnDesktop)
        defer { desk.reset() }
        let core = try docked(desk)
        desk.connect(core, docked: false)
        let reading = core.desktopMemory.topology.desktopSnapshot()
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(core.lastDesktop == reading.mainCurrentKey)
        #expect(
            core.desktopMemory.lastDesktopSpace == reading.mainCurrentSpace
        )
    }
}
