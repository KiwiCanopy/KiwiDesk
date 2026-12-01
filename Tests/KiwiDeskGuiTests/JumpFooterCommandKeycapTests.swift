import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// ⌘↩ New window collapses with the ⌘ digits into one ⌘ keycap,
/// never to a bare ⌘↩ of its own; ⌘ held names both; a keycap takes
/// an unlit hint's ink (#3769 items 3a, 3c and 5).
@Suite("KiwiHub footer ⌘ keycap (#3769)")
@MainActor
struct JumpFooterCommandKeycapTests {
    private func footer(_ held: NSEvent.ModifierFlags) -> JumpFooter {
        JumpFooter(
            scope: .windows,
            modifiers: held,
            opensNewWindow: true,
            stripSteps: true,
            lastAppCombo: KeyCombo.parse("option+tab")
        )
    }

    private let levels = 0...JumpFooter.collapseOrder.count

    @Test("⌘↩ shares the digits' keycap, and never stands bare")
    func sharesTheDigitsKeycap() {
        LocalizationManager.shared.select("en")
        let digits = WindowsHint.digits.rawValue
        let newWindow = WindowsHint.newWindow.rawValue
        // Every level collapses both or neither.
        for level in levels {
            let group = JumpFooter.collapseOrder.prefix(level).joined()
            #expect(
                group.contains(.digits) == group.contains(.newWindow),
                "\(level)"
            )
        }
        for level in levels {
            for held in JumpFooter.heldStates {
                let drawn = footer(held).windowsDrawn(held: held, level: level)
                #expect(!drawn.contains("⌘↩"), "\(held) at \(level)")
            }
        }
        let rest = footer([])
        let folded = rest.windowsDrawnSlots(held: [], level: levels.upperBound)
        #expect(folded.filter { $0.text == "⌘" }.count == 1)
        #expect(folded.contains { $0.index == digits && $0.text == "⌘" })
        #expect(!folded.contains { $0.index == newWindow })
        // ⇧⌘ words the digits; ⌘↩ keeps its keycap, unlit.
        let shifted = footer([.shift, .command])
        let drawn = shifted.windowsDrawnSlots(
            held: [.shift, .command],
            level: levels.upperBound
        )
        #expect(drawn.contains { $0.index == newWindow && $0.text == "⌘" })
        #expect(!shifted.lit.contains(newWindow))
    }

    /// The 3c repro: ⌘ pressed after KiwiHub opened names and lights
    /// "⌘↩ New window" at every level; a ⌘ still held from the opener
    /// does neither until it is let go and pressed again (#3168).
    @Test("a fresh ⌘ names New window; a stale one waits")
    func freshCommandNamesNewWindow() {
        LocalizationManager.shared.select("en")
        let model = JumpModel(
            snapshot: JumpStripTests.snapshot,
            icons: [:],
            rowCap: 9,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        let newWindow = WindowsHint.newWindow.rawValue
        func live() -> JumpFooter {
            var footer = footer(model.heldModifiers)
            footer.heldNow = model.pressedModifiers
            return footer
        }
        func names(_ footer: JumpFooter) -> Bool {
            levels.allSatisfy {
                footer.windowsDrawn(held: footer.modifiers, level: $0)
                    .contains("⌘↩ New window")
            } && footer.lit.contains(newWindow)
        }
        model.latchOpener([.control, .option])
        model.noteModifiers([])
        model.noteModifiers(.command)
        #expect(names(live()))
        #expect(model.commandHeld)
        model.noteModifiers([])
        model.latchOpener(.command)
        #expect(!names(live()))
        #expect(!model.commandHeld)
        model.noteModifiers([])
        model.noteModifiers(.command)
        #expect(names(live()))
        #expect(model.commandHeld)
    }
}
