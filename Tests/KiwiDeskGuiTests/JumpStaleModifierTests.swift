import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A modifier still held from the chord that opened or stepped
/// KiwiHub does not count until it is let go (#3168): ↩ under the
/// ⌥ of ⌥⇥ jumps rather than swaps, ⇧ from ⇧⌥⇥ never moves here,
/// and ↩, the digits, a click and the lit hint read one set.
@Suite("KiwiHub opener modifiers (#3168)")
@MainActor
struct JumpStaleModifierTests {
    private func model() -> JumpModel {
        let model = JumpModel(
            snapshot: JumpStripTests.snapshot,
            icons: [:],
            rowCap: 9,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        return model
    }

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

    @Test("the opener's ⌥ counts for nothing until let go")
    func openerOptionIsStale() {
        let model = model()
        model.latchOpener([.option])
        #expect(model.pickModifiers([.option]).isEmpty)
        #expect(!model.optionHeld)
        #expect(model.heldModifiers.isEmpty)
        model.noteModifiers([])
        model.noteModifiers([.option])
        #expect(model.pickModifiers([.option]) == .option)
        #expect(model.optionHeld)
    }

    @Test("⇧ from the back step is stale; a fresh ⇧ counts")
    func shiftFromTheBackStep() {
        let model = model()
        model.latchOpener([.shift, .option])
        #expect(model.pickModifiers([.shift, .option]).isEmpty)
        // ⇧ let go and pressed again while ⌥ stays down.
        model.noteModifiers([.option])
        model.noteModifiers([.shift, .option])
        #expect(model.pickModifiers([.shift, .option]) == .shift)
        #expect(model.shiftHeld && !model.optionHeld)
    }

    @Test("each step latches what is held then")
    func stepRelatches() {
        let model = model()
        model.latchOpener([.option])
        model.noteModifiers([])
        model.latchOpener([.option])
        #expect(model.pickModifiers([.option]).isEmpty)
    }

    private func footer(_ model: JumpModel) -> JumpFooter {
        JumpFooter(
            scope: .windows,
            modifiers: model.heldModifiers,
            heldNow: model.pressedModifiers,
            lastAppCombo: KeyCombo.parse("option+tab")
        )
    }

    /// Each hint reads its own key's set (#3677): ↩ the latched one,
    /// Tab and the opener the keys held now. Jump 0, Next app 5, the
    /// side switch 6.
    @Test("under the opener's ⌥, Jump and Next app light, ⇥ does not")
    func footerLightsJump() {
        LocalizationManager.shared.select("en")
        let model = model()
        model.latchOpener([.option])
        #expect(model.pressedModifiers == .option)
        #expect(footer(model).lit == [0, 5])
        model.noteModifiers([])
        #expect(footer(model).lit == [0, 6])
        model.noteModifiers([.option])
        #expect(footer(model).lit == [2, 5])
        // ⌃ held from ⌃⌥J counts in the held-now reading: Tab under
        // it steps no side.
        model.latchOpener([.control])
        #expect(footer(model).lit == [0])
        model.latchOpener([.control, .option])
        #expect(model.pressedModifiers == [.control, .option])
        #expect(footer(model).lit == [0])
        model.noteModifiers([.option])
        #expect(footer(model).lit == [0, 5])
        // ⇧ joining the stale ⌥ words and lights the back chord.
        model.noteModifiers([.shift, .option])
        let back = footer(model)
        #expect(back.lit == [1, 5])
        #expect(back.hints[5].contains("Previous app"))
    }

    @Test("↩ and a digit under a stale ⌥ jump; a fresh ⌥ swaps")
    func panelReadsPicksWithoutTheStale() {
        let ret = keyDown(36, "\r", [.option])
        let one = keyDown(18, "1", [.option, .command])
        #expect(
            panel(stale: [.option]).key(for: ret) == .pick(moveHere: false)
        )
        #expect(panel(stale: []).key(for: ret) == .swapHere)
        #expect(
            panel(stale: [.option]).key(for: one)
                == .quick(0, moveHere: false)
        )
        #expect(panel(stale: []).key(for: one) == .quickSwap(0))
    }

    /// Held to the end, the opener's keys must not keep Esc from
    /// closing (#3964); pressed since, they still do.
    @Test("Esc closes under the opener's modifiers")
    func escapeUnderTheStale() {
        for held: NSEvent.ModifierFlags in [.option, .command] {
            let esc = keyDown(53, "\u{1B}", held)
            #expect(panel(stale: held).key(for: esc) == .escape)
            #expect(panel(stale: []).key(for: esc) == nil)
        }
    }

    /// ⌃ held from ⌃⌥J would make every chord a dead one; the
    /// stale read reaches ↩ and the digits first.
    @Test("under a stale ⌃⌥, ↩ jumps and ⌘1 quick-jumps")
    func staleControlOption() {
        let panel = panel(stale: [.control, .option])
        let ret = keyDown(36, "\r", [.control, .option])
        let one = keyDown(18, "1", [.control, .option, .command])
        #expect(panel.key(for: ret) == .pick(moveHere: false))
        #expect(panel.key(for: one) == .quick(0, moveHere: false))
        // A fresh ⇧ beside the stale pair still moves here.
        let shift = keyDown(36, "\r", [.control, .option, .shift])
        #expect(panel.key(for: shift) == .pick(moveHere: true))
    }

    /// Desktops answers a ↩ chord it does not list as dead; the
    /// stale read reaches its follow and pick-up first.
    @Test("on Desktops a stale modifier leaves ⌃↩ and ⌘↩ alive")
    func desktopsChordsSurvive() {
        let option = panel(stale: [.option])
        option.scope = { .desktops }
        let follow = keyDown(36, "\r", [.control, .option])
        #expect(option.key(for: follow) == .follow)
        let control = panel(stale: [.control])
        control.scope = { .desktops }
        let pickUp = keyDown(36, "\r", [.control, .command])
        #expect(control.key(for: pickUp) == .pickUp)
    }

    @Test("a non-pick key keeps every modifier; the back chord latches")
    func otherKeysKeepTheirModifiers() {
        let panel = panel(stale: [.shift, .option])
        let chord = KeyCombo(
            keyCode: 48,
            modifiers: [.shift, .option]
        )
        panel.back = { chord }
        var latched: [NSEvent.ModifierFlags] = []
        panel.onStepChord = { latched.append($0) }
        let back = keyDown(48, "\t", [.shift, .option])
        #expect(panel.key(for: back) == .side(-1))
        #expect(latched == [[.shift, .option]])
        _ = panel.key(for: keyDown(36, "\r", [.shift, .option]))
        #expect(latched.count == 1)
    }

    @Test("← → under a stale ⌥ walk the strip; a fresh ⌥ does not")
    func arrowsUnderTheOpener() {
        let left = keyDown(123, "\u{F702}", [.option])
        let right = keyDown(124, "\u{F703}", [.option])
        let stale = panel(stale: [.option])
        #expect(stale.key(for: left) == .side(-1))
        #expect(stale.key(for: right) == .side(1))
        #expect(panel(stale: []).key(for: right) == nil)
    }

    /// The latch reads the built-in arrows alone: a Lua side key
    /// under the opener's ⌥ stays typing.
    @Test("a Lua side key under a stale ⌥ is not latched")
    func luaSideKeyIsNotLatched() {
        var keys = KiwiHubKeys()
        keys.left = "control+h"
        let stale = panel(stale: [.option])
        stale.keys = { keys }
        let h = keyDown(4, "h", [.control, .option])
        #expect(stale.key(for: h) == nil)
        // The binding itself works, so the nil above is the latch's.
        #expect(stale.key(for: keyDown(4, "h", .control)) == .side(-1))
    }

    /// The back chord is the Windows side's alone: elsewhere it
    /// latches nothing.
    @Test("the back chord latches on Windows only")
    func backChordIsWindowsOnly() {
        let panel = panel(stale: [])
        panel.scope = { .desktops }
        panel.back = { KeyCombo(keyCode: 48, modifiers: [.shift, .option]) }
        var latched = 0
        panel.onStepChord = { _ in latched += 1 }
        _ = panel.key(for: keyDown(48, "\t", [.shift, .option]))
        #expect(latched == 0)
        panel.scope = { .windows }
        _ = panel.key(for: keyDown(48, "\t", [.shift, .option]))
        #expect(latched == 1)
    }

    /// Every opener door latches, and a click reads the same set.
    @Test("the doors latch and every reader takes the one set")
    func wiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Jump")
        func squash(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let latch = "currentModel?.latchOpener(NSEvent.modifierFlags)"
        let controller =
            try squash("JumpPanelController.swift")
            + squash("JumpPanelController+Wiring.swift")
        #expect(
            controller.contains("model.latchOpener(NSEvent.modifierFlags)")
        )
        #expect(
            try squash("JumpPanelController+Toggle.swift").contains(
                "case.switchScope:currentModel?.setScope(scope)" + latch
            )
        )
        #expect(
            controller.contains(
                "panel.pickModifiers={[weakmodel]in"
                    + "model?.pickModifiers($0)??$0}"
            )
        )
        // Desktops clicks read the same set as its ↩.
        #expect(
            try squash("JumpModel+Desktops.swift").components(
                separatedBy: "letmodifiers=pickModifiers(modifiers)"
            ).count == 3
        )
        #expect(
            controller.contains(
                "panel.onStepChord={[weakmodel]inmodel?.latchOpener($0)}"
            )
        )
        let strip = try squash("JumpPanelController+Strip.swift")
        #expect(
            strip.contains(
                "currentModel?.handle(.side(1),repeated:false)" + latch
            )
        )
        #expect(strip.contains("currentModel?.openOnLastApp()" + latch))
        let row = try squash("JumpRowView.swift")
        #expect(row.contains("JumpPick.of(pickModifiers())"))
        #expect(!row.contains("JumpPick.of(NSEvent.modifierFlags)"))
        #expect(
            try squash("JumpPanelView+List.swift").contains(
                "pickModifiers:{model.pickModifiers(NSEvent.modifierFlags)}"
            )
        )
        let panel = try squash("JumpPanel.swift")
        // Both key doors read through the one reader.
        #expect(
            panel.contains("if!composing,letkey=key(for:event){")
                && panel.contains("letkey=composing?nil:key(for:event)")
        )
    }
}
