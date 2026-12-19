import CoreGraphics
import Foundation
import Testing
import os

@testable import KiwiDeskCore

/// `layout_change` comes from one settle after the pass, for every
/// door that changes a layout, never from the door itself (#3989).
@Suite("layout_change settles once per changed Space (#3989)", .serialized)
@MainActor
struct LayoutChangeSettleTests {
    private static let one = SpaceID("1")
    private static let two = SpaceID("2")

    /// A core with two Spaces on one screen under `first`, and a
    /// second profile `second` that puts Space 2 on monocle, and
    /// `third` that puts both there.
    private func makeCore() throws -> KiwiCore {
        let core = makeTestCore()
        try? core.guiConfigStore.save(GuiConfig())
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: frame,
                visibleFrame: frame
            )
        )
        let modes: [(String, LayoutMode, LayoutMode)] = [
            ("first", .stack, .bsp), ("second", .stack, .monocle),
            ("third", .monocle, .monocle),
        ]
        for (name, one, two) in modes {
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                    spaces: [Self.one, Self.two],
                    spaceModes: [Self.one: one, Self.two: two],
                    settings: TilingSettings()
                )
            )
        }
        _ = core.execute("load_profile", args: [.string("first")])
        return core
    }

    /// An `init.lua` whose verb retiles between the reload's mode
    /// reset and the profile's re-apply.
    private func writeRetilingConfig(_ core: KiwiCore) throws {
        try "KiwiDesk.set_gap_global(16)\n".write(
            to: core.configURL,
            atomically: true,
            encoding: .utf8
        )
    }

    /// The `(space_id, mode)` of each `layout_change` sent.
    private final class Sent {
        var changes: [(String, String)] = []
    }

    private func listen(_ core: KiwiCore) -> Sent {
        let sent = Sent()
        _ = core.bus.addSink { event, data in
            guard event == .layoutChange, case .object(let body) = data,
                case .string(let id)? = body["space_id"],
                case .string(let mode)? = body["mode"]
            else { return }
            sent.changes.append((id, mode))
        }
        return sent
    }

    @Test("a profile load sends one event for the Space it changes")
    func profileLoadSendsOne() throws {
        let core = try makeCore()
        let sent = listen(core)

        _ = core.execute("load_profile", args: [.string("second")])

        #expect(core.state.workspaces[Self.two]?.mode == .monocle)
        #expect(sent.changes.map(\.0) == ["2"])
        #expect(sent.changes.map(\.1) == ["monocle"])
    }

    @Test("a reload that changes nothing sends none")
    func unchangedReloadSendsNone() throws {
        let core = try makeCore()
        try writeRetilingConfig(core)
        let sent = listen(core)

        // The verb only queues this.
        core.loadConfig()

        // The reset put Space 1 on bsp and the profile put it back.
        #expect(core.state.workspaces[Self.one]?.mode == .stack)
        #expect(sent.changes.isEmpty)
    }

    @Test("a reload that brings another layout sends one")
    func changedReloadSendsOne() throws {
        let core = try makeCore()
        try writeRetilingConfig(core)
        var stored = try core.profiles.read(name: "first")
        stored.spaceModes[Self.two] = .monocle
        try core.profiles.save(stored)
        let sent = listen(core)

        core.loadConfig()

        #expect(core.state.workspaces[Self.two]?.mode == .monocle)
        #expect(sent.changes.map(\.0) == ["2"])
        #expect(sent.changes.map(\.1) == ["monocle"])
    }

    /// A new start hands its hooks to a fresh VM, which heard none.
    @Test("a new start announces the layouts again")
    func startAnnouncesAgain() throws {
        let core = try makeCore()
        let sent = listen(core)
        core.boot.admitsStart = { false }

        core.start()
        core.settleLayouts()

        #expect(sent.changes.map(\.0) == ["1"])
        #expect(sent.changes.map(\.1) == ["stack"])
    }

    @Test("set_mode sends one, and none for the mode a Space has")
    func setModeSendsOne() throws {
        let core = try makeCore()
        let sent = listen(core)

        _ = core.execute(
            "set_mode",
            args: [.string("2"), .string("grid")]
        )
        _ = core.execute(
            "set_mode",
            args: [.string("2"), .string("grid")]
        )

        #expect(sent.changes.map(\.0) == ["2"])
        #expect(sent.changes.map(\.1) == ["grid"])
    }

    @Test("undoing a layout change sends the one it puts back")
    func undoSendsOne() throws {
        let core = try makeCore()
        _ = core.execute("focus_space", args: [.string("2")])
        _ = core.execute("set_mode", args: [.string("grid")])
        let sent = listen(core)

        #expect(core.execute("undo_layout", args: []).isSuccess)

        #expect(sent.changes.map(\.0) == ["2"])
        #expect(sent.changes.map(\.1) == ["bsp"])
    }

    /// The adoption reloads, then puts the executed modes back.
    @Test("an adoption that keeps the layouts sends none")
    func adoptionSendsNone() throws {
        let core = try makeCore()
        core.profiles.resetAdoption()
        let sent = listen(core)

        _ = try core.adoptConfigIntoGui { _ in }

        #expect(core.state.workspaces[Self.one]?.mode == .stack)
        #expect(sent.changes.isEmpty)
    }

    /// A restore reloads with no profile adopted, then adopts one.
    @Test("a restore that brings the same layouts sends none")
    func restoreSendsNone() throws {
        let core = try makeCore()
        var config = GuiConfig()
        config.spaces = [Self.one, Self.two]
        let bundle = SetupBundle(
            writtenBy: "0.9.6",
            config: config,
            profiles: [try core.profiles.read(name: "first")],
            palettes: []
        )
        let sent = listen(core)

        _ = try core.restoreSetup(from: bundle) {
            try FileManager.default.removeItem(at: $0)
        }

        #expect(core.state.workspaces[Self.one]?.mode == .stack)
        #expect(sent.changes.isEmpty)
    }

    @Test("a namesake of a deleted Space sends its own layout")
    func namesakeSendsItsLayout() throws {
        let core = try makeCore()
        _ = core.execute("load_profile", args: [.string("second")])
        _ = core.execute("delete_space", args: [.string("2")])
        let sent = listen(core)

        _ = core.execute("create_space", args: [.string("2")])

        #expect(core.state.workspaces[Self.two]?.mode == .bsp)
        #expect(sent.changes.map(\.0) == ["2"])
        #expect(sent.changes.map(\.1) == ["bsp"])
    }

    /// The first event's hook changes the Space still to announce.
    @Test("a hook that changes a layout leaves no stale event last")
    func hookLeavesNoStaleEvent() throws {
        let core = try makeCore()
        _ = core.bus.addSink { event, data in
            guard event == .layoutChange, case .object(let body) = data,
                body["space_id"] == .string("1")
            else { return }
            _ = core.execute(
                "set_mode",
                args: [.string("2"), .string("grid")]
            )
        }
        let sent = listen(core)

        _ = core.execute("load_profile", args: [.string("third")])

        let second = sent.changes.filter { $0.0 == "2" }
        #expect(second.map(\.1) == ["grid"])
    }

    /// A boot writes modes in several passes: its config load, the
    /// screens' arrival, the restore.
    @Test("a boot sends one event for what its passes settle on")
    func bootSettlesOnce() throws {
        let core = try makeCore()
        let sent = listen(core)
        core.boot.interval = BootSignpost.signposter
            .beginInterval("boot")

        _ = core.execute("load_profile", args: [.string("second")])
        _ = core.execute(
            "set_mode",
            args: [.string("2"), .string("grid")]
        )
        #expect(sent.changes.isEmpty)

        // `stop()` closes it too, over a torn-down desk: no event.
        core.closeBootInterval()
        #expect(sent.changes.isEmpty)
        core.settleLayouts()

        #expect(sent.changes.map(\.0) == ["2"])
        #expect(sent.changes.map(\.1) == ["grid"])
    }
}
