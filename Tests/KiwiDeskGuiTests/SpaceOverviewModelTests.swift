import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

@Suite("The Space overview's keys (#4528)")
@MainActor
struct SpaceOverviewModelTests {
    private func rig() -> SpaceOverviewRig {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1, 2]),
                .init(id: "2", windows: [3, 4], isShown: true),
                .init(id: "3", windows: []),
            ],
            [.init(id: "4", windows: [5], isShown: true)],
        ])
        rig.open()
        return rig
    }

    @Test("it opens on the shown Space's last window, centred")
    func opening() {
        let rig = rig()
        #expect(rig.space == "2")
        #expect(rig.selected == 3)
        #expect(rig.model.columns.map(\.middle) == [1, 0])
        #expect(rig.model.columns[0].offset.isResting)
    }

    @Test("arrows step the windows, then the Spaces, then the screens")
    func arrows() {
        let rig = rig()
        rig.model.press(.step(.right))
        #expect(rig.selected == 4)
        // A held key stops at the screen's last window.
        rig.model.press(.step(.right), repeated: true)
        #expect(rig.selected == 4)
        #expect(rig.deadKeys == 1)
        rig.model.press(.step(.right))
        #expect(rig.selected == 5)
        rig.model.press(.step(.left))
        #expect(rig.space == "2")
        rig.model.press(.step(.down))
        #expect(rig.space == "3")
        #expect(rig.selected == nil)
        #expect(rig.model.columns[0].middle == 2)
        rig.model.press(.step(.down))
        #expect(rig.deadKeys == 2)
    }

    @Test("an arrow past a +n brings the hidden windows in, in order")
    func pastTheMark() {
        let rig = SpaceOverviewRig([
            [.init(id: "1", windows: [1, 2], isShown: true, hidden: [3, 4])]
        ])
        rig.open()
        rig.model.press(.step(.right))
        #expect(rig.selected == 2)
        rig.model.press(.step(.right))
        #expect(rig.selected == 3)
        let space = rig.model.columns[0].spaces[0]
        #expect(space.window(WindowID(3))?.frame != nil)
        #expect(space.window(WindowID(2))?.place == .behind)
    }

    @Test("Monocle steps every window it lists")
    func monocle() {
        let rig = SpaceOverviewRig([
            [
                .init(
                    id: "1",
                    windows: [1],
                    isShown: true,
                    mode: .monocle,
                    hidden: [2, 3]
                )
            ]
        ])
        rig.open()
        #expect(rig.model.columns[0].spaces[0].stackedBehind == 2)
        rig.model.press(.step(.right))
        rig.model.press(.step(.right))
        #expect(rig.selected == 3)
        #expect(rig.model.columns[0].spaces[0].stackedBehind == 2)
    }

    @Test("Return goes to the window, Esc clears the search, then closes")
    func picking() {
        let rig = rig()
        rig.model.press(.jump)
        #expect(rig.picks.map(\.selection.window) == [WindowID(3)])
        #expect(rig.picks.map(\.lineup) == [nil])
        rig.model.search("window 5")
        #expect(rig.selected == 5)
        rig.model.press(.escape)
        #expect(rig.model.query.isEmpty)
        #expect(rig.closes == 0)
        rig.model.press(.escape)
        #expect(rig.closes == 1)
    }

    @Test("search finds windows on every screen, never a Space")
    func searching() {
        let rig = rig()
        rig.model.search("window")
        #expect(rig.model.matches.count == 5)
        #expect(rig.model.matchCount?.number == 1)
        #expect(rig.selected == 1)
        rig.model.press(.match(forward: false), repeated: true)
        #expect(rig.selected == 1)
        rig.model.press(.match(forward: false))
        #expect(rig.selected == 5)
        rig.model.search("window 4")
        #expect(rig.model.fades(WindowID(1)))
        #expect(!rig.model.fades(WindowID(4)))
        #expect(rig.model.matchCount == nil)
        rig.model.search("zzz")
        #expect(rig.model.matches.isEmpty)
        rig.model.press(.jump)
        #expect(rig.picks.isEmpty)
    }

    @Test("a lineup's keys carry KiwiHub's numbers")
    func lineups() {
        let rig = rig()
        rig.lineups = [
            .init(name: "A", spaces: ["1"]),
            .init(name: "Gone", spaces: ["2"], block: .noSpace),
            .init(name: "B", spaces: ["2"]),
            .init(name: "C", spaces: ["2", "4"]),
        ]
        rig.model.reload()
        #expect(rig.model.lineup == nil)
        rig.model.press(.jumpWithLineup)
        #expect(rig.deadKeys == 1)
        rig.moveLineups = ["2": "C"]
        rig.model.reload()
        #expect(rig.model.lineupChoices.map(\.number) == [2, 3])
        rig.model.press(.lineup(1))
        #expect(rig.deadKeys == 2)
        rig.model.press(.lineup(2))
        rig.model.press(.jumpWithLineup)
        #expect(rig.picks.map(\.lineup) == ["B", "C"])
    }

    @Test("held keys of the opener ask for no lineup until let go")
    func openerKeys() {
        let rig = rig()
        rig.moveLineups = ["2": "C"]
        rig.model.reload()
        rig.model.latchOpener([.control, .option, .command])
        #expect(!rig.model.showsLineups)
        rig.model.noteModifiers([.control])
        #expect(!rig.model.showsLineups)
        rig.model.noteModifiers([])
        rig.model.noteModifiers([.control, .command])
        #expect(rig.model.showsLineups)
    }

    @Test("what a key press means")
    func keys() {
        func key(
            _ code: UInt16,
            _ flags: NSEvent.ModifierFlags = [],
            types character: String? = nil,
            searching: Bool = false
        ) -> SpaceOverviewKey? {
            .of(
                keyCode: code,
                character: character,
                fresh: flags,
                searching: searching
            )
        }
        #expect(key(36) == .jump)
        #expect(key(76) == .jump)
        #expect(key(36, [.control, .command]) == .jumpWithLineup)
        #expect(key(36, .shift) == .dead)
        #expect(key(53) == .escape)
        #expect(key(123) == .step(.left))
        #expect(key(126, .numericPad) == .step(.up))
        #expect(key(123, .command) == nil)
        #expect(key(48) == .dead)
        #expect(key(48, .shift, searching: true) == .match(forward: false))
        // 1 is the first lineup.
        #expect(key(18, [.control, .command]) == .lineup(1))
        #expect(key(18) == nil)
        #expect(key(0) == nil)
    }

    @Test("a re-read keeps the middle and the selection where they were")
    func reloading() {
        let rig = rig()
        rig.model.press(.step(.right))
        rig.desk[0].insert(.init(id: "0", windows: [9]), at: 0)
        rig.model.reload()
        let column = rig.model.columns[0]
        #expect(column.spaces[column.middle].id == "2")
        #expect(rig.selected == 4)
        rig.desk[0][2].windows = [3]
        rig.model.reload()
        #expect(rig.selected == 3)
    }

    @Test("a match that goes hands the ring to another, or to none")
    func matchGoes() {
        let rig = rig()
        rig.model.search("Window")
        rig.model.press(.match(forward: true))
        let gone = rig.selected
        #expect(gone != nil)
        for index in rig.desk[0].indices {
            rig.desk[0][index].windows.removeAll { $0 == gone }
        }
        rig.model.reload()
        #expect(rig.selected == rig.model.matches.first?.raw)
        #expect(rig.selected != gone)
        for screen in rig.desk.indices {
            for index in rig.desk[screen].indices {
                rig.desk[screen][index].windows = []
            }
        }
        rig.model.reload()
        #expect(rig.selected == nil)
        rig.model.press(.jump)
        #expect(rig.picks.isEmpty)
        rig.desk[1][0].windows = [8]
        rig.model.reload()
        #expect(rig.selected == 8)
    }

    @Test("a match that goes to another Space takes the ring along")
    func matchMoves() {
        let rig = rig()
        rig.model.search("Window 4")
        #expect(rig.selected == 4)
        #expect(rig.space == "2")
        rig.desk[0][1].windows = [3]
        rig.desk[0][0].windows = [1, 2, 4]
        rig.model.reload()
        #expect(rig.selected == 4)
        #expect(rig.space == "1")
    }

    @Test("landing on a Space opens the plate its last window is behind")
    func plateOpens() throws {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1], isShown: true),
                .init(id: "2", windows: [2], plated: [2]),
            ]
        ])
        rig.open()
        let space = rig.model.columns[0].spaces[1]
        #expect(space.window(WindowID(2))?.isPlate == true)
        rig.model.press(.step(.down))
        #expect(rig.selected == 2)
        #expect(space.window(WindowID(2))?.isPlate == false)
    }

    @Test("the camera stays with its Space when one comes before it")
    func zoomedStays() {
        let rig = rig()
        let column = rig.model.columns[0]
        #expect(column.zoomed == 1)
        rig.desk[0].insert(.init(id: "0", windows: []), at: 0)
        rig.model.reload()
        #expect(column.zoomed == 2)
    }

    @Test("closed, it takes no click, no drag and no scroll")
    func overTakesNothing() {
        let rig = rig()
        let column = rig.model.columns[0]
        rig.model.end()
        rig.model.click("1", WindowID(1), of: column)
        #expect(rig.selected == 3)
        #expect(
            !rig.model.pickUp(WindowID(3), at: CGPoint(x: 100, y: 400))
        )
        rig.model.scroll(
            dx: 0,
            dy: -40,
            at: CGPoint(x: 500, y: 400),
            .wheel,
            time: 1
        )
        #expect(column.middle == 1)
    }
}
