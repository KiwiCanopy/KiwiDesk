import Foundation
import Testing

@testable import KiwiDeskCore

/// The temporary lineups' list (#4234), pure: which writer reaches
/// it, and that none stays empty.
@Suite("Temporary lineup store (#4234)")
struct LineupStoreTemporaryTests {
    private func lineup(_ name: String, _ spaces: [String]) -> Lineup {
        var cells: [ScreenSlotKey: SpaceID] = [:]
        for (index, space) in spaces.enumerated() {
            cells[ScreenSlotKey(count: 2, number: index + 1)!] =
                SpaceID(space)
        }
        return Lineup(name: name, count: 2, cells: cells)!
    }

    private func naming(_ number: Int) -> String {
        number < 2 ? "Temp" : "Temp \(number)"
    }

    private func store(_ temporary: [Lineup]) -> LineupStore {
        var store = LineupStore()
        store.stored = [lineup("Work", ["1", "5"])]
        store.define(lineup("Lua", ["2", "5"]))
        for lineup in temporary { store.addTemporary(lineup) }
        return store
    }

    @Test("it lists last and outlives a config load")
    func listsLastAndSurvives() {
        var store = store([lineup("Temp", ["5", "6"])])
        #expect(store.effective.map(\.name) == ["Work", "Lua", "Temp"])
        #expect(store.configured.map(\.name) == ["Work", "Lua"])
        store.resetSession()
        #expect(store.effective.map(\.name) == ["Work", "Temp"])
        #expect(store.isTemporary("Temp") && !store.isTemporary("Work"))
    }

    @Test("a dropped Space takes the marked cells alone")
    func dropsMarkedCells() {
        var store = store([lineup("Temp", ["5", "6"])])
        store.dropTemporaryCells(of: ["5"])
        #expect(store.temporary.map { Array($0.cells.values) } == [["6"]])
        #expect(store.stored.first?.cell(of: "5") != nil)
        #expect(store.defined.first?.cell(of: "5") != nil)
        store.dropTemporaryCells(of: ["6"])
        #expect(store.temporary.isEmpty, "gone with its last cell")
    }

    @Test("a held Space's new number reaches the marked cells alone")
    func rekeysMarkedCells() {
        var store = store([lineup("Temp", ["5", "6"])])
        store.rekeyTemporaryCells("5", to: "9")
        #expect(store.temporary.first?.cell(of: "9") != nil)
        #expect(store.temporary.first?.cell(of: "5") == nil)
        #expect(store.stored.first?.cell(of: "5") != nil)
    }

    @Test("a writer's rewrite reaches it, and an emptied one goes")
    func rewriteReaches() {
        var store = store([lineup("Temp", ["5", "6"])])
        store.rewrite { $0.removeSpace("5") }
        #expect(store.temporary.first?.cells.count == 1)
        #expect(store.stored.first?.cell(of: "5") == nil)
        store.rewrite { $0.removeSpace("6") }
        #expect(store.temporary.isEmpty)
    }

    @Test("a free name skips every list, a deleted one included")
    func freeName() {
        var store = LineupStore()
        #expect(store.freeTemporaryName(naming) == "Temp")
        store.stored = [lineup("Temp", ["1"])]
        store.delete("Temp")
        #expect(store.effective.isEmpty)
        #expect(store.freeTemporaryName(naming) == "Temp 2")
        store.addTemporary(lineup("Temp 2", ["5"]))
        store.define(lineup("Temp 3", ["1"]))
        #expect(store.freeTemporaryName(naming) == "Temp 4")
    }

    @Test("a stored lineup of its name renames the marked one")
    func storedNameWins() {
        var store = store([
            lineup("Temp", ["5"]), lineup("Temp 2", ["6"]),
        ])
        store.install(stored: [lineup("Temp", ["1"])], naming: naming)
        #expect(store.temporary.map(\.name) == ["Temp 3", "Temp 2"])
        #expect(store.temporary.first?.cell(of: "5") != nil)
        #expect(store.effective.named("Temp")?.cell(of: "1") != nil)
    }

    @Test("define_lineup of its name replaces it; a delete removes it")
    func defineAndDelete() {
        var store = store([lineup("Temp", ["5"])])
        store.define(lineup("Temp", ["1"]))
        #expect(store.temporary.isEmpty)
        #expect(store.effective.named("Temp")?.cell(of: "1") != nil)
        store.addTemporary(lineup("Temp 2", ["6"]))
        #expect(store.delete("Temp 2"))
        #expect(store.temporary.isEmpty && store.deleted.isEmpty)
    }
}
