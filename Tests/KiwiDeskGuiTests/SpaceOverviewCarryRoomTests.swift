import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// While a Space makes room for what is picked up, a window is drawn
/// in two Spaces and is in one (#4528).
@Suite("The room for windows picked up by key (#4528)")
@MainActor
struct SpaceOverviewCarryRoomTests {
    /// Window `id` picked up, `target` selected until the room opened.
    private func rig(
        _ id: UInt32 = 1,
        beside target: UInt32 = 4,
        still: Bool = true
    ) throws -> SpaceOverviewRig {
        let rig = SpaceOverviewRig(
            [
                [
                    .init(id: "1", windows: [1, 2, 3], isShown: true),
                    .init(id: "2", windows: [4, 5]),
                ]
            ],
            still: still
        )
        rig.hasEdges = true
        rig.open()
        rig.rest()
        rig.model.togglePick(WindowID(id))
        let (column, index) = try #require(
            rig.model.place(of: WindowID(target))
        )
        rig.model.select(WindowID(target), in: index, of: column)
        wait(rig, 0.5)
        #expect(column.spaces[index].makesRoom)
        return rig
    }

    private func wait(_ rig: SpaceOverviewRig, _ seconds: Double) {
        for _ in 0..<Int((seconds * 100).rounded()) {
            _ = rig.model.step(0.01)
        }
    }

    private func target(_ rig: SpaceOverviewRig) -> SpaceOverviewSpace {
        rig.model.columns[0].spaces[1]
    }

    @Test("an arrow steps past the window in the gap")
    func steps() throws {
        let rig = try rig()
        rig.model.press(.step(.right))
        #expect(rig.selected == 5)
        #expect(rig.space == "2")
        #expect(!target(rig).makesRoom)
    }

    @Test("a click on the window in its gap drops it there")
    func clicksGap() throws {
        let rig = try rig()
        rig.model.click("2", WindowID(1), of: rig.model.columns[0])
        #expect(rig.desk[0][1].windows == [4, 1, 5])
        #expect(rig.deadKeys == 0)
        #expect(rig.picks.isEmpty)
        #expect(rig.selected == 1)
    }

    /// In motion: without it a window is drawn at its place at once,
    /// wherever it came from.
    @Test("a click on the selected target drops from the gap")
    func clicksTarget() throws {
        let rig = try rig(still: false)
        let gap = try #require(target(rig).drawn[WindowID(1)])
        rig.model.click("2", WindowID(4), of: rig.model.columns[0])
        #expect(rig.desk[0][1].windows == [4, 1, 5])
        let drawn = try #require(target(rig).drawn[WindowID(1)])
        #expect(abs(drawn.midX - gap.midX) < 1)
        #expect(abs(drawn.midY - gap.midY) < 1)
        #expect(rig.previews == 1)
    }

    /// Its home stands after the Space that makes room.
    @Test("put back from its gap, it is selected where it is from")
    func putsBack() throws {
        let rig = try rig(4, beside: 1)
        rig.model.togglePick(WindowID(4))
        #expect(!rig.model.carry.isActive)
        #expect(rig.selected == 4)
        #expect(rig.space == "2")
    }

    @Test("dragged out of its gap, it starts there")
    func dragsOut() throws {
        let rig = try rig()
        let gap = try #require(rig.model.placedRects()[WindowID(1)])
        let at = CGPoint(x: gap.rect.midX, y: gap.rect.midY)
        #expect(rig.model.pickUp(WindowID(1), at: at))
        #expect(rig.model.lift?.items.first?.start == gap.rect)
    }

    @Test("a search closes the room, with a match and with none")
    func searches() throws {
        let rig = try rig()
        rig.model.search("nowhere")
        #expect(!target(rig).makesRoom)
        #expect(rig.model.carryRoom == nil)
        #expect(rig.model.carry.isActive)
    }

    @Test("the pointer rings no window in a gap")
    func hovers() throws {
        let rig = try rig()
        rig.model.hover = WindowID(1)
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[0],
            art: SpaceOverviewArt(mode: .panels),
            look: SpaceBarLook(),
            ringHex: "#4A9816",
            showsLine: true
        )
        view.draw()
        #expect(view.hover.isHidden)
        rig.model.hover = WindowID(5)
        view.draw()
        #expect(!view.hover.isHidden)
    }

    @Test("a held ↩ drops and does not jump after")
    func repeats() throws {
        let rig = try rig()
        rig.model.press(.jump)
        rig.model.press(.jump, repeated: true)
        #expect(rig.drops.count == 1)
        #expect(rig.picks.isEmpty)
        rig.model.press(.pickUp)
        rig.model.press(.pickUp, repeated: true)
        #expect(rig.model.carry.isActive)
    }

    @Test("Core is asked once about a place, however often it is drawn")
    func asksOnce() throws {
        let rig = try rig()
        let asked = rig.asks
        for _ in 0..<5 { _ = SpaceOverviewLine.parts(rig.model) }
        #expect(rig.asks == asked)
        rig.model.reload()
        #expect(rig.asks == asked + 1)
    }

    @Test("its target closed, the next place waits again")
    func waitsAgain() throws {
        let rig = try rig()
        rig.desk[0][1].windows = [5]
        rig.model.reload()
        #expect(rig.selected == 5)
        #expect(!target(rig).makesRoom)
        wait(rig, 0.35)
        #expect(!target(rig).makesRoom)
        wait(rig, 0.1)
        #expect(target(rig).makesRoom)
    }

    @Test("a place refused before the read opens after it")
    func opensAfterRead() throws {
        let rig = try rig()
        rig.refusal = .sticky
        rig.model.reload()
        #expect(!target(rig).makesRoom)
        wait(rig, 1)
        rig.refusal = nil
        rig.model.reload()
        wait(rig, 0.5)
        #expect(target(rig).makesRoom)
    }

    @Test("a place that showed no room before the read shows it after")
    func showsAfterRead() throws {
        let rig = try rig()
        rig.desk[0][1].hidesArrivals = true
        rig.model.reload()
        wait(rig, 1)
        #expect(!target(rig).makesRoom)
        rig.desk[0][1].hidesArrivals = false
        rig.model.reload()
        #expect(target(rig).makesRoom)
    }

    @Test("picking the refused target up takes the reason away")
    func clearsReason() throws {
        let rig = try rig()
        rig.refusal = .sticky
        rig.model.press(.jump)
        #expect(rig.model.refusal != nil)
        rig.model.togglePick(WindowID(4))
        #expect(rig.model.carry.ids == [WindowID(1), WindowID(4)])
        #expect(rig.model.refusal == nil)
    }

    @Test("VoiceOver finds each window once, where it stands at rest")
    func readsOnce() throws {
        LocalizationManager.shared.select("en")
        let rig = try rig()
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[0],
            art: SpaceOverviewArt(mode: .panels),
            look: SpaceBarLook(),
            ringHex: "#4A9816",
            showsLine: true
        )
        func frames(_ id: UInt32) -> [CGRect] {
            (view.accessibilityChildren() ?? [])
                .compactMap { $0 as? SpaceOverviewElement }
                .filter {
                    $0.accessibilityLabel()?.contains("Window \(id)") == true
                }
                .map { $0.accessibilityFrameInParentSpace() }
        }
        let held = frames(1)
        let beside = frames(5)
        #expect(held.count == 1)
        #expect(beside.count == 1)
        rig.model.cancelCarry()
        wait(rig, 0.1)
        #expect(frames(1) == held)
        #expect(frames(5) == beside)
    }

    @Test("a swap says Core's reason")
    func swapReason() throws {
        let rig = try rig()
        rig.swapBlock = .otherDesktop(nil)
        rig.model.press(.swap)
        #expect(rig.swaps.isEmpty)
        #expect(
            rig.model.refusal == DesktopsText.moveRefusal(.onAnotherDesktop)
        )
    }
}
