import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// ⌘1–9 reads a ⌘ still held from the opener as held on every side,
/// and the opener's other keys as let go (#4353).
@Suite("KiwiHub digits under the opener's ⌘ (#4353)")
@MainActor
struct JumpOpenerCommandTests {
    private func keyDown(
        _ code: UInt16,
        _ characters: String,
        _ flags: NSEvent.ModifierFlags
    ) -> NSEvent {
        NSEvent.keyEvent(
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
    }

    private func panel(stale: NSEvent.ModifierFlags) -> JumpPanel {
        let panel = JumpPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        panel.pickModifiers = { $0.subtracting(stale) }
        return panel
    }

    private func footer(_ model: JumpModel) -> JumpFooter {
        JumpFooter(
            scope: .windows,
            modifiers: model.heldModifiers,
            heldNow: model.pressedModifiers,
            opensNewWindow: true,
            lastAppCombo: KeyCombo.parse("option+tab")
        )
    }

    /// ⌘ only tells a digit's pick from typing, so the opener's
    /// counts; no other key of the opener's changes the pick.
    @Test("a digit under the opener's ⌘ picks, and never swaps (#4353)")
    func digitUnderTheOpenersCommand() {
        for stale: NSEvent.ModifierFlags in [
            .command, [.option, .command], [.shift, .command],
            [.control, .command],
        ] {
            let panel = panel(stale: stale)
            for scope in [JumpScope.windows, .view] {
                panel.scope = { scope }
                #expect(
                    panel.key(for: keyDown(18, "1", stale))
                        == .quick(0, moveHere: false),
                    "\(scope) \(stale)"
                )
            }
        }
        // A fresh ⌥ beside it still swaps.
        let held: NSEvent.ModifierFlags = [.control, .command]
        #expect(
            panel(stale: held).key(for: keyDown(18, "1", [held, .option]))
                == .quickSwap(0)
        )
    }

    @Test("the numbers and their hint show under the opener's ⌘ (#4353)")
    func numbersUnderTheOpenersCommand() {
        LocalizationManager.shared.select("en")
        let model = JumpRowRenderCountTests.model()
        model.latchOpener([.option, .command])
        guard case .window(let row) = model.drawnRows()[1] else {
            Issue.record("no window row")
            return
        }
        #expect(row.digit == "⌘2")
        // The side switch keeps its symbols until a fresh ⌘.
        #expect(!model.commandHeld)
        let digits = WindowsHint.digits.rawValue
        let lit = footer(model).lit
        #expect(lit.contains(WindowsHint.jump.rawValue))
        #expect(lit.contains(digits))
        #expect(!lit.contains(WindowsHint.newWindow.rawValue))
        // A shortcut on a digit's own chord takes it.
        var taken = footer(model)
        taken.layer = JumpLayerKeys(
            chords: [KeyCombo.parse("opt+cmd+3")!]
        )
        #expect(!taken.lit.contains(digits))
        // ⌃ pressed afresh makes the digit no pick.
        model.noteModifiers([.option, .command, .control])
        #expect(!footer(model).lit.contains(digits))
        // A fresh ⌥ beside the opener's ⌘ reads as ⌥⌘ does.
        model.latchOpener([.control, .command])
        model.noteModifiers([.command, .option])
        let swaps = footer(model).lit
        #expect(swaps.contains(digits))
        #expect(!swaps.contains(WindowsHint.swapHere.rawValue))
        // The control: a fresh ⌘ lights New window.
        model.noteModifiers([])
        model.noteModifiers(.command)
        #expect(footer(model).lit.contains(WindowsHint.newWindow.rawValue))
        let view = JumpFooter(
            scope: .view,
            modifiers: [],
            heldNow: .command
        )
        #expect(view.lit.isSuperset(of: [0, 1]))
    }
}
