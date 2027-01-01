import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// ⌘Q, ⌘H and ⌘W as KiwiHub reads them (#3951): ⌘ alone, by the
/// letter typed, on Windows and Spaces only.
@Suite("KiwiHub quit, hide and close keys (#3951)")
@MainActor
struct JumpActKeyTests {
    private func press(
        _ letter: String,
        _ code: UInt16,
        _ flags: NSEvent.ModifierFlags = .command,
        typed: String? = nil
    ) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: typed ?? letter,
            charactersIgnoringModifiers: letter,
            isARepeat: false,
            keyCode: code
        )!
    }

    private func panel(_ scope: JumpScope) -> JumpPanel {
        let panel = JumpPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        panel.scope = { scope }
        return panel
    }

    @Test("the four act on Windows and Spaces, ⌘ alone held")
    func scopes() {
        for scope in JumpScope.allCases {
            let panel = panel(scope)
            let acts = scope == .windows || scope == .spaces
            #expect(
                panel.key(for: press("q", 12)) == (acts ? .act(.quit) : nil)
            )
            #expect(
                panel.key(for: press("h", 4)) == (acts ? .act(.hide) : nil)
            )
            #expect(
                panel.key(for: press("w", 13)) == (acts ? .act(.close) : nil)
            )
            #expect(
                panel.key(for: press("m", 46))
                    == (acts ? .act(.minimize) : nil)
            )
            for extra in [
                NSEvent.ModifierFlags.shift, .option, .control,
            ] {
                let key = panel.key(for: press("q", 12, [.command, extra]))
                #expect(key != .act(.quit))
            }
        }
    }

    /// ⌘⇥ leaves ⌘ down as KiwiHub opens (owner, 2026-12-17).
    @Test("the opener's ⌘ still held counts")
    func heldFromTheOpener() {
        let panel = panel(.windows)
        panel.pickModifiers = { $0.subtracting(.command) }
        #expect(panel.key(for: press("q", 12)) == .act(.quit))
    }

    /// ⌥⇥ leaves ⌥ down, which types ∑ on the W key (#3951); the
    /// ⌘-alone read is injected, so the host's layout plays no part.
    @Test("the opener's ⌥ still held does not change the letter")
    func optionFromTheOpener() {
        let panel = panel(.windows)
        panel.pickModifiers = { $0.subtracting(.option) }
        var asked = 0
        panel.commandLetter = { _ in
            asked += 1
            return "w"
        }
        let press = press("w", 13, [.command, .option], typed: "∑")
        #expect(panel.key(for: press) == .act(.close))
        #expect(asked == 1)
        #expect(panel.key(for: self.press("w", 13)) == .act(.close))
        #expect(asked == 1)
    }

    /// A French keyboard types A on the Q key and Q on the A key.
    @Test("the typed letter decides, not the key's place")
    func typedLetter() {
        let panel = panel(.windows)
        #expect(panel.key(for: press("a", 12)) != .act(.quit))
        #expect(panel.key(for: press("q", 0)) == .act(.quit))
    }
}
