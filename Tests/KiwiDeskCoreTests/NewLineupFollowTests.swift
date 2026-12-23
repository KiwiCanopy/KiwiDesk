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

    /// 6 joins 5 on the built-in, so its cell is dead.
    @Test("a cell whose Space shares an area is not stored")
    func keepsLiveCellsAlone() throws {
        let core = try core()
        core.spacePins["6"] = desk.builtIn.fingerprint
        core.resolveSpaceDisplays()
        try #require(core.liveSlot(of: "6") == slot(1))
        let name = try #require(core.addLineupToProfile("Temp"))
        let file = try core.profiles.read(name: "desk")
        #expect(file.lineups?.named(name)?.cells == [slot(1): "5"])
        #expect(file.orderedSpaces.contains("6"), "its Space is kept")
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
        #expect(cells(b).map { Array($0.values) } == [["6"]])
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
