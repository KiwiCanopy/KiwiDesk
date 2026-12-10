import Foundation
import Testing

@testable import KiwiDeskCore

private func slot(_ number: Int, _ area: Int = 0, count: Int = 2)
    -> ScreenSlotKey
{
    ScreenSlotKey(count: count, number: number, areaID: area)!
}

private func lineup(
    _ name: String,
    _ cells: [ScreenSlotKey: SpaceID],
    focus: ScreenSlotKey? = nil
) -> Lineup {
    Lineup(name: name, count: 2, cells: cells, focus: focus)!
}

/// The lineup card's writers (#3821 ruling 8): each keeps one cell
/// per Space and a focus on a cell or none.
@Suite("Lineup cell and focus writers (#3821)")
struct LineupCellWriterTests {
    @Test("a Space put in a second cell leaves the first")
    func spaceMoves() {
        var work = lineup(
            "Work",
            [slot(1): "1", slot(2): "2"],
            focus: slot(1)
        )
        let moved = work.setCell(slot(2, 1), to: "1")
        #expect(moved)
        #expect(work.cells == [slot(2, 1): "1", slot(2): "2"])
        // The focus never passes to another cell (ruling 23).
        #expect(work.focus == nil)
        #expect(isStorable(work))
    }

    @Test("a cell given another Space keeps the focus on it")
    func replacedCellKeepsFocus() {
        var work = lineup("Work", [slot(1): "1"], focus: slot(1))
        work.setCell(slot(1), to: "3")
        #expect(work.cells == [slot(1): "3"])
        #expect(work.focus == slot(1))
        // The same pick again changes nothing.
        let before = work
        work.setCell(slot(1), to: "3")
        #expect(work == before)
    }

    @Test("an emptied cell takes its focus with it")
    func emptiedCellDropsFocus() {
        var work = lineup(
            "Work",
            [slot(1): "1", slot(2): "2"],
            focus: slot(2)
        )
        work.setCell(slot(2), to: nil)
        #expect(work.cells == [slot(1): "1"])
        #expect(work.focus == nil)
        #expect(isStorable(work))
    }

    @Test("a slot at another screen count is refused")
    func otherCountRefused() {
        var work = lineup("Work", [slot(1): "1"])
        let before = work
        let taken = work.setCell(slot(1, count: 1), to: "2")
        #expect(!taken)
        #expect(work == before)
    }

    @Test("the focus takes a cell or none")
    func focusTakesACell() {
        var work = lineup("Work", [slot(1): "1"])
        let stray = work.setFocus(slot(2))
        #expect(!stray)
        #expect(work.focus == nil)
        let cell = work.setFocus(slot(1))
        #expect(cell)
        #expect(work.focus == slot(1))
        work.setFocus(nil)
        #expect(work.focus == nil)
    }

    private func isStorable(_ lineup: Lineup) -> Bool {
        Lineup.problem(
            name: lineup.name,
            count: lineup.count,
            cells: lineup.cells,
            focus: lineup.focus
        ) == nil
    }
}

/// The rename door (#3821 ruling 4): the name, and every shortcut
/// and gesture showing the lineup.
@Suite("Lineup rename door (#3821)")
struct LineupRenameTests {
    private func row(_ combo: String, _ name: String) -> KeyBinding {
        KeyBinding(
            combo: combo,
            lua: LineupLuaArg.focus(name),
            kind: .navigation,
            label: LineupLuaArg.label(name)
        )
    }

    private func config(_ rows: [KeyBinding]) -> GuiConfig {
        var config = GuiConfig()
        config.lineups = [
            lineup("Work", [slot(1): "1"]), lineup("Mail", [slot(2): "2"]),
        ]
        config.layers = [KeyLayer(name: "default", bindings: rows)]
        return config
    }

    @Test("a rename carries its shortcut rows, labels included")
    func carriesRows() {
        var own = row("cmd+2", "Work")
        own.label = "My label"
        var config = config([row("cmd+1", "Work"), own, row("cmd+3", "Mail")])
        let renamed = config.renameLineup(from: "Work", to: "Say \"hi\"")
        #expect(renamed)
        #expect(config.lineups.map(\.name) == ["Say \"hi\"", "Mail"])
        let rows = config.layers[0].bindings
        #expect(
            rows.map { LineupLuaArg.target(of: $0.lua) }
                == ["Say \"hi\"", "Say \"hi\"", "Mail"]
        )
        #expect(
            rows.map(\.label)
                == [
                    LineupLuaArg.label("Say \"hi\""), "My label",
                    LineupLuaArg.label("Mail"),
                ]
        )
    }

    @Test("a rename reaches a key sequence's end key")
    func carriesSequences() {
        let step = row("w", "Work")
        var config = config([
            .sequence(combo: "cmd+k", label: "Leader", steps: [step])
        ])
        config.renameLineup(from: "Work", to: "Play")
        let keys = config.layers[0].sequences.flatMap(\.endKeys)
        #expect(
            keys.map(\.binding.lua) == [LineupLuaArg.focus("Play")]
        )
    }

    @Test("a deleted namesake's stale row gives way")
    func staleRowGivesWay() {
        var config = config([row("cmd+1", "Work"), row("cmd+9", "Play")])
        config.renameLineup(from: "Work", to: "Play")
        #expect(config.layers[0].bindings.map(\.combo) == ["cmd+1"])
        // With no row of its own to replace it, it stays.
        config.renameLineup(from: "Mail", to: "Work")
        config.layers[0].bindings = [row("cmd+9", "Gone")]
        config.renameLineup(from: "Work", to: "Gone")
        #expect(config.layers[0].bindings.map(\.combo) == ["cmd+9"])
    }

    @Test("a rename reaches the gestures, a direction's arm included")
    func carriesGestures() {
        let show = LuaAction(
            lua: LineupLuaArg.focus("Work"),
            kind: .navigation
        )
        let tap = GestureKey(.tap3)
        let swipe = GestureKey(.swipe3, [.control, .option])
        var config = config([])
        config.gesture = LayerGestures(
            defaultLayer: GestureMap([
                tap: .bound(.run(show)),
                swipe: .bound(.split([.up: show])),
            ])
        )
        config.renameLineup(from: "Work", to: "Play")
        let map = config.gesture[KeyLayer.defaultName]
        let play = LuaAction(
            lua: LineupLuaArg.focus("Play"),
            kind: .navigation
        )
        #expect(map[tap] == .bound(.run(play)))
        #expect(map[swipe] == .bound(.split([.up: play])))
    }

    @Test("an empty, taken or unknown name changes nothing")
    func refusals() {
        var config = config([row("cmd+1", "Work")])
        let before = config
        for (from, to) in [("Work", ""), ("Work", "Mail"), ("Gone", "New")] {
            let renamed = config.renameLineup(from: from, to: to)
            #expect(!renamed)
            #expect(config == before)
        }
    }
}

