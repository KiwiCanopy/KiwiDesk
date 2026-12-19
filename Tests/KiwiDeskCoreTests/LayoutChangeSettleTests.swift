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
    /// second profile `second` that puts Space 2 on monocle.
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
        for (name, mode) in [("first", LayoutMode.bsp), ("second", .monocle)] {
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                    spaces: [Self.one, Self.two],
                    spaceModes: [Self.one: .stack, Self.two: mode],
                    settings: TilingSettings()
                )
            )
        }
        _ = core.execute("load_profile", args: [.string("first")])
        return core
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
        let sent = listen(core)

        _ = core.execute("reload_config", args: [])

        // The reset put Space 1 on bsp and the profile put it back.
        #expect(core.state.workspaces[Self.one]?.mode == .stack)
        #expect(sent.changes.isEmpty)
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

        core.closeBootInterval()

        #expect(sent.changes.map(\.0) == ["2"])
        #expect(sent.changes.map(\.1) == ["grid"])
    }
}
