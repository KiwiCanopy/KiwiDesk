import AppKit
import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// KiwiHub's ⌘↩ and ⌘-click, the GUI's half (#3704): a window row, an
/// Applications row and a strip tile open a new window of their app,
/// All with nothing selected is a dead chord, a refusal stays in the
/// panel, and the footer's "⌘↩ New window" lights beside the digits
/// and sheds before Next app. Main-actor spend: one model per test.
@Suite("KiwiHub ⌘↩ New window (#3704)")
@MainActor
struct JumpNewWindowModelTests {
    private func model(
        _ snapshot: JumpSnapshot = JumpStripTests.snapshot
    ) -> JumpModel {
        let model = JumpModel(
            snapshot: snapshot,
            candidates: JumpAppRowTests.candidates,
            icons: [:],
            rowCap: 9,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        return model
    }

    @Test("a window row, an app row and a tile name their app")
    func targets() throws {
        let model = model()
        var opened: [JumpNewWindowTarget] = []
        model.onNewWindow = { opened.append($0) }
        let first = try #require(model.list.selected?.entry.pid)
        model.handle(.newWindow, repeated: false)
        model.query = "safari"
        model.handle(.newWindow, repeated: false)
        model.query = ""
        model.clickRow(0, pick: .newWindow)
        #expect(
            opened == [
                .process(first), .app("a.safari"), .process(first),
            ]
        )
    }

    @Test("the strip's tile opens with no row; All with none is dead")
    func tileAndAll() {
        // Claude's tile holds only the current window: no row.
        let model = model(JumpStripShownTests.snapshot())
        var opened: [JumpNewWindowTarget] = []
        var dead = 0
        model.onNewWindow = { opened.append($0) }
        model.onDeadKey = { dead += 1 }
        model.clickTile(1)
        #expect(model.list.selection == nil)
        #expect(model.opensNewWindow)
        model.handle(.newWindow, repeated: false)
        #expect(opened == [.process(90)])
        // Tile 2 is Notes, pid 20.
        model.newWindow(tile: 2)
        #expect(opened.last == .process(20))
        // All, nothing typed and nothing listed: no app to open.
        let empty = self.model(
            JumpSnapshot(entries: [], here: "1", hereIcon: nil)
        )
        empty.onDeadKey = { dead += 1 }
        #expect(!empty.opensNewWindow)
        empty.handle(.newWindow, repeated: false)
        #expect(dead == 1)
    }

    @Test("a refused ⌘↩ stays in the panel and says why")
    func refusal() {
        LocalizationManager.shared.select("en")
        let model = model()
        var opened: [JumpNewWindowTarget] = []
        var refused: [String] = []
        model.onNewWindow = { opened.append($0) }
        model.onRefuse = { refused.append($0) }
        model.newWindowRefusal = { _ in .notFound }
        model.handle(.newWindow, repeated: false)
        #expect(opened.isEmpty)
        #expect(refused.count == 1)
        #expect(model.revealedRow == 0)
        #expect(model.appRefusal == .notFound)
        // A later Move here refusal shows its own reason, not ⌘↩'s.
        model.moveRefusal = { _ in .fullScreen }
        model.pick(0, .moveHere)
        #expect(model.appRefusal == nil)
    }

