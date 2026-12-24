import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A temporary lineup's cells and name while its Spaces change area,
/// join the profile or cross a restart (#4234).
@Suite("Temporary lineup follows its Spaces (#4234)", .serialized)
@MainActor
struct NewLineupFollowTests {
    private let desk = HeldSpaceDesk()

    /// `desk` docked with Temp up on 5 and 6, a window in each.
    private func core() throws -> KiwiCore {
        LocalizationManager.shared.select("en")
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.execute("focus_space", args: [.string("1")])
        #expect(core.execute("new_lineup").isSuccess)
        file([(30, "5"), (31, "6")], in: core)
        return core
    }

    private func file(_ windows: [(Int, String)], in core: KiwiCore) {
        for (window, space) in windows {
            core.state.windows.upsert(desk.window(window))
            core.state.workspaces.add(
                WindowID(UInt32(window)),
                to: SpaceID(space)
            )
        }
    }

    private func slot(_ number: Int) -> ScreenSlotKey {
        ScreenSlotKey(count: 2, number: number)!
    }

    private func cells(
        _ core: KiwiCore,
        _ name: String = "Temp"
    ) -> [ScreenSlotKey: SpaceID]? {
        core.lineups.temporary.named(name)?.cells
    }

    @Test("a renumber of the screens moves the cells along")
    func renumber() throws {
        let core = try core()
        #expect(cells(core) == [slot(1): "5", slot(2): "6"])
        core.profiles.setSessionScreenOrder(
            ScreenOrder([desk.dell.fingerprint, desk.builtIn.fingerprint]),
            for: core.profiles.currentName
        )
        core.retile()
        #expect(cells(core) == [slot(2): "5", slot(1): "6"])
        #expect(core.lineupReadings.first?.showable == true)
    }

