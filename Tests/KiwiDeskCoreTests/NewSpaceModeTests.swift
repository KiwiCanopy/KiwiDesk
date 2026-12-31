import Foundation
import Testing

@testable import KiwiDeskCore

/// `set_new_space_mode` (#4530), door by door on `HeldSpaceDesk`: a
/// Space a command makes starts in that layout, and one that exists
/// or says its own keeps it.
@Suite("New Space layout (#4530)", .serialized)
@MainActor
struct NewSpaceModeTests {
    private let desk = HeldSpaceDesk()
    private let made = SpaceID(8)

    private func docked(_ mode: String? = "grid") throws -> KiwiCore {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        if let mode {
            let set = core.execute(
                "set_new_space_mode",
                args: [.string(mode)]
            )
            try #require(set.isSuccess)
        }
        return core
    }

    private func layout(_ core: KiwiCore, _ id: SpaceID) -> LayoutMode? {
        core.state.workspaces[id]?.mode
    }

    nonisolated static let doors: [(String, [JSONValue])] = [
        ("focus_space", [.string("8")]),
        ("create_space", [.string("8")]),
        ("create_space", [.string("8"), .string("session")]),
        ("move_to_space", [.string("8")]),
        ("move_to_space_and_follow", [.string("8")]),
        ("move_space_to_display", [.string("8"), .number(1)]),
        ("pin_space_to_display", [.string("8"), .number(1)]),
    ]

    @Test("a command naming a new Space makes it so", arguments: doors)
    func door(command: String, args: [JSONValue]) throws {
        let core = try docked()
        #expect(core.execute(command, args: args).isSuccess)
        #expect(layout(core, made) == .grid)
        // Control: unset, the same call makes it BSP.
        let plain = try docked(nil)
        #expect(plain.execute(command, args: args).isSuccess)
        #expect(layout(plain, made) == .bsp)
    }

    @Test("so do new_space and the bar's New Space")
    func minted() throws {
        let core = try docked()
        #expect(core.execute("new_space").isSuccess)
        #expect(layout(core, "T1") == .grid)
        let beside = try #require(core.makeSpace(beside: SpaceID(1)))
        #expect(layout(core, beside) == .grid)
    }

    @Test("a layout the command names wins")
    func namedLayoutWins() throws {
        let core = try docked()
        core.execute("create_space", args: [.string("8"), .string("bsp")])
        #expect(layout(core, made) == .bsp)
        core.execute("set_mode", args: [.string("9"), .string("stack")])
        #expect(layout(core, "9") == .stack)
    }

    @Test("a Space that exists keeps its layout")
    func existingKeeps() throws {
        let core = try docked()
        for command in ["focus_space", "create_space", "move_to_space"] {
            core.execute(command, args: [.string("4")])
            #expect(layout(core, "4") == .bsp, "\(command)")
        }
    }

    /// Or `init.lua`'s Spaces would start in one layout at a launch
    /// and in another at a reload.
    @Test("a config load makes its Spaces BSP")
    func loadStaysPlain() throws {
        let core = try docked()
        core.configLoading = true
        core.execute("create_space", args: [.string("8")])
        core.configLoading = false
        #expect(layout(core, made) == .bsp)
    }

    /// A filing nobody asked for, such as an app rule's.
    @Test("a filing that is no act makes it BSP")
    func plainFiling() throws {
        let core = try docked()
        core.fileMembership(WindowID(13), into: made, from: SpaceID(1))
        #expect(layout(core, made) == .bsp)
    }

    @Test("a word that is no layout is refused, and changes nothing")
    func refusal() throws {
        let core = try docked()
        for args in [[], [JSONValue.string("tabs")], [.bool(true)]] {
            #expect(!core.execute("set_new_space_mode", args: args).isSuccess)
        }
        #expect(core.appWide.newSpaceMode == .grid)
    }

    @Test("gui.json stores it, and a file without it reads BSP")
    func stored() throws {
        var settings = AppWideSettings()
        settings.newSpaceMode = .monocle
        let path = ["space", "new_mode"]
        #expect(
            KeepPointer.value(at: path, in: settings.groupsJSON)
                == .string("monocle")
        )
        let absent = try #require(settings.patched([path: nil]))
        #expect(absent.newSpaceMode == .bsp)
    }
}
