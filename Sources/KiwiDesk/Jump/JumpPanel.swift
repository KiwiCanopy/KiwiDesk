import AppKit
import KiwiDeskCore
import os

/// Jump to window's key window (#1875). Borderless, so it opts
/// into key status and answers File ▸ Close itself (#1533). The
/// panel's keys are read here, ahead of the search field: an
/// arrow, Return or a ⌘ digit never reaches the field's editor,
/// and every other press types into it — save while an input
/// method composes, when every key is the composition's.
final class JumpPanel: NSPanel {
    var onCancel: () -> Void = {}
    /// A key press, and whether it is the key held down (#2897).
    var onKey: (JumpKey, _ repeated: Bool) -> Void = { _, _ in }
    var onModifiers: (NSEvent.ModifierFlags) -> Void = { _ in }
    /// A mouse button went down on the panel.
    var onMouseDown: () -> Void = {}
    /// Whether a press under these modifiers came after the let-go
    /// that is about to pick (`JumpRelease.isLate`, #3964).
    var isLate: (NSEvent.ModifierFlags, Bool) -> Bool = { _, _ in false }
    /// The scope the keys are read for (#2229).
    var scope: () -> JumpScope = { .windows }
    /// Whether the field names a profile, so only ↩, Esc and ⇥
    /// are the panel's keys (#2359).
    var naming: () -> Bool = { false }
    /// Lua's alternatives to the navigation keys, read per press
    /// so a `kiwihub.set_key` takes effect at once (#2600).
    var keys: () -> KiwiHubKeys = { KiwiHubKeys() }
    /// The Windows side's back key, the last-app opener's chord
    /// with ⇧ (`JumpKey.back(of:)`, #3135); nil where none.
    var back: () -> KeyCombo? = { nil }
    /// Whether ⌘← and ⌘→ step the overview's lineups (#4229).
    var lineups: () -> Bool = { false }
    /// Whether ⌘Z brings a deleted clipboard item back (#4167).
    var undoes: () -> Bool = { false }
    /// The modifiers a pick reads: those held, less any still held
    /// from the opener (`JumpModel.pickModifiers`, #3168).
    var pickModifiers: (NSEvent.ModifierFlags) -> NSEvent.ModifierFlags = {
        $0
    }
    /// The key's letter with ⌘ alone applied, read from the live
    /// keyboard layout (`JumpKey.letter(of:commandOnly:)`).
    var commandLetter: (NSEvent) -> String? = {
        $0.characters(byApplyingModifiers: .command)
    }
    /// The back key, or a lineup step, was pressed with these
    /// modifiers held: ↩ under them then picks (#3168, #4229).
    var onStepChord: (NSEvent.ModifierFlags) -> Void = { _ in }
    /// Whether the close has begun: a click then lands on nothing,
    /// a double click's second press included (#3209).
    var leaving: () -> Bool = { false }

    override var canBecomeKey: Bool { true }

    #if DEBUG
        /// Tests only: a headless panel is never key. Production
        /// must not read this.
        var keyedForTesting: Bool?
    #endif

    /// Whether the panel holds the keyboard now.
    private var holdsKeys: Bool {
        #if DEBUG
            if let keyedForTesting { return keyedForTesting }
        #endif
        return isKeyWindow
    }

