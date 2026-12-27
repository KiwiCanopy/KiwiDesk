import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Letting go of the last-app shortcut switches (#3964): which keys
/// count, what their release does, and what makes KiwiHub stay open.
@Suite("KiwiHub picks on let-go (#3964)")
@MainActor
struct JumpReleaseTests {
    private func release(_ combo: String) -> JumpRelease? {
        JumpRelease(KeyCombo.parse(combo))
    }

    /// A model on the last app's tile, opened by `combo`, and what
    /// it picked.
    private final class Rig {
        let model: JumpModel
        var picks: [(String, JumpPick)] = []
        var closes = 0

        @MainActor
        init(
            _ combo: String,
            snapshot: JumpSnapshot = JumpStripTests.snapshot
        ) {
            model = JumpModel(
                snapshot: snapshot,
                icons: [:],
                rowCap: 9,
                pointer: .zero
            )
            model.currentPointer = { .zero }
            model.onPick = { [unowned self] in picks.append(($0.title, $1)) }
            model.onClose = { [unowned self] in closes += 1 }
            model.openOnLastApp()
            model.release = JumpRelease(KeyCombo.parse(combo))
        }

        /// The keys down are `flags` now, and the beat has passed.
        @MainActor
        func letGo(_ flags: NSEvent.ModifierFlags) {
            if model.noteRelease(flags) { model.landRelease() }
        }
    }

    @Test("the shortcut's own modifiers are the ones that count")
    func keysOfTheShortcut() throws {
        let one = try #require(release("option+tab"))
        #expect(one.keys == .option && !one.hyper && one.glyphs == "⌥")
        let three = try #require(release("ctrl+option+cmd+tab"))
        #expect(three.keys == [.control, .option, .command])
        #expect(three.glyphs == "⌃⌥⌘")
        let hyper = try #require(release("hyper+tab"))
        #expect(hyper.keys.isEmpty && hyper.hyper && hyper.glyphs == "✦")
        // A side is a press's matter, not a let-go's.
        #expect(release("rcmd+tab")?.keys == .command)
        #expect(release("rcmd+tab")?.glyphs == "⌘")
        #expect(release("f5") == nil)
        #expect(release("cmd+cmd") == nil)
        #expect(JumpRelease(nil) == nil)
    }

    @Test("letting go picks the selected window once")
    func picksOnce() {
        let rig = Rig("option+tab")
        rig.letGo(.option)
        #expect(rig.picks.isEmpty)
        rig.letGo([])
        rig.letGo([])
        #expect(rig.picks.map(\.0) == ["Draft"])
        #expect(rig.picks.map(\.1) == [.jump])
    }

    @Test("of several modifiers the last one let go picks")
    func severalModifiers() {
        let rig = Rig("ctrl+option+cmd+tab")
        rig.letGo([.option, .command])
        rig.letGo([.control, .command])
        rig.letGo(.command)
        #expect(rig.picks.isEmpty)
        rig.letGo([])
        #expect(rig.picks.count == 1)
    }

    @Test("a ⇧ still down from a back step holds nothing open")
    func shiftNeverCounts() {
        let rig = Rig("option+tab")
        rig.letGo(.shift)
        #expect(rig.picks.map(\.1) == [.jump])
    }

    @Test("a Hyper shortcut waits for its key, not for a flag")
    func hyper() {
        let rig = Rig("hyper+tab")
        rig.letGo([])
        #expect(rig.picks.isEmpty)
        rig.model.release?.noteHyper(down: false)
        rig.letGo([])
        #expect(rig.picks.count == 1)
    }

    @Test("a step in the beat before the pick still counts")
    func lateStep() {
        let rig = Rig("option+tab")
        #expect(rig.model.noteRelease([]))
        #expect(!rig.model.noteRelease([]))
        rig.model.handle(.step(1), repeated: false)
        rig.model.landRelease()
        #expect(rig.picks.map(\.0) == ["Inbox"])
        let stays = Rig("option+tab")
        #expect(stays.model.noteRelease([]))
        stays.model.stayOpen()
        stays.model.landRelease()
        #expect(stays.picks.isEmpty && stays.closes == 0)
    }

    @Test("staying open counts a key of the shortcut pressed again")
    func stayingOpenReadsTheKeysAgain() {
        let rig = Rig("option+cmd+tab")
        let model = rig.model
        model.latchOpener([.option, .command])
        model.noteModifiers(.command)
        model.noteModifiers([.option, .command])
        #expect(model.input.pickModifiers.isEmpty)
        model.stayOpen()
        #expect(model.heldModifiers == .option)
        #expect(model.input.pickModifiers == .option && model.optionHeld)
    }

    @Test("with nothing selected letting go closes")
    func nothingSelected() {
        let rig = Rig(
            "option+tab",
            snapshot: JumpSnapshot(entries: [], here: nil, hereIcon: nil)
        )
        rig.letGo([])
        #expect(rig.picks.isEmpty && rig.closes == 1)
    }

    /// Each step leaves KiwiHub up, so ↩ is what picks next.
    @Test("an act, a side, a tile or a refused pick keeps it open")
    func staysOpen() {
        let steps: [(String, (JumpModel) -> Void)] = [
            ("⌘Q", { $0.handle(.act(.quit), repeated: false) }),
            ("⌘H", { $0.handle(.act(.hide), repeated: false) }),
            ("⌘W", { $0.handle(.act(.close), repeated: false) }),
            (
                "⇥",
                {
                    $0.handle(.stepScope(forward: true), repeated: false)
                    $0.handle(.stepScope(forward: false), repeated: false)
                }
            ),
            ("tile", { $0.clickTile(0) }),
            (
                "refused",
                {
                    $0.moveRefusal = { _ in .sticky }
                    $0.handle(.pick(moveHere: true), repeated: false)
                }
            ),
            (
                "refused, no row",
                {
                    $0.newWindowRefusal = { _ in .noNewWindow }
                    $0.newWindow(tile: 1)
                }
            ),
        ]
        for (name, step) in steps {
            let rig = Rig("option+tab")
            step(rig.model)
            #expect(rig.model.scope == .windows)
            rig.letGo([])
            #expect(rig.picks.isEmpty && rig.closes == 0, "\(name)")
            rig.model.handle(.pick(moveHere: false), repeated: false)
            #expect(rig.picks.count == 1, "\(name)")
        }
    }

    @Test("moving the selection keeps it waiting for the let-go")
    func movesKeepWaiting() {
        let rig = Rig("option+tab")
        rig.model.handle(.step(1), repeated: false)
        rig.letGo([])
        #expect(rig.picks.map(\.0) == ["Inbox"])
        let stepped = Rig("option+tab")
        stepped.model.handle(.side(1), repeated: false)
        stepped.model.handle(.side(-1), repeated: false)
        stepped.letGo([])
        #expect(stepped.picks.count == 1)
    }

    @Test("a panel already leaving hears no let-go")
    func leaving() {
        let rig = Rig("option+tab")
        rig.model.leave()
        rig.letGo([])
        #expect(rig.picks.isEmpty && rig.closes == 0)
    }
}
