import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Windows picked up by key or ⌘-click (#4528).
@Suite("Windows picked up in the Space overview (#4528)")
@MainActor
struct SpaceOverviewCarryTests {
    private func rig(
        _ change: (inout [[SpaceOverviewRig.Space]]) -> Void = { _ in }
    ) -> SpaceOverviewRig {
        var desk: [[SpaceOverviewRig.Space]] = [
            [
                .init(id: "1", windows: [1, 2, 3], isShown: true),
                .init(id: "2", windows: [4, 5]),
                .init(id: "3", windows: []),
            ]
        ]
        change(&desk)
        let rig = SpaceOverviewRig(desk)
        rig.hasEdges = true
        rig.open()
        rig.rest()
        return rig
    }

    private func select(_ rig: SpaceOverviewRig, _ id: UInt32) throws {
        let (column, index) = try #require(
            rig.model.place(of: WindowID(id))
        )
        rig.model.select(WindowID(id), in: index, of: column)
    }

    /// Picks `ids` up, then selects `target`.
    private func carry(
        _ rig: SpaceOverviewRig,
        _ ids: [UInt32],
        to target: UInt32
    ) throws {
        for id in ids {
            try select(rig, id)
            rig.model.press(.pickUp)
        }
        #expect(rig.model.carry.ids.map(\.raw) == ids)
        try select(rig, target)
    }

    private func wait(_ rig: SpaceOverviewRig, _ seconds: Double) {
        for _ in 0..<Int((seconds * 100).rounded()) {
            _ = rig.model.step(0.01)
        }
    }

    private func line(_ rig: SpaceOverviewRig) -> [String] {
        SpaceOverviewLine.parts(rig.model).compactMap {
            if case .text(let words) = $0 { words } else { nil }
        }
    }

    // MARK: keys

    @Test(
        "the keys that act on what is picked up",
        arguments: [
            (NSEvent.ModifierFlags.command, SpaceOverviewKey.pickUp),
            (.control, .dropFollow), (.option, .swap),
            (NSEvent.ModifierFlags(), .jump),
            (.shift, .dead),
        ]
    )
    func keys(_ flags: NSEvent.ModifierFlags, _ key: SpaceOverviewKey) {
        #expect(
            SpaceOverviewKey.of(keyCode: 36, fresh: flags, searching: false)
                == key
        )
    }

    @Test("⌘↩ picks up and puts back")
    func toggles() throws {
        LocalizationManager.shared.select("en")
        let rig = rig()
        try select(rig, 2)
        rig.model.press(.pickUp)
        #expect(rig.model.carry.ids == [WindowID(2)])
        #expect(rig.spoken.last?.contains("picked up") == true)
        rig.model.press(.pickUp)
        #expect(!rig.model.carry.isActive)
        #expect(rig.picks.isEmpty)
    }

    @Test("↩ drops them in pick order, behind the selected window")
    func drops() throws {
        let rig = rig()
        try carry(rig, [3, 1], to: 4)
        rig.model.press(.jump)
        #expect(rig.drops.map(\.ids) == [[3, 1]])
        #expect(rig.drops.first?.slot == .init(WindowID(4), .after))
        #expect(rig.desk[0][1].windows == [4, 3, 1, 5])
        #expect(!rig.model.carry.isActive)
        #expect(rig.selected == 3)
        #expect(rig.picks.isEmpty)
    }

    @Test("⌃↩ drops them and goes there")
    func follows() throws {
        let rig = rig()
        try carry(rig, [1], to: 4)
        rig.model.press(.dropFollow)
        #expect(rig.desk[0][1].windows == [4, 1, 5])
        #expect(rig.picks.map(\.selection.window) == [WindowID(1)])
        #expect(rig.picks.map(\.selection.space) == ["2"])
    }

    @Test("an empty Space takes them")
    func emptySpace() throws {
        let rig = rig()
        try carry(rig, [1], to: 4)
        rig.model.land(on: 2, in: rig.model.columns[0])
        wait(rig, 1)
        let space = rig.model.columns[0].spaces[2]
        #expect(space.makesRoom)
        let words = SpaceOverviewText.name(of: space, in: rig.model)
        #expect(words.contains(DesktopsText.empty))
        rig.model.press(.jump)
        #expect(rig.desk[0][2].windows == [1])
        #expect(rig.drops.first?.slot == nil)
    }

    @Test("⌥↩ trades one, and no more than one")
    func swaps() throws {
        let rig = rig()
        try carry(rig, [1], to: 4)
        let said = rig.spoken.count
        rig.model.press(.swap)
        // Only where it landed, not the window the trade selected.
        #expect(rig.spoken.count == said + 1)
        #expect(rig.swaps.map(\.0) == [WindowID(1)])
        #expect(rig.swaps.map(\.1) == [WindowID(4)])
        #expect(!rig.model.carry.isActive)
        try carry(rig, [1, 2], to: 4)
        rig.model.press(.swap)
        #expect(rig.swaps.count == 1)
        #expect(rig.model.carry.ids.count == 2)
    }

    @Test("⌃↩ and ⌥↩ do nothing with nothing picked up")
    func idleKeys() {
        let rig = rig()
        rig.model.press(.dropFollow)
        rig.model.press(.swap)
        #expect(rig.deadKeys == 2)
        #expect(rig.picks.isEmpty)
        #expect(rig.swaps.isEmpty)
    }

    @Test("Esc clears the search, then puts back, then closes")
    func escape() throws {
        let rig = rig()
        try carry(rig, [1], to: 4)
        rig.model.search("Window 5")
        rig.model.press(.escape)
        #expect(rig.model.query.isEmpty)
        #expect(rig.model.carry.isActive)
        rig.model.press(.escape)
        #expect(!rig.model.carry.isActive)
        #expect(rig.closes == 0)
        rig.model.press(.escape)
        #expect(rig.closes == 1)
        #expect(rig.drops.isEmpty)
    }

    @Test("picking up ends a standing search, typing then finds a target")
    func searches() throws {
        let rig = rig()
        rig.model.search("Window 3")
        rig.model.press(.pickUp)
        #expect(rig.model.query.isEmpty)
        #expect(rig.model.carry.ids == [WindowID(3)])
        rig.model.search("Window 5")
        rig.model.press(.jump)
        #expect(rig.desk[0][1].windows == [4, 5, 3])
        #expect(rig.model.query.isEmpty)
        // No match is no target, not even the Space selected before.
        try carry(rig, [1], to: 4)
        rig.model.search("nowhere")
        rig.model.press(.jump)
        #expect(rig.drops.count == 1)
        #expect(rig.model.carry.isActive)
    }

    @Test("a full-screen window says why it cannot be picked up")
    func fullScreen() throws {
        let rig = rig { $0[0][0].fullScreen = [8] }
        try select(rig, 8)
        rig.model.press(.pickUp)
        #expect(!rig.model.carry.isActive)
        #expect(rig.model.refusal != nil)
    }

    @Test("a refused drop keeps them and says why")
    func refused() throws {
        let rig = rig()
        try carry(rig, [1], to: 4)
        rig.refusal = .sticky
        rig.model.press(.jump)
        #expect(rig.drops.isEmpty)
        #expect(rig.model.carry.isActive)
        #expect(
            rig.model.refusal == DesktopsText.moveRefusal(.sticky)
        )
    }

    // MARK: the room

    @Test("they stay until a target was selected 0.4 s, then stand there")
    func room() throws {
        let rig = rig()
        try carry(rig, [1], to: 4)
        let space = rig.model.columns[0].spaces[1]
        let home = rig.model.columns[0].spaces[0]
        wait(rig, 0.35)
        #expect(rig.previews == 0)
        #expect(!rig.model.isAway(WindowID(1), from: home))
        wait(rig, 0.1)
        #expect(rig.previews == 1)
        #expect(space.windows.map(\.id.raw) == [4, 1, 5])
        #expect(rig.model.isPlaced(WindowID(1), in: space))
        #expect(rig.model.isAway(WindowID(1), from: home))
        #expect(rig.drops.isEmpty)
        // A read leaves them there; the next step puts them back.
        rig.model.reload()
        #expect(space.windows.map(\.id.raw) == [4, 1, 5])
        try select(rig, 5)
        #expect(!space.makesRoom)
        #expect(!rig.model.isAway(WindowID(1), from: home))
        wait(rig, 0.35)
        #expect(!space.makesRoom)
    }

    @Test("dropped from its gap, a window is drawn without a break")
    func dropsFromGap() throws {
        let rig = rig()
        try carry(rig, [1], to: 4)
        wait(rig, 1)
        let space = rig.model.columns[0].spaces[1]
        let drawn = space.drawn
        rig.model.press(.jump)
        #expect(!space.makesRoom)
        #expect(space.drawn == drawn)
    }

    // MARK: the mouse

    @Test("a drag takes all of them, or only the one that is not")
    func drags() throws {
        let rig = rig()
        try carry(rig, [1, 2], to: 4)
        let other = try #require(rig.middle(of: 3))
        #expect(rig.model.pickUp(WindowID(3), at: other))
        #expect(rig.model.lift?.ids == [WindowID(3)])
        rig.model.press(.escape)
        #expect(rig.model.carry.ids.count == 2)
        let one = try #require(rig.middle(of: 1))
        #expect(rig.model.pickUp(WindowID(1), at: one))
        #expect(rig.model.lift?.ids == [WindowID(1), WindowID(2)])
        // The part of Space 2 the screen shows.
        let five = try #require(rig.middle(of: 5))
        rig.model.drag(to: CGPoint(x: five.x, y: 700))
        rig.model.drop()
        #expect(rig.drops.map(\.ids) == [[1, 2]])
        #expect(!rig.model.carry.isActive)
    }

    @Test("a plain click drops them, and jumps to nothing")
    func clicks() throws {
        let rig = rig()
        try carry(rig, [1], to: 2)
        rig.model.click("2", WindowID(5), of: rig.model.columns[0])
        #expect(rig.desk[0][1].windows == [4, 5, 1])
        #expect(rig.picks.isEmpty)
    }

    // MARK: what it says

    @Test("the line names the keys that work here, and no other")
    func words() throws {
        let rig = rig()
        #expect(line(rig).contains(DesktopsText.pickUp))
        try carry(rig, [1], to: 4)
        let one = DesktopsText.moving(1)
        #expect(
            line(rig).filter { $0 != "·" } == [
                one, DesktopsText.drop, SpaceOverviewText.swap,
                DesktopsText.dropFollow, DesktopsText.pickUp,
                DesktopsText.cancel,
            ]
        )
        try select(rig, 1)
        #expect(
            line(rig).filter { $0 != "·" }
                == [one, DesktopsText.putBack, DesktopsText.cancel]
        )
        rig.model.search("nowhere")
        #expect(
            line(rig).filter { $0 != "·" }
                == [one, SpaceOverviewText.clearSearch]
        )
    }

    @Test("two or more wear their turn, one alone none")
    func numbers() throws {
        let rig = rig()
        try carry(rig, [3], to: 4)
        #expect(rig.model.pickNumber(of: WindowID(3)) == nil)
        try select(rig, 1)
        rig.model.press(.pickUp)
        #expect(rig.model.pickNumber(of: WindowID(3)) == 1)
        #expect(rig.model.pickNumber(of: WindowID(1)) == 2)
        #expect(rig.model.pickNumber(of: WindowID(2)) == nil)
    }

    @Test("dashes stand on a window picked up in place, not on one away")
    func dashes() throws {
        let rig = rig()
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[0],
            art: SpaceOverviewArt(mode: .panels),
            look: SpaceBarLook(),
            ringHex: "#4A9816",
            showsLine: true
        )
        try carry(rig, [1], to: 4)
        view.draw()
        let layer = try #require(view.windowLayers[WindowID(1)])
        #expect(!layer.pick.box.isHidden)
        #expect(
            view.windowLayers[WindowID(2)]?.pick.box.isHidden == true
        )
        wait(rig, 1)
        view.draw()
        #expect(
            view.windowLayers[WindowID(1)]?.pick.box.isHidden == true
        )
        #expect(view.slots[WindowID(1)] != nil)
    }
}