    /// While key, a ⌘ chord is the panel's own first; then the File
    /// and Edit chords are handed on (⌘W's Close, #1533, the edit
    /// chords); any other chord a KiwiDesk menu holds is swallowed,
    /// which AppKit would otherwise offer those menus — so ⌘Q, ⌘H
    /// or ⌘, never quits, hides or opens KiwiDesk (owner ruling
    /// 2026-10-13, #2246): on Windows and Spaces ⌘Q, ⌘H, ⌘W and
    /// ⌘M are the selection's (#3951).
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard holdsKeys, event.type == .keyDown,
            event.modifierFlags.contains(.command)
        else { return super.performKeyEquivalent(with: event) }
        if isLate(event.modifierFlags, true) { return true }
        if !composing, let key = key(for: event) {
            onKey(key, event.isARepeat)
            return true
        }
        return super.performKeyEquivalent(with: event)
            || MainMenu.performPanelChord(event)
            || MainMenu.holdsChord(event)
    }

    override func cancelOperation(_ sender: Any?) {
        onKey(.escape, false)
    }

    /// ⌘W on View and Shortcuts closes like Esc on an empty field.
    override func performClose(_ sender: Any?) {
        onCancel()
    }

    override func validateUserInterfaceItem(
        _ item: any NSValidatedUserInterfaceItem
    ) -> Bool {
        if item.action == #selector(NSWindow.performClose(_:)) {
            return true
        }
        return super.validateUserInterfaceItem(item)
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .flagsChanged:
            onModifiers(event.modifierFlags)
        case .keyDown:
            let key = composing ? nil : key(for: event)
            if isLate(event.modifierFlags, key != nil) { return }
            if let key {
                onKey(key, event.isARepeat)
                return
            }
        case .leftMouseDown, .leftMouseUp, .leftMouseDragged,
            .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp:
            if leaving() {
                if event.type == .leftMouseDown {
                    jumpLog.log("KiwiDesk: jump press while leaving")
                }
                return
            }
            switch event.type {
            case .leftMouseDown, .rightMouseDown, .otherMouseDown:
                onMouseDown()
            default: break
            }
        default:
            break
        }
        super.sendEvent(event)
    }

    /// Whether the field's editor holds marked text: Return then
    /// commits it, Esc cancels it and the arrows pick a candidate.
    var composing: Bool {
        (firstResponder as? NSTextInputClient)?.hasMarkedText() == true
    }
}

extension JumpPanel {
    /// What `event` means: a pick reads `pickModifiers`, so ↩ under
    /// the ⌥ still held from ⌥⇥ jumps rather than swaps, and so do
    /// the built-in ← →, which Lua cannot bind; every
    /// other key reads all the event's modifiers (#3168). The
    /// Windows back chord latches its own modifiers.
    func key(for event: NSEvent) -> JumpKey? {
        let flags = event.modifierFlags
        // The opener's ⌘ still held counts, as in macOS's switcher;
        // another modifier still held from it does not (#3951).
        if let act = JumpKey.act(
            letter: JumpKey.letter(
                of: event,
                commandOnly: commandLetter
            ),
            modifiers: pickModifiers(flags).union(
                flags.intersection(.command)
            ),
            scope: scope(),
            naming: naming()
        ) {
            return act
        }
        if scope() == .clipboard,
            let key = JumpKey.clipboard(
                letter: JumpKey.letter(
                    of: event,
                    commandOnly: commandLetter
                ),
                modifiers: pickModifiers(flags).union(
                    flags.intersection(.command)
                ),
                undoes: undoes()
            )
        {
            return key
        }
        // As for ⌘Q: ⌘ still held steps on, another stale one is let
        // go (#4229).
        if let lineup = key(
            event.keyCode,
            pickModifiers(flags).union(flags.intersection(.command))
        ), lineup.readsHeldCommand(on: scope()) {
            if case .stepLineup = lineup { onStepChord(flags) }
            return lineup
        }
        let full = key(event.keyCode, flags)
        // The back chord is matched first, as `JumpKey.of` does.
        if full == .side(-1),
            JumpKey.isBack(
                keyCode: event.keyCode,
                modifiers: flags,
                scope: scope(),
                back: back()
            )
        {
            onStepChord(flags)
            return full
        }
        let fresh = pickModifiers(flags)
        guard fresh != flags, let latched = key(event.keyCode, fresh)
        else { return full }
        // Esc closes under the opener's keys too (#3964).
        if latched.picks || latched == .escape { return latched }
        // The built-in ← → under the ⌥ still held from ⌥⇥ move as
        // ↑ ↓ do; a Lua side key is not latched.
        if JumpKey.isSideArrow(event.keyCode), case .side = latched {
            return latched
        }
        return full
    }

    private func key(
        _ keyCode: UInt16,
        _ flags: NSEvent.ModifierFlags
    ) -> JumpKey? {
        JumpKey.of(
            keyCode: keyCode,
            modifiers: flags,
            scope: scope(),
            naming: naming(),
            keys: keys(),
            back: back(),
            lineups: lineups()
        )
    }
}
