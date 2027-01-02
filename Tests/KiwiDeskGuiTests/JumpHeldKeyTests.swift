import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A key held down (#4343): a move goes on, and a pick acts on its
/// fresh press alone. The overview is
/// `DesktopsLineupStripTests.overview`, screen 1 KiwiHub's.
/// Main-actor spend: one model per test.
@Suite("KiwiHub held keys (#4343)")
@MainActor
struct JumpHeldKeyTests {
    private final class Log { var acts: [DesktopsAction] = [] }

    private func overviewModel(_ log: Log) -> JumpModel {
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: 6
        )
        let overview = DesktopsLineupStripTests.overview(
            DesktopsLineupStripTests.lineups(current: "Work")
        )
        model.desktopsDoors.load = { overview }
        model.desktopsDoors.act = { [weak model] action in
            log.acts.append(action)
            if case .drop(_, let target, _) = action {
                model?.reloadDesktops(selecting: target)
            }
        }
        model.setScope(.spaces)
        return model
    }

    private func pickUp(_ model: JumpModel) {
        model.desktops?.state.select(
            window: WindowID(5),
            in: DesktopsPlace(screen: 1, line: 0)
        )
        model.handle(.pickUp, repeated: false)
    }

    @Test("↩ held from a drop does not go to the Space it dropped on")
    func heldDrop() {
        let log = Log()
        let model = overviewModel(log)
        pickUp(model)
        model.desktops?.state.select(DesktopsPlace(screen: 1, line: 2))
        model.handle(.pick(moveHere: false), repeated: false)
        model.handle(.pick(moveHere: false), repeated: true)
        let target = DesktopsTarget(space: "3", lastFocused: nil)
        #expect(log.acts == [.drop([WindowID(5)], target, follow: false)])
    }

    @Test("⌘↩ held keeps the window it picked up")
    func heldPickUp() {
        let model = overviewModel(Log())
        pickUp(model)
        model.handle(.pickUp, repeated: true)
        #expect(model.desktops?.state.carried == [WindowID(5)])
        model.handle(.pickUp, repeated: false)
        #expect(model.desktops?.state.isCarrying == false)
    }

    @Test("the steps, the sides and Esc go on while held")
    func movesGoOn() {
        let model = overviewModel(Log())
        func line() -> Int? { model.desktops?.state.place?.line }
        model.handle(.step(1), repeated: true)
        #expect(line() == 1)
        model.handle(.page(1), repeated: true)
        #expect(line() == 3)
        model.handle(.side(-1), repeated: true)
        #expect(model.desktops?.state.place?.screen == 0)
        model.handle(.stepLineup(1), repeated: true)
        #expect(model.desktops?.state.strip?.lineup == "Mail")
        model.handle(.stepLineup(1), repeated: true)
        #expect(model.desktops?.state.strip?.lineup == "Play")
        model.query = "App"
        model.handle(.escape, repeated: true)
        #expect(model.query.isEmpty)
        let before = model.scope
        model.handle(.stepScope(forward: true), repeated: true)
        #expect(model.scope != before)
    }

    @Test("⌘→ steps the clipboard's date chip while held")
    func spanGoesOn() async {
        let rig = ClipboardSideRig([ClipboardSideRig.item("a")])
        await rig.open()
        let before = rig.side?.filters.span
        await rig.press(.span(1), repeated: true)
        #expect(rig.side?.filters.span != before)
    }

    @Test("⌥→ steps the clipboard's file type while held, to its end")
    func fileTypeGoesOn() async {
        let rig = ClipboardSideRig([ClipboardSideRig.item("a")])
        await rig.open()
        #expect(JumpKey.clipboard(.fileType(1)).repeats)
        for _ in 0..<9 { await rig.press(.fileType(1), repeated: true) }
        #expect(rig.side?.filters.fileType == .other)
        await rig.press(.fileType(1))
        #expect(rig.side?.filters.fileType == nil)
        #expect(rig.side?.filters.kinds == [.files])
    }
}
