import Foundation

/// The Hyper key's layer (#1870): the remapped key arrives as
/// F18, a Carbon hotkey on F18 hears its press and release, and
/// the layer's `hyper+…` combos are registered BARE only while
/// it is held. No keyboard tap.
struct HyperLayer {
    /// The active layer's rows, registered on each press.
    var rows: [(KeyCombo, Int32)] = []
    /// The F18 registrations. They outlive a layer change: a
    /// re-activation mid-hold must not lose the release.
    var triggerIDs: Set<UInt32> = []
    /// The bare registrations of the current hold.
    var heldIDs: [UInt32] = []
    /// The hold's one store, which the taps read off main (#3407).
    let hold = HyperHold()
    var isHeld: Bool {
        get { hold.isHeld }
        nonmutating set { hold.isHeld = newValue }
    }
    /// A resolved gesture key holds Hyper: a press has work even
    /// with no Hyper shortcut (#2480, #3407).
    var gestureBound = false
    /// The last `hyperHasShortcuts` reported (#2480).
    var hadShortcuts = false
    /// Cancels the watchdog of the current hold.
    var cancelWatchdog: (() -> Void)?

    /// A hold past this ends as if released and is logged — a
    /// stuck layer would swallow its keys system-wide.
    static let maxHoldSeconds: TimeInterval = 30

    /// Every set of the four modifiers, the empty one first:
    /// Hyper combines with any of them (#1870), so the key arrives
    /// whichever are already down.
    static let triggerMasks: [HotkeyModifiers] = (0..<16).map { bits in
        var mask: HotkeyModifiers = []
        if bits & 1 != 0 { mask.insert(.command) }
        if bits & 2 != 0 { mask.insert(.option) }
        if bits & 4 != 0 { mask.insert(.control) }
        if bits & 8 != 0 { mask.insert(.shift) }
        return mask
    }
}

/// What became of the Hyper key's hold (#3964). A watchdog or a
/// suspend ends one with the key still down: only `letGo`, always
/// after an `ended` if one was owed, is the key coming up.
public enum HyperPhase: Sendable {
    case held, ended, letGo
}

extension KeybindingManager {
    /// Takes the active layer's Hyper rows at the end of every
    /// `activate`. A registrar with no release channel arms
    /// nothing: a held layer that never hears its release
    /// swallows its keys. The trigger arms with no rows too, or
    /// F18 reaches the frontmost app and beeps (#2480).
    func armHyper(_ rows: [(KeyCombo, Int32)]) {
        hyper.rows = rows
        guard hyperEnabled else {
            disarmHyperTrigger()
            return
        }
        guard holdGlide.releaseCapable else {
            activationFailures.formUnion(rows.map(\.0))
            if !rows.isEmpty {
                onLog("hyper: registrar reports no releases")
            }
            return
        }
        if hyper.triggerIDs.isEmpty { registerHyperTrigger() }
        if hyper.triggerIDs.isEmpty {
            activationFailures.formUnion(rows.map(\.0))
            onLog("hyper: could not register the Hyper key")
        } else if hyper.isHeld {
            registerHeldRows()
        }
    }

    /// The `deactivate` half: the held bare keys go (their refs
    /// may be released), the trigger stays unless Hyper is off or
    /// the hotkeys are suspended for the recorder — which hears F18
    /// only because the suspend disarms it (#2414).
    func dropHyperRows() {
        unregisterHeldRows()
        hyper.rows = []
        if isSuspended || !hyperEnabled { disarmHyperTrigger() }
    }

    /// Whether Hyper has anything to do — what the Settings caption
    /// reads (#2480): a resolved gesture key holding it (#3407), or
    /// a shortcut of the active layer, read off the layer so a
    /// recorder's suspend, which drops the registered rows, moves
    /// nothing. The bare-press cue reads the registered rows
    /// instead, with the same gesture term.
    public var hyperHasShortcuts: Bool {
        hyper.gestureBound
            || answeredBindings(for: currentLayer).keys.contains {
                $0.modifiers.contains(.hyper)
            }
    }

    /// The hold the gesture taps read (#3407).
    public var hyperHold: HyperHold { hyper.hold }

    /// Whether a resolved gesture key holds Hyper; written by
    /// `KiwiCore.applyGestures` alone.
    func setHyperGestureBound(_ bound: Bool) {
        hyper.gestureBound = bound
        noteHyperShortcuts()
    }

    /// Reports a flip of `hyperHasShortcuts` once per change.
    func noteHyperShortcuts() {
        let now = hyperHasShortcuts
        guard now != hyper.hadShortcuts else { return }
        hyper.hadShortcuts = now
        onHyperShortcutsChange()
    }

    func disarmHyperTrigger() {
        hyperReleased()
        for id in hyper.triggerIDs { registrar.unregister(id: id) }
        hyper.triggerIDs = []
    }

    /// Hears every release: the trigger's ends the hold, any other
    /// goes to the glide (#1056).
    func routeRelease(id: UInt32) {
        if hyper.triggerIDs.contains(id) {
            hyperReleased()
            onHyper(.letGo)
        } else {
            holdGlide.released(id: id)
        }
    }

    func hyperPressed() {
        guard !hyper.isHeld, !isSuspended else { return }
        // Once per hold: key repeat never re-enters past the guard.
        if hyper.rows.isEmpty, !hyper.gestureBound { onBareHyper() }
        hyper.isHeld = true
        registerHeldRows()
        onHyper(.held)
        hyper.cancelWatchdog = hyperSchedule(HyperLayer.maxHoldSeconds) {
            [weak self] in
            guard let self, hyper.isHeld else { return }
            onLog("hyper: held past its bound, released")
            hyperReleased()
        }
    }

    func hyperReleased() {
        guard hyper.isHeld else { return }
        hyper.isHeld = false
        hyper.cancelWatchdog?()
        hyper.cancelWatchdog = nil
        unregisterHeldRows()
        onHyper(.ended)
    }

    private func registerHyperTrigger() {
        for mask in HyperLayer.triggerMasks {
            let id = registrar.register(
                keyCode: HyperSourceKey.triggerKeyCode,
                modifiers: mask
            ) { [weak self] in
                self?.hyperPressed()
            }
            if let id { hyper.triggerIDs.insert(id) }
        }
    }

    private func registerHeldRows() {
        unregisterHeldRows()
        let before = Set(activeBindings.keys)
        for (combo, ref) in hyper.rows {
            if !registerPhysical(
                code: combo.keyCode,
                combo: combo,
                ref: ref
            ) {
                onLog("hyper: could not register a Hyper shortcut")
            }
            if let twin = KeypadKeys.keypadTwin(of: combo.keyCode) {
                _ = registerPhysical(code: twin, combo: combo, ref: ref)
            }
        }
        hyper.heldIDs = activeBindings.keys.filter {
            !before.contains($0)
        }
    }

    /// The bare keys vanish, so their own releases never come:
    /// end a glide on one here, as a release would.
    private func unregisterHeldRows() {
        for id in hyper.heldIDs {
            holdGlide.released(id: id)
            registrar.unregister(id: id)
            activeBindings[id] = nil
        }
        hyper.heldIDs = []
    }
}
