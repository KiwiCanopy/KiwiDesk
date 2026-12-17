import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The beat after a let-go, and Hyper's own (#3964).
extension JumpReleasePanelTests {
    /// A panel that took the keys would swallow what is typed next.
    @Test("let go before it is up, it picks and never takes the keys")
    func neverTakesTheKeys() {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        rig.held = []
        rig.turn()
        #expect(rig.controller.panel?.isVisible == false)
        // A second press in the beat still steps.
        let tile = rig.controller.currentModel?.list.tile
        rig.press("option+tab")
        #expect(rig.controller.currentModel?.list.tile != tile)
        #expect(rig.picks.isEmpty)
        rig.settle()
        rig.turn()
        #expect(rig.picks == [.jump])
        #expect(rig.controller.panel?.isVisible == false)
        #expect(!rig.controller.isUp)
    }

    @Test("kept open in that beat, it comes up after all")
    func keptOpenWhileArriving() throws {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        rig.held = []
        rig.turn()
        rig.controller.currentModel?.stayOpen()
        // A side switched in the beat leaves the old side's size.
        let panel = try #require(rig.controller.panel)
        let fitted = panel.frame.height
        panel.setContentSize(
            CGSize(width: panel.frame.width, height: fitted + 90)
        )
        rig.settle()
        rig.turn()
        #expect(rig.picks.isEmpty && rig.controller.isOpen)
        #expect(panel.frame.height == fitted)
    }

    /// Both Tabs were pressed before ⌥ came up, the second still on
    /// its way as the panel reads the keys.
    @Test("a press landing just after the let-go was read still steps")
    func stepBehindTheLetGo() throws {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        rig.turn()
        rig.held = []
        rig.becomeKey()
        let model = try #require(rig.controller.currentModel)
        let tile = model.list.tile
        rig.press("option+tab")
        #expect(rig.controller.currentModel === model)
        #expect(model.list.tile != tile)
        rig.settle()
        #expect(rig.picks == [.jump])
    }

    @Test("what is typed in that beat changes nothing")
    func typingBehindTheLetGo() throws {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        rig.turn()
        rig.held = []
        rig.becomeKey()
        let panel = try #require(rig.controller.panel)
        var keys: [JumpKey] = []
        panel.onKey = { key, _ in keys.append(key) }
        panel.sendEvent(key(125, "\u{F701}"))
        panel.keyedForTesting = true
        #expect(panel.performKeyEquivalent(with: key(12, "q", .command)))
        #expect(keys.isEmpty)
        rig.controller.currentModel?.stayOpen()
        panel.sendEvent(key(125, "\u{F701}"))
        #expect(keys == [.step(1)])
    }

    /// Pressed before ⌥ came up, still in the queue as the keys are
    /// read.
    @Test("a key pressed before the let-go still counts")
    func keysBehindTheLetGo() throws {
        let rig = Rig()
        defer { rig.end() }
        rig.press("option+tab")
        rig.turn()
        rig.held = []
        rig.becomeKey()
        let panel = try #require(rig.controller.panel)
        let late = try #require(
            JumpRelease(KeyCombo.parse("hyper+tab")).map {
                var release = $0
                release.letGo = true
                return release
            }
        )
        #expect(!late.isLate([], isKey: true))
        #expect(late.isLate([], isKey: false))
        panel.sendEvent(key(53, "\u{1B}", .option))
        rig.settle()
        #expect(rig.picks.isEmpty && !rig.controller.isOpen)
    }

    @Test("Hyper pressed again before the panel is up holds it")
    func hyperAgain() {
        let rig = Rig()
        defer { rig.end() }
        rig.held = []
        rig.press("hyper+tab")
        rig.controller.noteHyper(.letGo)
        rig.controller.noteHyper(.held)
        rig.press("hyper+tab")
        rig.turn()
        rig.becomeKey()
        rig.settle()
        #expect(rig.picks.isEmpty && rig.controller.isOpen)
        rig.controller.close()
        rig.controller.noteHyper(.held)
        #expect(rig.controller.currentModel?.hold.hyperHeld == true)
        rig.controller.noteHyper(.ended)
        // A closed panel hears no Hyper.
        #expect(rig.controller.currentModel?.hold.hyperHeld == true)
    }

    @Test("Hyper's own let-go picks, the end of its hold does not")
    func hyper() {
        let rig = Rig()
        defer { rig.end() }
        rig.held = []
        rig.controller.core.keys.hyperHold.isHeld = true
        rig.press("hyper+tab")
        #expect(rig.controller.currentModel?.hold.hyperHeld == true)
        rig.turn()
        rig.becomeKey()
        rig.draw()
        #expect(rig.picks.isEmpty && rig.alpha == 1)
        // The 30 s limit, then a ⇧ to step back.
        rig.controller.core.keys.hyperHold.isHeld = false
        rig.controller.noteHyper(.ended)
        rig.controller.panel?.sendEvent(flagsChanged(.shift))
        rig.settle()
        #expect(rig.picks.isEmpty)
        #expect(rig.controller.currentModel?.hold.hyperHeld == false)
        rig.controller.noteHyper(.letGo)
        rig.settle()
        #expect(rig.picks == [.jump])
    }

    @Test("Hyper let go before the panel is up picks as it comes")
    func quickHyper() {
        let rig = Rig()
        defer { rig.end() }
        rig.held = []
        rig.press("hyper+tab")
        rig.controller.noteHyper(.ended)
        rig.controller.noteHyper(.letGo)
        rig.turn()
        rig.becomeKey()
        rig.settle()
        #expect(rig.picks == [.jump])
    }
}
