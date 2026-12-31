import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `new_lineup` (#4234) on `HeldSpaceDesk`'s two screens: the
/// built-in shows 1 and the DELL 3, profile `desk` declares 1–4, so
/// the new Spaces are T1 and T2.
@Suite("New lineup with new Spaces (#4234)", .serialized)
@MainActor
struct NewLineupTests {
    private let desk = HeldSpaceDesk()

    private func docked() throws -> KiwiCore {
        LocalizationManager.shared.select("en")
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.execute("focus_space", args: [.string("1")])
        #expect(shown(core) == ["1", "3"])
        return core
    }

    private func shown(_ core: KiwiCore) -> [String] {
        [desk.builtIn, desk.dell].map {
            core.state.workspaces.activeSpace(on: $0.id)?.raw ?? "-"
        }
    }

    private func file(_ window: Int, _ space: String, in core: KiwiCore) {
        core.state.windows.upsert(desk.window(window))
        core.state.workspaces.add(
            WindowID(UInt32(window)),
            to: SpaceID(space)
        )
    }

    /// The marked lineups as `name: spaces`.
    private func marked(_ core: KiwiCore) -> [String: Set<String>] {
        Dictionary(
            uniqueKeysWithValues: core.lineups.temporary.map {
                ($0.name, Set($0.cells.values.map(\.raw)))
            }
        )
    }

    @Test("it shows one new temporary Space on each area")
    func shows() throws {
        let core = try docked()
        let reply = core.execute("new_lineup")
        #expect(reply.isSuccess)
        #expect(shown(core) == ["T1", "T2"])
        #expect(core.state.workspaces.activeSpace == "T1", "focus stays")
        #expect(core.isTemporary("T1") && core.isTemporary("T2"))
        #expect(core.spacePins["T2"] == desk.dell.fingerprint)
        #expect(marked(core) == ["Temp": ["T1", "T2"]])
        #expect(core.lineupHistory.current == "Temp")
        #expect(
            reply.data
                == .object([
                    "name": .string("Temp"),
                    "cells": .object([
                        "2/1": .string("T1"), "2/2": .string("T2"),
                    ]),
                ])
        )
    }

    @Test("the focus stays on the other screen too")
    func focusStaysOnTheDell() throws {
        let core = try docked()
        core.execute("focus_space", args: [.string("3")])
        #expect(core.execute("new_lineup").isSuccess)
        let active = try #require(core.state.workspaces.activeSpace)
        #expect(core.state.workspaces.display(of: active) == desk.dell.id)
        #expect(core.isTemporary(active))
    }

    @Test("one space_change, then one lineup_change")
    func oneEventEach() throws {
        let core = try docked()
        var seen: [KiwiNotification] = []
        let token = core.bus.addSink { event, _ in
            if event == .spaceChange || event == .lineupChange {
                seen.append(event)
            }
        }
        core.execute("new_lineup")
        core.bus.removeSink(token)
        #expect(seen == [.spaceChange, .lineupChange])
    }

    @Test("an unused one goes once every area has left it")
    func unusedGoes() throws {
        let core = try docked()
        core.execute("new_lineup")
        core.execute("focus_space", args: [.string("1")])
        #expect(core.state.workspaces["T1"] == nil)
        #expect(marked(core) == ["Temp": ["T2"]])
        core.execute("focus_space", args: [.string("3")])
        #expect(core.state.workspaces["T2"] == nil)
        #expect(marked(core).isEmpty)
        #expect(core.lineups.effective.isEmpty)
    }

    @Test("a used one keeps its Spaces and shows again")
    func usedStays() throws {
        let core = try docked()
        core.execute("new_lineup")
        file(30, "T1", in: core)
        file(31, "T2", in: core)
        core.execute(
            "focus_spaces",
            args: [.array([.string("1"), .string("3")])]
        )
        #expect(shown(core) == ["1", "3"])
        #expect(marked(core) == ["Temp": ["T1", "T2"]])
        let back = core.execute("focus_lineup", args: [.string("Temp")])
        #expect(back.isSuccess)
        #expect(shown(core) == ["T1", "T2"])
        // A second one beside it.
        core.execute("new_lineup")
        #expect(
            marked(core) == ["Temp": ["T1", "T2"], "Temp 2": ["T3", "T4"]]
        )
        // Each behind the Space its area showed.
        #expect(
            core.state.workspaces.allSpaces.map(\.id.raw)
                == ["1", "T1", "T3", "2", "3", "T2", "T4", "4"]
        )
    }

    /// A Space freed by the retire is minted again: no cell of an
    /// older lineup may name it.
    @Test("a freed name revives no older cell")
    func freedName() throws {
        let core = try docked()
        core.execute("new_lineup")
        file(31, "T2", in: core)
        core.execute("focus_space", args: [.string("1")])
        #expect(marked(core) == ["Temp": ["T2"]])
        core.execute("create_space", args: [.string("T1")])
        #expect(marked(core) == ["Temp": ["T2"]])
    }

    @Test("delete_space and delete_lineup each take their part")
    func deletes() throws {
        let core = try docked()
        core.execute("new_lineup")
        core.execute("delete_space", args: [.string("T1")])
        #expect(marked(core) == ["Temp": ["T2"]])
        let gone = core.execute("delete_lineup", args: [.string("Temp")])
        #expect(gone.isSuccess)
        #expect(marked(core).isEmpty)
        #expect(core.isTemporary("T2"), "its Space lives on")
    }

    @Test("a config load, a Settings apply and a Save leave it alone")
    func survivesASave() throws {
        let core = try docked()
        core.execute("new_lineup")
        file(30, "T1", in: core)
        file(31, "T2", in: core)
        core.applyProfileScopedState(from: core.guiConfigSeed())
        #expect(marked(core) == ["Temp": ["T1", "T2"]])
        core.loadConfig()
        #expect(marked(core) == ["Temp": ["T1", "T2"]])
        #expect(core.capturedLineups == nil)
        #expect(core.guiConfigSeed().lineups.isEmpty)
    }

    @Test("get_state and the overview say it is temporary")
    func readings() throws {
        let core = try docked()
        core.execute("new_lineup")
        let reading = try #require(core.lineupReadings.first)
        #expect(reading.temporary)
        #expect(reading.json.objectValue?["temporary"] == .bool(true))
        #expect(
            core.desktopOverview(on: nil).lineups.first?.isTemporary == true
        )
        core.execute(
            "define_lineup",
            args: [.string("Lua"), .object(["2/1": .string("1")])]
        )
        #expect(core.lineupReadings.first?.temporary == false)
    }

    @Test("one area refuses, making no Space")
    func oneArea() throws {
        let core = try docked()
        core.handle(.displaysChanged([desk.builtIn]))
        let before = core.state.workspaces.allSpaces.map(\.id)
        #expect(core.newLineupRefusal == .oneArea)
        #expect(!core.execute("new_lineup").isSuccess)
        #expect(core.state.workspaces.allSpaces.map(\.id) == before)
        #expect(marked(core).isEmpty)
    }

    @Test("no arrangement, and a config load, refuse")
    func otherRefusals() throws {
        // Two areas, and no profile or Standard live.
        let split = try LineupDesk.make()
        #expect(split.core.liveHome == nil)
        #expect(split.core.newLineupRefusal == .noArrangement)
        #expect(!split.core.execute("new_lineup").isSuccess)
        let core = try docked()
        core.configLoading = true
        #expect(core.newLineupRefusal == .configLoading)
        core.configLoading = false
        #expect(core.newLineupRefusal == nil)
    }
}