/// What a Save commits: the draft's edits over the live lineups as
/// they are now, and what it reads both sides against (#3821).
@Suite("Lineup draft rebase (#3821)")
struct LineupRebaseTests {
    private let work = lineup("Work", [slot(1): "1", slot(2): "2"])
    private let mail = lineup("Mail", [slot(2): "3"])

    @Test("an untouched lineup takes live's copy, or goes with it")
    func untouchedFollowsLive() {
        var live = work
        live.removeSpace("2")
        let base = [work, mail]
        #expect(base.rebased(from: base, onto: [live]) == [live])
    }

    @Test("an edited, added or deleted lineup stays the draft's")
    func editsStand() {
        var edited = work
        edited.setCell(slot(2), to: "5")
        let added = lineup("Play", [slot(1): "4"])
        let declared = lineup("Elsewhere", [slot(1): "6"])
        let list = [edited, added].rebased(
            from: [work, mail],
            onto: [work, mail, declared]
        )
        #expect(list == [edited, added, declared])
        // Added on both sides under one name: the draft's, once.
        let both = [added].rebased(
            from: [],
            onto: [lineup("Play", [slot(2): "9"])]
        )
        #expect(both == [added])
    }

    /// The draft's edit stands beside what live changed in the parts
    /// it left alone: here a merge moved another cell and the focus.
    @Test("an edited lineup takes live's other parts")
    func editsRebasePartByPart() {
        let base = lineup(
            "Work",
            [slot(1): "1", slot(2, 2): "2"],
            focus: slot(2, 2)
        )
        var live = base
        live.apply(ScreenAreaRemap(vanished: slot(2, 2), survivor: slot(2)))
        var iconed = base
        iconed.icon = "star"
        var wanted = live
        wanted.icon = "star"
        #expect([iconed].rebased(from: [base], onto: [live]) == [wanted])

        // An icon the draft left alone is live's.
        live.icon = "moon"
        var edited = base
        edited.setCell(slot(1), to: "5")
        let relit = [edited].rebased(from: [base], onto: [live])
        #expect(relit.map(\.icon) == ["moon"])

        // A Space the draft moved keeps its one cell.
        var moved = base
        moved.setCell(slot(1), to: "2")
        let list = [moved].rebased(from: [base], onto: [live])
        #expect(list.map(\.cells) == [[slot(1): "2"]])
        #expect(list[0].focus == nil)
    }

    @Test("a renamed lineup rebases on its stored name")
    func renamedRebases() {
        var play = work
        play.name = "Play"
        var live = work
        live.removeSpace("2")
        let names = RenameLog(["Work": "Play"])
        let list = [play].rebased(from: [work], onto: [live], renamed: names)
        #expect(list.map(\.name) == ["Play"])
        #expect(list[0].cells == live.cells)
        // A new lineup under the name it left is the draft's own.
        let taken = lineup("Work", [slot(1): "7"])
        #expect(
            [play, taken].rebased(
                from: [work],
                onto: [work],
                renamed: names
            ) == [play, taken]
        )
    }

    @Test("carrying follows renames, a swap, deletions and merges")
    func carryingFollowsTheLog() {
        var base = GuiConfig()
        base.spaces = ["1", "2", "3"]
        var draft = base
        draft.spaces = ["2", "1"]
        let held = lineup("Work", [slot(1): "1", slot(2): "2"])
        let other = lineup("Mail", [slot(1): "3", slot(2, 2): "live"])
        let merge = ScreenAreaRemap(vanished: slot(2, 2), survivor: slot(2))
        let carried = base.carrying(
            [held, other],
            onto: draft,
            renamed: RenameLog(["1": "2", "2": "1"]),
            merged: [merge]
        )
        #expect(carried[0].cells == [slot(1): "2", slot(2): "1"])
        // Space 3 is deleted; one only live holds is not.
        #expect(carried[1].cells == [slot(2): "live"])
    }
}
