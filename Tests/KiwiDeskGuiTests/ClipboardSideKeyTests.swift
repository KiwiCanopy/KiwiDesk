import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Clipboard side's keys, and the hints lit as the panel reads
/// them (#4167).
@Suite("Clipboard side keys (#4167)")
@MainActor
struct ClipboardSideKeyTests {
    private func key(
        _ code: UInt16,
        _ held: NSEvent.ModifierFlags = []
    ) -> JumpKey? {
        JumpKey.of(
            keyCode: code,
            modifiers: held,
            scope: .clipboard,
            naming: false
        )
    }

    private func pick(_ copies: Bool, _ plain: Bool) -> JumpKey {
        .clipboard(.pick(ClipboardPress(copies: copies, plain: plain)))
    }

    @Test("↩ pastes, ⇧ copies, ⌥ is plain, and ⌘ and ⌃ are dead")
    func returns() {
        for code in [JumpKey.returnKey, JumpKey.enter] {
            #expect(key(code) == pick(false, false))
            #expect(key(code, .shift) == pick(true, false))
            #expect(key(code, .option) == pick(false, true))
            #expect(key(code, [.shift, .option]) == pick(true, true))
            for flag in [NSEvent.ModifierFlags.command, .control] {
                #expect(key(code, flag) == .dead)
                #expect(key(code, [flag, .shift]) == .dead)
            }
        }
    }

