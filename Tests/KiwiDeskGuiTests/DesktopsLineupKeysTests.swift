import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The strip of lineups through the panel's key door, the model and
/// the rendered side (#4229).
@Suite("Desktop overview lineup keys (#4229)")
@MainActor
struct DesktopsLineupKeysTests {
    final class Box { var actions: [DesktopsAction] = [] }

    func model(
        _ box: Box = Box(),
        lineups: [DesktopOverview.Lineup] =
            DesktopsLineupStripTests
            .lineups()
    ) -> JumpModel {
        let model = JumpModel(
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil),
            icons: [:],
            rowCap: 6,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        model.desktopsDoors.load = {
            DesktopsLineupStripTests.overview(lineups)
        }
        model.desktopsDoors.act = { box.actions.append($0) }
        model.setScope(.desktops)
        return model
    }

    /// A panel wired to `model` as the controller wires it.
    func panel(_ model: JumpModel) -> JumpPanel {
        let panel = JumpPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        panel.scope = { model.scope }
        panel.pickModifiers = { model.pickModifiers($0) }
        panel.onStepChord = { model.latchOpener($0) }
        panel.lineups = { model.desktops?.state.stepsLineups ?? false }
        return panel
    }

    func press(
        _ panel: JumpPanel,
        _ model: JumpModel,
        _ code: UInt16,
        _ characters: String,
        _ flags: NSEvent.ModifierFlags
    ) -> JumpKey? {
        model.noteModifiers(flags)
        let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: code
        )!
        let key = panel.key(for: event)
        if let key { model.handle(key, repeated: false) }
        return key
    }

    @Test("↩ with ⌘ still held from a step shows the lineup")
    func returnUnderTheStep() {
        let box = Box()
        let model = model(box)
        let panel = panel(model)
        let right = "\u{F703}"
        #expect(press(panel, model, 124, right, .command) == .stepLineup(1))
        // Held on, ⌘→ steps again.
        #expect(press(panel, model, 124, right, .command) == .stepLineup(1))
        #expect(model.desktops?.state.strip?.lineup == "Play")
        #expect(
            press(panel, model, 36, "\r", .command) == .pick(moveHere: false)
        )
        #expect(box.actions == [.showLineup("Play")])
    }

    @Test("a digit with ⌘ still held from a step shows its lineup")
    func digitUnderTheStep() {
        let box = Box()
        let model = model(box)
        let panel = panel(model)
        _ = press(panel, model, 124, "\u{F703}", .command)
        _ = press(panel, model, 18, "1", .command)
        #expect(box.actions == [.showLineup("Work")])
    }

    /// The panel's reading alone: a layer's shortcut on the chord,
    /// ⌃⌥⌘→ by default, runs before it (#3761).
    @Test("⌘→ reaching the panel under the opener's modifiers steps")
    func stepUnderTheOpener() {
        let model = model()
        let panel = panel(model)
        model.latchOpener([.control, .option])
        let held: NSEvent.ModifierFlags = [.control, .option, .command]
        #expect(
            press(panel, model, 124, "\u{F703}", held) == .stepLineup(1)
        )
        #expect(press(panel, model, 36, "\r", held) == .pick(moveHere: false))
    }

    /// ⌘ and the opener's two latch together at the step.
    @Test("a digit reaching the panel after such a step shows its lineup")
    func digitAfterAStepUnderTheOpener() {
        let box = Box()
        let model = model(box)
        let panel = panel(model)
        model.latchOpener([.control, .option])
        let held: NSEvent.ModifierFlags = [.control, .option, .command]
        _ = press(panel, model, 124, "\u{F703}", held)
        _ = press(panel, model, 18, "1", held)
        #expect(box.actions == [.showLineup("Work")])
    }

    /// A step that does nothing latches nothing, so ⌘↩ still picks up.
    @Test("⌘→ during a carry leaves ⌘ fresh")
    func carryLatchesNothing() {
        let model = model()
        let panel = panel(model)
        model.handle(.openSpace, repeated: false)
        #expect(press(panel, model, 36, "\r", .command) == .pickUp)
        #expect(model.desktops?.state.isCarrying == true)
        #expect(press(panel, model, 124, "\u{F703}", .command) == nil)
        #expect(press(panel, model, 36, "\r", .command) == .pickUp)
    }

    @Test("⌘← and ⌘→ stay the field's without a lineup to show")
    func arrowsStayTheFields() {
        let blocked = [DesktopsLineupStripTests.lineups()[1]]
        for lineups in [[], blocked] {
            let model = model(lineups: lineups)
            let panel = panel(model)
            #expect(press(panel, model, 123, "\u{F702}", .command) == nil)
            #expect(press(panel, model, 124, "\u{F703}", .command) == nil)
        }
        // And on every other side with them.
        for scope in [JumpScope.windows, .view, .shortcuts] {
            #expect(
                JumpKey.of(
                    keyCode: 124,
                    modifiers: .command,
                    scope: scope,
                    naming: false,
                    lineups: true
                ) == nil
            )
        }
    }

    @Test("a click shows a lineup; a dimmed one and a carry take none")
    func clicks() {
        let box = Box()
        let model = model(box)
        model.clickLineup("Lost")
        #expect(box.actions.isEmpty)
        #expect(model.desktops?.state.strip == nil)
        model.clickLineup("Mail")
        #expect(box.actions == [.showLineup("Mail")])
        // A line's click takes the selection back.
        let line = DesktopsPlace(screen: 1, line: 1)
        model.clickPlace(line, count: 1, modifiers: [.command])
        #expect(model.desktops?.state.strip == nil)
        #expect(model.desktops?.state.place == line)
        model.desktops?.state.select(
            window: WindowID(1),
            in: DesktopsPlace(screen: 1, line: 0)
        )
        model.handle(.pickUp, repeated: false)
        #expect(model.desktops?.state.isCarrying == true)
        model.clickLineup("Mail")
        #expect(box.actions.count == 1)
    }

    @Test("a re-read keeps the selected lineup and the line it left")
    func rereadKeepsTheStrip() {
        let model = model()
        let place = model.desktops?.state.place
        model.handle(.stepLineup(1), repeated: false)
        model.refreshDesktops()
        #expect(model.desktops?.state.strip?.lineup == "Mail")
        model.handle(.escape, repeated: false)
        #expect(model.desktops?.state.place == place)
    }

    @Test("⌘W and ⌘Q act on no window while a lineup is selected")
    func actsReachNothing() {
        let model = model()
        model.handle(.openSpace, repeated: false)
        #expect(model.actTarget != nil)
        model.handle(.stepLineup(1), repeated: false)
        #expect(model.actTarget == nil && model.hasSelection)
    }

    func footer(
        _ state: DesktopsState,
        _ held: NSEvent.ModifierFlags = []
    ) -> JumpFooter {
        JumpFooter(
            scope: .desktops,
            modifiers: held,
            hasSelection: true,
            desktops: DesktopsFooterState(state)
        )
    }

    @Test("the footer names the strip's keys and lights ⌘'s")
    func footerHints() {
        LocalizationManager.shared.select("en")
        var state = DesktopsLineupStripTests.state()
        #expect(
            footer(state).hints == [
                "↩ Jump", "⇧↩ Move window there",
                "⌃↩ Move window & follow", "⌘← ⌘→ Lineups",
                "⌘↓ Open Space", "⌘1–3 Show lineup", "⇥ Windows",
            ]
        )
        #expect(footer(state, .command).lit == [3, 4, 5])
        _ = state.press(.stepLineup(1), repeated: false)
        #expect(
            footer(state).hints == [
                "↩ Show lineup", "⌘1–3 Show directly",
                "⌘← ⌘→ Step", "Esc Back", "⇥ Windows",
            ]
        )
        #expect(footer(state).lit == [0, 4])
        // ⌘ held on from the step: ↩ shows, and the digits and the
        // step still read it.
        var stale = footer(state)
        stale.heldNow = .command
        #expect(stale.lit == [0, 1, 2])
        // No lineup, no hint.
        let plain = DesktopsStateTests.state(DesktopsStateTests.overview())
        #expect(!footer(plain).hints.contains { $0.contains("ineup") })
    }

    @Test("VoiceOver hears the lineup, its state and its Spaces")
    func spoken() {
        LocalizationManager.shared.select("en")
        var state = DesktopsLineupStripTests.state(current: "Mail")
        _ = state.press(.stepLineup(1), repeated: false)
        _ = state.press(.stepLineup(-1), repeated: false)
        #expect(
            DesktopsText.spoken(state)
                == "Lineups: Mail, current, Spaces: 2 and 5"
        )
        #expect(
            state.lineups.suffix(2).map { DesktopsText.spoken($0) }
                == [
                    "Lineups: Lost, No Space to show",
                    "Lineups: Gone, No Space to show",
                ]
        )
    }

    /// Ten lineups on the narrowest panel scroll sideways: they never
    /// widen the side or grow it past its own height.
    @Test("the side stands at its geometry's size with ten lineups")
    func tenLineupsFit() {
        LocalizationManager.shared.select("en")
        let overview = DesktopsLineupStripTests.overview(
            (1...10).map {
                DesktopOverview.Lineup(
                    name: "A long lineup name \($0)",
                    spaces: ["1"]
                )
            }
        )
        let state = DesktopsStateTests.state(overview)
        let side = DesktopsSideView(
            state: state,
            icons: [:],
            onPlace: { _, _, _ in },
            onWindow: { _, _, _, _ in },
            onMore: { _, _ in },
            onDrop: { _, _ in },
            onLineup: { _ in },
            onMoveToLineup: { _, _ in },
            onSettings: {},
            pointer: DesktopsPointer(input: JumpInput()),
            layer: JumpLayerKeys()
        ).frame(width: 600)
        let size = NSHostingView(rootView: side).fittingSize
        #expect(size.width == 600)
        #expect(abs(size.height - state.geometry.height) < 1, "\(size)")
    }

    @Test("the controller hands the panel the strip's reading")
    func wiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Jump")
        func squash(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        #expect(
            try squash("JumpPanelController+Wiring.swift").contains(
                "panel.lineups={[weakmodel]in"
                    + "model?.desktops?.state.stepsLineups??false}"
            )
        )
        #expect(
            try squash("JumpPanelView.swift").contains(
                "onLineup:{model.clickLineup($0)},"
                    + "onMoveToLineup:{model.moveToLineup($0,at:$1)}"
            )
        )
        let desktops = try squash("JumpPanelController+Desktops.swift")
        #expect(
            desktops.contains(
                "case.showLineup(letname):returncore.overviewLineupBlock(name)"
            )
        )
        #expect(
            desktops.contains(
                "case.showLineup(letname):core.overviewShow(lineup:name)"
            )
        )
        #expect(
            desktops.contains("returncore.overviewLandingPid(lineup:name)")
        )
        #expect(
            desktops.contains(
                "ifaction.namesLineup{model.refreshDesktops()}"
                    + "model.refuseDesktops(refusal)"
            )
        )
        // A row takes one ring, the lineup's outline, unfilled.
        #expect(
            try squash("DesktopLineView.swift").contains(
                "}elseifisOutlined{"
                    + "shape.strokeBorder(paint.selection,lineWidth:2)}"
            )
        )
    }
}
