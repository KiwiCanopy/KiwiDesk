import AppKit
import KiwiDeskCore

/// The two readings of the held keys a footer hint takes (#3677):
/// a pick hint the latched set its key reads, Tab and the opener
/// the keys held now. A line fits on every pair of them.
extension JumpFooter {
    /// The keys Tab, the opener and its back chord read.
    var now: NSEvent.ModifierFlags { heldNow ?? modifiers }

    /// What `key` presses on this side, read as the panel reads it.
    func press(_ key: UInt16) -> JumpKey? {
        JumpKey.press(on: scope, fresh: modifiers, held: now) {
            read(key, $0)
        }
    }

    /// The keys a "⌘1–`count`" hint names.
    static func digitKeys(_ count: Int = 9) -> [UInt16] {
        JumpKey.digitRows.prefix(max(count, 1)).map { UInt16($0) }
    }

    /// Whether a shortcut takes any of `keys`: a hint that names
    /// several lights only where each of them acts.
    func isTaken(_ keys: [UInt16]) -> Bool { keys.contains(where: isTaken) }

    /// Whether the digits pick through a ⌘ still held from the
    /// opener (#4353).
    var digitsThroughOpener: Bool {
        !naming && !modifiers.contains(.command)
            && JumpKey.number(on: scope, fresh: modifiers, held: now) != nil
    }

    /// The Windows or View digits' hint, lit beside ↩'s where
    /// `digitsThroughOpener`.
    var openerDigits: Int? {
        guard digitsThroughOpener else { return nil }
        switch scope {
        case .windows:
            return isTaken(Self.digitKeys())
                ? nil : WindowsHint.digits.rawValue
        case .view:
            return quickCount == 0 || isTaken(Self.digitKeys(quickCount))
                ? nil : 1
        case .shortcuts, .desktops, .clipboard: return nil
        }
    }

    /// Whether a shortcut takes ⌘ with the letter of `act`, which the
    /// layout places (#3951).
    func isTaken(_ act: JumpAct) -> Bool { isTaken(letter: act.letter) }

    func isTaken(letter: String) -> Bool {
        guard !layer.chords.isEmpty, let code = letterKey(letter),
            let key = UInt16(exactly: code)
        else { return false }
        return isTaken(key)
    }

    /// Whether the opener or its back form lights; the layer takes
    /// only the back key, the opener being a shortcut itself.
    var openerActs: Bool {
        guard openerLit(now) else { return false }
        guard let back = pressedBack(now) else { return true }
        return !isTaken(UInt16(back.keyCode))
    }

    /// Whether a shortcut of the current layer answers `key` under
    /// the keys held now, so its hint stays unlit (#4267).
    func isTaken(_ key: UInt16) -> Bool {
        layer.take(key, under: now)
    }

    /// Whether the side switch lights: Tab steps a side.
    var tabLit: Bool { tabSteps(now) && !isTaken(JumpKey.tab) }

    private func read(
        _ key: UInt16,
        _ held: NSEvent.ModifierFlags
    ) -> JumpKey? {
        JumpKey.of(
            keyCode: key,
            modifiers: held,
            scope: scope,
            naming: naming,
            lineups: stepsLineups
        )
    }

    /// One state a line fits on: what a pick reads, and the keys
    /// held now, raw.
    struct Held: Hashable {
        let latched: UInt
        let now: UInt
    }

    /// Every state the panel draws: ⇧⌥⌘⌃ held now, and each part of
    /// them not latched from the opener.
    static let fittingStates: [Held] = everySet.flatMap { now in
        everySet.filter { now.isSuperset(of: $0) }.map {
            Held(latched: $0.rawValue, now: now.rawValue)
        }
    }

    /// Every set of ⇧⌥⌘⌃.
    static let everySet: [NSEvent.ModifierFlags] = heldStates.flatMap {
        [$0, $0.union(.control)]
    }

    /// This footer in `state`.
    func holding(_ state: Held) -> JumpFooter {
        var footer = self
        footer.modifiers = NSEvent.ModifierFlags(rawValue: state.latched)
        footer.heldNow = NSEvent.ModifierFlags(rawValue: state.now)
        return footer
    }

    /// The first `shown` hints in each state, each distinct line
    /// once.
    func fittingLines(_ shown: Int) -> [[String]] {
        var lines: [[String]] = []
        for state in Self.fittingStates {
            let line = Array(holding(state).hints.prefix(shown))
            if !lines.contains(line) { lines.append(line) }
        }
        return lines
    }

    /// One state per distinct Windows line at `level`.
    func fittingWindows(_ level: Int) -> [Held] {
        var seen: [[String]] = []
        return Self.fittingStates.filter { state in
            let held = NSEvent.ModifierFlags(rawValue: state.latched)
            let line = holding(state).windowsDrawn(held: held, level: level)
            if seen.contains(line) { return false }
            seen.append(line)
            return true
        }
    }
}
