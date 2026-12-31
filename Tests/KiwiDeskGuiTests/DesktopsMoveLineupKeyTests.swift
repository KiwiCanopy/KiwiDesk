import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// ⌃⌘↩ through the panel's key door (#4472): which held ⌘ and ⌃
/// count for it.
@Suite("KiwiHub ⌃⌘↩ through the panel (#4472)", .serialized)
@MainActor
struct DesktopsMoveLineupKeyTests {
    /// ⌘→ then ⌘↓ leave ⌘ down and spent, and ⌃ added to it
    /// still makes ⌃⌘↩, for the key and for its footer line.
    @Test("⌘ held on from a lineup step still makes ⌃⌘↩")
    func afterAStep() {
        LocalizationManager.shared.select("en")
        let target = DesktopsTarget(
            space: "1",
            lastFocused: WindowID(6),
            lineup: "Work"
        )
        let keys = DesktopsLineupKeysTests()
        let box = DesktopsLineupKeysTests.Box()
        let model = keys.model(box)
        model.desktopsDoors.load = { DesktopsMoveLineupTests.overview() }
        model.refreshDesktops()
        let panel = keys.panel(model)
        let down = "\u{F701}"
        #expect(
            keys.press(panel, model, 124, "\u{F703}", .command)
                == .stepLineup(1)
        )
        #expect(keys.press(panel, model, 125, down, .command) == .openSpace)
        let both: NSEvent.ModifierFlags = [.control, .command]
        model.noteModifiers(both)
        #expect(model.input.pickModifiers == .control)
        if let state = model.desktops?.state {
            let line = JumpFooter(
                scope: .desktops,
                modifiers: model.input.pickModifiers,
                heldNow: model.input.pressedModifiers,
                desktops: DesktopsFooterState(state)
            ).moveLineupLine
            #expect(
                line?.filter(\.lit).map(\.text)
                    == ["⌃⌘↩ Move window & show Work"]
            )
        }
        #expect(keys.press(panel, model, 36, "\r", both) == .followLineup)
        #expect(box.actions == [.moveYours(target, follow: true)])
    }

    /// A stale ⌃ of the opener's stays let go: no lineup under it.
    @Test("⌃⌘ held on from the opener is no ⌃⌘↩")
    func openerKey() {
        let keys = DesktopsLineupKeysTests()
        let model = keys.model()
        let panel = keys.panel(model)
        let held: NSEvent.ModifierFlags = [.control, .option]
        model.latchOpener(held)
        #expect(
            keys.press(panel, model, 36, "\r", held.union(.command))
                == .pickUp
        )
        // ⌥ let go, ⌃ pressed afresh.
        model.noteModifiers(.command)
        #expect(
            keys.press(panel, model, 36, "\r", [.control, .command])
                == .followLineup
        )
    }
}