    /// The merge's remap drops a cell where both areas hold one; a
    /// temporary lineup keeps its Space instead.
    @Test("an area merge drops no temporary cell")
    func mergeKeepsCells() throws {
        let core = makeTestCore()
        let left = try #require(ScreenSlotKey(count: 1, number: 1))
        let right = try #require(
            ScreenSlotKey(count: 1, number: 1, areaID: 1)
        )
        let halves = ScreenShares(areas: [
            ScreenArea(id: 0, x: 0, y: 0, w: 500, h: 1000),
            ScreenArea(id: 1, x: 500, y: 0, w: 500, h: 1000),
        ])
        let whole = ScreenShares(areas: [
            ScreenArea(id: 0, x: 0, y: 0, w: 1000, h: 1000)
        ])
        core.storeShares(halves, slot: left)
        for name in ["Temp", "Lua"] {
            let lineup = try #require(
                Lineup(name: name, count: 1, cells: [left: "5", right: "6"])
            )
            if name == "Lua" {
                core.lineups.define(lineup)
            } else {
                core.lineups.addTemporary(lineup)
            }
        }
        core.storeShares(whole, slot: left)
        #expect(core.lineups.defined.first?.cells.count == 1)
        #expect(Set(cells(core)?.values.map(\.raw) ?? []) == ["5", "6"])
    }

    /// 6 joins 5 on the built-in, so its cell is dead.
    @Test("a cell whose Space shares an area is not stored")
    func keepsLiveCellsAlone() throws {
        let core = try core()
        core.spacePins["6"] = desk.builtIn.fingerprint
        core.resolveSpaceDisplays()
        try #require(core.liveSlot(of: "6") == slot(1))
        let name = try core.addLineupToProfile("Temp").get()
        let file = try core.profiles.read(name: "desk")
        #expect(file.lineups?.named(name)?.cells == [slot(1): "5"])
        #expect(file.orderedSpaces.contains("6"), "its Space is kept")
    }

    /// A move by hand changes no pin (#3578), and a stored cell
    /// follows no Space.
    @Test("moved Spaces are stored where they are, and still show")
    func storesMovedPins() throws {
        let core = try core()
        for (space, screen) in [("5", desk.dell), ("6", desk.builtIn)] {
            let moved = core.execute(
                "move_space_to_display",
                args: [.string(space), .string(screen.name)]
            )
            try #require(moved.isSuccess)
        }
        #expect(cells(core) == [slot(2): "5", slot(1): "6"])
        let name = try core.addLineupToProfile("Temp").get()
        let file = try core.profiles.read(name: "desk")
        let pins = core.runtimePins(of: file)
        #expect(pins["5"] == desk.dell.fingerprint)
        #expect(pins["6"] == desk.builtIn.fingerprint)
        core.execute("load_profile", args: [.string("desk")])
        #expect(core.execute("focus_lineup", args: [.string(name)]).isSuccess)
        #expect(core.lineupReadings.first?.liveCells.count == 2)
    }

    @Test("a profile Space moved off its pin is left out")
    func leavesOutAMovedProfileSpace() throws {
        let core = try core()
        #expect(core.addSpaceToProfile("5"))
        core.execute(
            "move_space_to_display",
            args: [.string("5"), .string(desk.dell.name)]
        )
        core.execute(
            "move_space_to_display",
            args: [.string("6"), .string(desk.builtIn.name)]
        )
        let name = try core.addLineupToProfile("Temp").get()
        let file = try core.profiles.read(name: "desk")
        #expect(file.lineups?.named(name)?.cells == [slot(1): "6"])
    }

    private func move(_ core: KiwiCore, _ space: String, to screen: Display) {
        let moved = core.execute(
            "move_space_to_display",
            args: [.string(space), .string(screen.name)]
        )
        #expect(moved.isSuccess)
    }

    @Test("Spaces all moved off their pins say so and write nothing")
    func refusesMovedProfileSpaces() throws {
        let core = try core()
        #expect(core.addSpaceToProfile("5"))
        #expect(core.addSpaceToProfile("6"))
        move(core, "5", to: desk.dell)
        move(core, "6", to: desk.builtIn)
        let before = try core.profiles.read(name: "desk")
        #expect(core.addLineupToProfile("Temp") == .failure(.movedSpaces))
        #expect(try core.profiles.read(name: "desk") == before)
        #expect(core.lineups.temporary.map(\.name) == ["Temp"])
    }

    /// Both follow the main screen, so only the cell there can show.
    @Test("a profile Space with no pin is kept on the main screen alone")
    func unpinnedProfileSpace() throws {
        let core = try core()
        #expect(core.addSpaceToProfile("5"))
        #expect(core.addSpaceToProfile("6"))
        var file = try core.profiles.read(name: "desk")
        file.unpinAll("5")
        file.unpinAll("6")
        try core.profiles.write(file)
        let name = try core.addLineupToProfile("Temp").get()
        let kept = try core.profiles.read(name: "desk").lineups?.named(name)
        #expect(kept?.cells.count == 1)
        core.execute("load_profile", args: [.string("desk")])
        let reading = core.lineupReadings.first { $0.lineup.name == name }
        #expect(reading?.liveCells.count == 1)
    }

    /// The file the write lands on decides, loaded or not.
    @Test("a hand edit of the file is judged too")
    func judgesTheFile() throws {
        let core = try core()
        var file = try core.profiles.read(name: "desk")
        let own = try #require(
            Lineup(name: "1", count: 2, cells: [slot(1): "1"])
        )
        file.lineups = [own]
        try core.profiles.write(file)
        #expect(try core.addLineupToProfile("Temp").get() == "2")
        let written = try core.profiles.read(name: "desk").lineups
        #expect(written?.map(\.name) == ["1", "2"])

        let other = try self.core()
        var lost = try other.profiles.read(name: "desk")
        let live = [desk.builtIn.fingerprint, desk.dell.fingerprint]
        let released = lost.release(live)
        #expect(released)
        try other.profiles.write(lost)
        #expect(other.addLineupToProfile("Temp") == .failure(.otherScreens))
    }

    @Test("a failed write moves no pin and keeps the lineup temporary")
    func failedWriteKeepsPins() throws {
        let core = try core()
        move(core, "5", to: desk.dell)
        move(core, "6", to: desk.builtIn)
        let pins = core.spacePins
        let folder = try core.profiles.fileURL(name: "desk")
            .deletingLastPathComponent().path
        let files = FileManager.default
        try files.setAttributes(
            [.posixPermissions: 0o555],
            ofItemAtPath: folder
        )
        defer {
            try? files.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: folder
            )
        }
        #expect(core.addLineupToProfile("Temp") == .failure(.notWritten))
        #expect(core.spacePins == pins)
        #expect(core.lineups.temporary.map(\.name) == ["Temp"])
        #expect(core.lineups.stored.isEmpty)
    }

    @Test("the way back names the kept lineup")
    func keptNameOnTheLastSwitch() throws {
        let core = try core()
        core.execute(
            "focus_spaces",
            args: [.array([.string("1"), .string("3")])]
        )
        #expect(core.spaceHistory.lastSwitch.lineupBefore == "Temp")
        _ = try core.addLineupToProfile("Temp").get()
        #expect(core.spaceHistory.lastSwitch.lineupBefore == "1")
    }

    @Test("the trail and the event follow the kept name")
    func keptNameOnTheTrail() throws {
        let core = try core()
        var names: [JSONValue?] = []
        let token = core.bus.addSink { event, data in
            guard event == .lineupChange else { return }
            names.append(data.objectValue?["name"])
        }
        _ = try core.addLineupToProfile("Temp").get()
        #expect(names == [.string("1")])
        #expect(core.lineupHistory.current == "1")
        #expect(core.lineupHistory.lastShown == "1")
        core.bus.removeSink(token)
    }

    @Test("define_lineup of its name renames it, and the trail too")
    func defineRenames() throws {
        let core = try core()
        #expect(core.lineupHistory.current == "Temp")
        core.execute(
            "define_lineup",
            args: [.string("Temp"), .object(["2/1": .string("1")])]
        )
        #expect(cells(core, "Temp 2") == [slot(1): "5", slot(2): "6"])
        #expect(core.lineupHistory.current == "Temp 2")
        #expect(!core.lineupHistory.left.contains("Temp"))
    }

    private func boot(
        from a: KiwiCore,
        ahead: (KiwiCore) -> Void = { _ in }
    ) throws -> KiwiCore {
        let session = try JSONDecoder().decode(
            StateSnapshot.self,
            from: JSONEncoder().encode(a.sessionSnapshot())
        )
        let core = makeTestCore(configDirectory: a.configDirectory)
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        core.execute("load_profile", args: [.string("desk")])
        file([30, 31, 40, 41].map { ($0, "1") }, in: core)
        ahead(core)
        core.arrangeBootDesk(session: session)
        return core
    }

    @Test("a restart keeps the Spaces the profile took in")
    func restartKeepsAdded() throws {
        let a = try core()
        #expect(a.addSpaceToProfile("5"))
        #expect(cells(a)?.count == 2)
        let b = try boot(from: a)
        #expect(Set(cells(b)?.values.map(\.raw) ?? []) == ["5", "6"])
    }

    /// The number 5 is the profile's own by the time it boots.
    @Test("a restart drops a cell whose number was declared since")
    func restartDropsDeclaredSince() throws {
        let a = try core()
        let session = a.sessionSnapshot()
        #expect(a.addSpaceToProfile("5"))
        let b = makeTestCore(configDirectory: a.configDirectory)
        b.handle(.displaysChanged([desk.builtIn, desk.dell]))
        b.execute("load_profile", args: [.string("desk")])
        file([(30, "1"), (31, "1")], in: b)
        b.arrangeBootDesk(session: session)
        #expect(cells(b).map { Array($0.values) } == ["6"])
    }

    @Test("a restart keeps the name where it is free")
    func restartKeepsTheName() throws {
        let a = try core()
        #expect(a.execute("new_lineup").isSuccess)
        file([(40, "7"), (41, "8")], in: a)
        #expect(a.execute("delete_lineup", args: [.string("Temp")]).isSuccess)
        let b = try boot(from: a)
        #expect(b.lineups.temporary.map(\.name) == ["Temp 2"])
        let c = try boot(from: a) { core in
            let own = Lineup(
                name: "Temp 2",
                count: 2,
                cells: [ScreenSlotKey(count: 2, number: 1)!: "1"]
            )!
            core.lineups.define(own)
        }
        #expect(c.lineups.temporary.map(\.name) == ["Temp"])
    }

    @Test("a boot renumber reaches the recorded cells at once")
    func snapshotRename() throws {
        let session = try core().sessionSnapshot()
        let renamed = session.renamingSpaces(["5": "6", "6": "9"])
        #expect(
            renamed.temporaryLineups?.first?.cells
                == [slot(1): "6", slot(2): "9"]
        )
    }
}