    @Test("the arrows, the digits, ⌘⌫ and what stays the field's")
    func others() {
        #expect(key(JumpKey.left) == .side(-1))
        #expect(key(JumpKey.right, .command) == .clipboard(.span(1)))
        #expect(key(JumpKey.left, .option) == .clipboard(.fileType(-1)))
        #expect(key(JumpKey.right, .option) == .clipboard(.fileType(1)))
        #expect(key(JumpKey.right, [.shift, .option]) == nil)
        #expect(key(19, .command) == .clipboard(.quick(1, plain: false)))
        #expect(
            key(19, [.command, .option])
                == .clipboard(.quick(1, plain: true))
        )
        // The keypad's 2.
        #expect(key(84, .command) == .clipboard(.quick(1, plain: false)))
        #expect(key(19, [.command, .shift]) == nil)
        #expect(key(19) == nil)
        #expect(key(JumpKey.backspace, .command) == .clipboard(.delete))
        #expect(key(JumpKey.backspace) == nil)
        #expect(key(JumpKey.backspace, .option) == nil)
        // No Settings page to open yet.
        #expect(key(JumpKey.comma, .command) == nil)
        #expect(key(JumpKey.tab) == .stepScope(forward: true))
        #expect(key(JumpKey.down, .command) == .step(1))
    }

    private func panel(stale: NSEvent.ModifierFlags = []) -> JumpPanel {
        let panel = JumpPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        panel.scope = { .clipboard }
        panel.pickModifiers = { $0.subtracting(stale) }
        panel.commandLetter = { $0.charactersIgnoringModifiers }
        return panel
    }

    private func event(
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

    @Test("⌘D and ⌘Z go by the letter, and ⌘Z only with a delete")
    func letters() {
        let panel = panel()
        // The key that types D elsewhere on another layout.
        #expect(
            panel.key(for: event(40, "d", .command))
                == .clipboard(.favorite)
        )
        #expect(panel.key(for: event(2, "d", [.command, .shift])) == nil)
        #expect(panel.key(for: event(6, "z", .command)) == nil)
        panel.undoes = { true }
        #expect(panel.key(for: event(6, "z", .command)) == .clipboard(.undo))
        panel.scope = { .view }
        #expect(panel.key(for: event(6, "z", .command)) == nil)
        #expect(panel.key(for: event(2, "d", .command)) == nil)
    }

    @Test("a modifier still held from the opener counts for nothing")
    func stale() {
        let opener: NSEvent.ModifierFlags = [.control, .option]
        let panel = panel(stale: opener)
        #expect(
            panel.key(for: event(JumpKey.returnKey, "\r", opener))
                == pick(false, false)
        )
        #expect(
            panel.key(for: event(2, "d", opener.union(.command)))
                == .clipboard(.favorite)
        )
        #expect(
            panel.key(
                for: event(JumpKey.backspace, "\u{7F}", opener.union(.command))
            ) == .clipboard(.delete)
        )
        // A ⌘ of the opener's counts where the key needs it.
        let command = self.panel(stale: .command)
        for (code, typed, act) in [
            (UInt16(2), "d", ClipboardKey.favorite),
            (JumpKey.backspace, "\u{7F}", .delete),
            (18, "1", .quick(0, plain: false)),
        ] {
            #expect(
                command.key(for: event(code, typed, .command))
                    == .clipboard(act)
            )
        }
        // An ⌥ of the opener's beside it does not (#4346).
        let both: NSEvent.ModifierFlags = [.option, .command]
        let opened = self.panel(stale: both)
        #expect(
            opened.key(for: event(18, "1", both))
                == .clipboard(.quick(0, plain: false))
        )
        #expect(
            opened.key(for: event(JumpKey.backspace, "\u{7F}", both))
                == .clipboard(.delete)
        )
        // The date chip's ⌘ is no exception.
        #expect(
            opened.key(for: event(JumpKey.left, "", both)) == .side(-1)
        )
        // Nor is the file type's ⌥ (#4640).
        #expect(
            panel.key(for: event(JumpKey.left, "", opener)) == .side(-1)
        )
    }

    private func footer(
        _ state: ClipboardFooterState,
        _ held: NSEvent.ModifierFlags
    ) -> JumpFooter {
        JumpFooter(
            scope: .clipboard,
            sides: JumpScope.allCases,
            modifiers: held,
            clipboard: state,
            letterKey: { _ in 2 }
        )
    }

    private func state(
        _ change: (inout ClipboardFooterState) -> Void = { _ in }
    ) -> ClipboardFooterState {
        var state = ClipboardFooterState(
            ClipboardSide(target: nil, recording: .recording, pastes: true)
        )
        state.numbered = 9
        state.hasItems = true
        change(&state)
        return state
    }

    private func lit(_ footer: JumpFooter) -> [String] {
        footer.lit.sorted().map { footer.hints[$0] }
    }

    @Test("each held key lights the hint it presses")
    func lights() {
        LocalizationManager.shared.select("en")
        let state = state()
        #expect(lit(footer(state, [])) == ["↩ Paste", "⇥ Windows"])
        #expect(
            lit(footer(state, .shift)) == ["⇧↩ Copy", "⇧⇥ Spaces"]
        )
        #expect(lit(footer(state, .option)) == ["⌥↩ Paste as plain text"])
        #expect(
            lit(footer(state, [.shift, .option]))
                == ["⇧⌥↩ Copy as plain text"]
        )
        #expect(
            lit(footer(state, .command))
                == ["⌘D Favorite", "⌘⌫ Delete", "⌘1–9 Quick paste"]
        )
        #expect(
            lit(footer(state, [.command, .option]))
                == ["⌥⌘1–9 Quick paste"]
        )
        #expect(lit(footer(state, .control)).isEmpty)
        let files = self.state { $0.showsFiles = true }
        #expect(
            lit(footer(files, .option))
                == ["⌥↩ Paste as plain text", "⌥←→ File type"]
        )
    }

    @Test("the hints follow what the side can do")
    func words() {
        LocalizationManager.shared.select("en")
        let copies = footer(state { $0.pastes = false }, [])
        #expect(
            Array(copies.hints.prefix(2))
                == ["↩ Copy", "⌥↩ Copy as plain text"]
        )
        #expect(copies.keeps == 1)
        let favorite = footer(state { $0.isFavorite = true }, [])
        #expect(favorite.hints.contains("⌘D Unfavorite"))
        #expect(favorite.keeps == 2)
        #expect(
            footer(state { $0.numbered = 0 }, []).hints
                == ["←→ Filter", "⇥ Windows"]
        )
        let files = footer(state { $0.showsFiles = true }, []).hints
        let filter = files.firstIndex(of: "←→ Filter")
        #expect(filter.map { files[$0 + 1] } == "⌥←→ File type")
        var side = ClipboardSide(
            target: nil,
            recording: .recording,
            pastes: true
        )
        #expect(!ClipboardFooterState(side).showsFiles)
        side.filters.kinds = [.files]
        #expect(ClipboardFooterState(side).showsFiles)
        let none = state {
            $0.numbered = 0
            $0.showsFiles = true
        }
        #expect(
            footer(none, []).hints
                == ["←→ Filter", "⌥←→ File type", "⇥ Windows"]
        )
        let empty = state {
            $0.numbered = 0
            $0.hasItems = false
        }
        #expect(footer(empty, []).hints == ["⇥ Windows"])
    }
}