    /// The row names ⌘↩ where the chord table reads the held keys
    /// as ⌘↩ and its app can open one (#3769 3b).
    @Test("⌘ alone names New window on the acted row")
    func rowNamesNewWindow() throws {
        LocalizationManager.shared.select("en")
        let model = model()
        let own = ProcessInfo.processInfo.processIdentifier
        model.noteModifiers(.command)
        #expect(model.namesNewWindow(nil))
        #expect(model.namesNewWindow(own + 1))
        #expect(!model.namesNewWindow(own))
        for held in [
            NSEvent.ModifierFlags([.control, .command]),
            [.shift, .command], [.option, .command], [],
        ] {
            model.noteModifiers(held)
            #expect(!model.namesNewWindow(nil), "\(held)")
        }
        // A ⌘ held over from the opener names nothing (#3168).
        model.latchOpener(.command)
        #expect(!model.namesNewWindow(nil))
        #expect(JumpAppText.rowNewWindow == "↩ New window")
        // Both rows draw it on the acted row only.
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Jump")
        func squash(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            )
            .split(whereSeparator: \.isWhitespace).joined()
        }
        #expect(
            try squash("JumpRowView.swift").contains(
                "}elseifnamesNewWindow{Text(JumpAppText.rowNewWindow)"
            )
        )
        let list = try squash("JumpPanelView+List.swift")
        #expect(
            list.contains(
                "namesNewWindow:index==acted&&model.namesNewWindow(nil)"
            )
        )
        #expect(
            list.contains(
                "namesNewWindow:index==acted"
                    + "&&model.namesNewWindow(entry.pid)"
            )
        )
        #expect(
            try squash("JumpAppRowView.swift").contains(
                "namesNewWindow?JumpAppText.rowNewWindow"
            )
        )
    }

    @Test("a refused ⌘↩ draws its reason on the window row")
    func rowDrawsTheReason() {
        func row(revealed: Bool, shift: Bool = false) -> JumpRowView {
            JumpRowView(
                match: JumpSearch.matches(
                    JumpStripTests.snapshot.entries,
                    query: ""
                )[0],
                icon: nil,
                isSelected: true,
                ownsShift: true,
                number: 1,
                commandHeld: true,
                shiftHeld: shift,
                wayHere: nil,
                refusal: JumpRowRefusal(newWindow: "Not found"),
                revealed: revealed,
                onActivate: { _ in },
                pickModifiers: { [] }
            )
        }
        #expect(row(revealed: true).shownRefusal == "Not found")
        #expect(row(revealed: false).shownRefusal == nil)
        // ⇧ speaks for Move here instead.
        #expect(row(revealed: true, shift: true).shownRefusal == nil)
    }

    private func footer(
        _ held: NSEvent.ModifierFlags,
        opens: Bool = true
    ) -> JumpFooter {
        JumpFooter(
            scope: .windows,
            modifiers: held,
            opensNewWindow: opens,
            stripSteps: true,
            lastAppCombo: KeyCombo.parse("option+tab")
        )
    }

    @Test("the hint rests, lights under ⌘ and sheds before Next app")
    func footerHint() throws {
        LocalizationManager.shared.select("en")
        let resting = footer([])
        let index = WindowsHint.newWindow.rawValue
        #expect(resting.hints[index] == "⌘↩ New window")
        #expect(!resting.lit.contains(index))
        let held = footer(.command)
        #expect(held.lit.contains(index))
        #expect(held.lit.contains(WindowsHint.digits.rawValue))
        #expect(!footer(.command, opens: false).lit.contains(index))
        #expect(!footer([.command, .shift]).lit.contains(index))
        let slots = resting.windowsSlots(held: [])
        // The collapse counts by the hint's place.
        #expect(slots[index].role == .newWindow)
        let kept = JumpFooter.kept(slots, shown: slots.count - 1)
        #expect(!kept.contains(index))
        let opener = try #require(
            slots.firstIndex { $0.role == .opener }
        )
        #expect(kept.contains(opener))
        #expect(
            JumpFooter.collapseOrder.joined().contains(WindowsHint.newWindow)
        )
    }

    /// Every row and every app tile offers the VoiceOver action, and
    /// each Windows view reads ⌘ through the one chord table.
    @Test("rows and tiles offer Open New Window")
    func actionsAreWired() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Jump")
        func squash(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let row = try squash("JumpRowView.swift")
        #expect(
            row.contains(
                "name:JumpAppText.newWindowAction,"
                    + "offered:JumpAppText.opensNewWindow(entry.pid)"
                    + "){run(.newWindow)}"
            )
        )
        let app = try squash("JumpAppRowView.swift")
        #expect(
            app.contains(
                "accessibilityAction(named:"
                    + "Text(JumpAppText.newWindowAction))"
                    + "{onActivate(.newWindow)}"
            )
        )
        #expect(app.contains("ifletpick=JumpPick.of(pickModifiers())"))
        let strip = try squash("JumpStripView.swift")
        #expect(
            strip.contains(
                "onNewWindow:index==0?nil:{model.newWindow(tile:index)}"
            )
        )
        #expect(
            strip.contains(
                ".modifier(TileNewWindowAction(run:onNewWindow))"
            )
        )
        let list = try squash("JumpPanelView+List.swift")
        #expect(
            list.contains(
                "refusal.newWindow=model.appRefusal.map(JumpAppText.refused)"
            )
        )
        #expect(list.contains("refusal:refusal(index,entry),"))
        let footer = try squash("JumpPanelView+Footer.swift")
        #expect(footer.contains("opensNewWindow:model.opensNewWindow"))
        // ⌘↩ is a pick the opener's stale modifiers leave alone.
        #expect(JumpKey.newWindow.picks)
        let controller = try squash("JumpPanelController+Apps.swift")
        #expect(
            controller.contains(
                "model.onNewWindow={[weakself]inself?.requestNewWindow($0)}"
            )
        )
        #expect(
            controller.contains(
                "model.newWindowRefusal={[weakself]in"
                    + "self?.core.newWindowRefusal($0)}"
            )
        )
        #expect(
            controller.contains("core.openNewWindow(target,on:hubArea)")
        )
    }
}
