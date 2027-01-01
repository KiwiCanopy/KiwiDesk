import AppKit
import KiwiDeskCore

/// The modifiers the last-app shortcut was pressed with, which pick
/// once all of them are let go (#3964).
struct JumpRelease: Equatable {
    /// The shortcut as it was pressed.
    let combo: KeyCombo
    /// ⌃⌥⇧⌘ of the shortcut, as a key event names them.
    let keys: NSEvent.ModifierFlags
    /// Whether the shortcut waits for KiwiDesk's own Hyper, which no
    /// event flag spells (#1870): until the key is let go, not until
    /// its hold ends.
    private(set) var hyper: Bool
    /// All of them have been let go; the pick lands a beat later.
    var letGo = false
    /// An arrow key chose the selected row, which the let-go then
    /// takes whatever it is (`JumpList.passedOver`).
    var chose = false

    /// nil where nothing stays held: a bare key, a modifier tap, or
    /// no chord at all.
    init?(_ combo: KeyCombo?) {
        guard let combo, !combo.isTap else { return nil }
        let modifiers = combo.modifiers.unsided
        guard !modifiers.isEmpty else { return nil }
        self.combo = combo
        keys = NSEvent.ModifierFlags(
            rawValue: UInt(modifiers.eventFlags.rawValue)
        )
        hyper = modifiers.contains(.hyper)
    }

    /// The same keys as the footer draws them.
    @MainActor var glyphs: String {
        ChordGlyphs.modifiers(combo.modifiers.unsided)
    }

    /// Whether any of them is still down. A ⇧ added to step back is
    /// none of them.
    func isHeld(_ flags: NSEvent.ModifierFlags) -> Bool {
        hyper || !flags.isDisjoint(with: keys)
    }

    /// Hyper's key went down again or came up, the pick not yet due.
    mutating func noteHyper(down: Bool) {
        guard !letGo else { return }
        hyper = down && combo.modifiers.unsided.contains(.hyper)
    }

    /// Whether a key under `flags` came after the let-go, so it was
    /// meant for the window KiwiHub goes to. A key pressed before it
    /// carries its modifiers still; under Hyper, which no flag shows,
    /// KiwiHub's own keys count as before it.
    func isLate(_ flags: NSEvent.ModifierFlags, isKey: Bool) -> Bool {
        guard letGo, flags.isDisjoint(with: keys) else { return false }
        return !(isKey && combo.modifiers.unsided.contains(.hyper))
    }
}

/// What KiwiHub knows of the keys held since it opened (#3964).
struct JumpHold: Equatable {
    /// The chord that opened it, kept after `release` is gone; nil
    /// for a modifier tap, which has no back form.
    private(set) var pressed: KeyCombo?
    /// The keys that pick as they are let go; nil: stays open.
    var release: JumpRelease?
    /// Whether Hyper's own keys answer now, which the footer reads.
    var hyperHeld = false

    init(pressed: KeyCombo? = nil, hyperHeld: Bool = false) {
        self.pressed = pressed?.isTap == true ? nil : pressed
        self.hyperHeld = hyperHeld
    }
}

extension JumpModel {
    var release: JumpRelease? {
        get { hold.release }
        set { if hold.release != newValue { hold.release = newValue } }
    }

    /// Whether `flags` let go of the last of the shortcut's keys: true
    /// once, and `landRelease` then picks.
    func noteRelease(_ flags: NSEvent.ModifierFlags) -> Bool {
        guard !leaving, let release, !release.letGo,
            !release.isHeld(flags)
        else { return false }
        self.release?.letGo = true
        return true
    }

    /// Whether letting go now passes the selected row over.
    var releasePasses: Bool {
        release?.chose == false && list.passedOver
    }

    /// Does what ↩ does, whatever else is held; with nothing selected,
    /// or a row it passes over, KiwiHub closes. A step that kept it
    /// open meanwhile wins.
    func landRelease() {
        guard !leaving, release?.letGo == true else { return }
        let passes = releasePasses
        stayOpen()
        guard let index = list.selection, !passes else { return onClose() }
        pick(index, .jump)
    }

    /// From here on letting go does nothing and ↩ picks.
    func stayOpen() {
        guard release != nil else { return }
        release = nil
        // A key of the shortcut pressed again counts from here on.
        readPickModifiers()
    }

    /// Says a refusal. The panel stays for the user to read it.
    func noteRefusal(_ spoken: String) {
        stayOpen()
        onRefuse(spoken)
    }
}

extension JumpKey {
    /// Whether the key does something a let-go would undo or overtake,
    /// KiwiHub left open. Moving the selection is not that; a side
    /// switch and a refusal say so at their own doors.
    var keepsOpen: Bool {
        switch self {
        case .act, .keep, .openSpace, .leaveSpace, .pickUp, .clipboard: true
        case .step, .page, .side, .pick, .swapHere, .quick, .quickSwap,
            .dead, .escape, .stepScope, .settings, .swallow, .newWindow,
            .follow, .followLineup, .quickLineup, .stepLineup:
            false
        }
    }
}
