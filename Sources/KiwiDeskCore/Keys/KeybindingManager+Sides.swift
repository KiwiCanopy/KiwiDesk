import Foundation

/// What the keyboard tap last did (#2601, #1872), for the sides
/// row, which narrates it while the switch is on (#96). A refused
/// tap's modifier-tap rows are told through `activationFailures`.
public enum SideTapStatus: Equatable, Sendable {
    /// No row needs the tap.
    case off
    case running
    /// macOS refused the tap, which a missing Accessibility grant
    /// looks like; its chords fall back to Carbon either-side. A
    /// tap macOS disabled as slow turns itself back on, so this is
    /// the one trouble the Settings row narrates.
    case refused
}

/// The keyboard tap's rows for KeybindingManager, as
/// `KeyboardTapArming` sorts them (#3278): every either-side
/// shortcut stays a Carbon hotkey, only the chords a sided shortcut
/// or leader names move to the tap while the switch is on (#2601),
/// and every modifier tap rides it (#1872).
extension KeybindingManager {
    /// Hands the keyboard tap its rows per consumer, building it
    /// with `.pressStamp` and rebuilding it when the set of
    /// consumers changes. False where rows wanted a tap macOS
    /// refused.
    func armKeyboardTap(
        _ arming: KeyboardTapArming<Int32, KeySequence>
    ) -> Bool {
        // A press already on its way keeps its id over a re-arm.
        reusableTapIDs = tapBindings
        defer { reusableTapIDs = [:] }
        tapBindings = [:]
        sequenceGeneration &+= 1
        answeredChords = nil
        let sequences = arming.leaders.map(\.1)
        let rows = KeyboardTapRows(
            sides: sideTapRows(arming.sides) + followRows()
                + backRows() + recordRows(),
            taps: arming.rows(for: .modifierTaps).map { combo, armed in
                switch armed {
                case .row(let ref):
                    ModifierTapRow(
                        combo: combo,
                        id: liveTapID(combo, ref),
                        opensKiwiHubSide: kiwiHubSideRefs.contains(ref)
                    )
                // A tap leader is detected as any tap is (#1871).
                case .leader(let index, _):
                    ModifierTapRow(
                        combo: combo,
                        id: KeyboardTap.leaderID(index)
                    )
                }
            },
            sequences: sequences,
            sequencePassing: sequences.isEmpty
                ? .none : .of(systemChords()),
            sequenceScrollKeys: sequenceScrollKeys,
            sequenceGeneration: sequenceGeneration
        )
        // Rows decide the status; `.pressStamp` always rides along,
        // so the tap runs with no row (#3914, owner 2026-12-14).
        let rowConsumers = rows.consumers
        let wanted = rowConsumers.union(KeyboardTapConsumer.alwaysLive)
        guard tapRefusal != .rows,
            !(rowConsumers.isEmpty && tapRefusal == .stamp)
        else {
            tapBindings = [:]
            dropKeyboardTap()
            sideTapStatus = rowConsumers.isEmpty ? .off : .refused
            return rowConsumers.isEmpty
        }
        if keyboardTap?.consumers != wanted {
            dropKeyboardTap()
            keyboardTap = makeKeyboardTap(
                wanted,
                { [weak self] id in
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated { self?.tapFire(id) }
                    }
                },
                { [weak self] line in
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated { self?.onLog(line) }
                    }
                }
            )
            keyboardTap?.holdTaps(modifierTapHold)
            keyboardTap?.applyStampGate()
            onLog(
                keyboardTap == nil
                    ? "keyboard tap: refused by macOS (Accessibility?)"
                    : "keyboard tap: installed"
            )
        }
        guard let keyboardTap else {
            // A rowless refusal holds only while no row wants the tap.
            tapRefusal = rowConsumers.isEmpty ? .stamp : .rows
            tapBindings = [:]
            sideTapStatus = rowConsumers.isEmpty ? .off : .refused
            return rowConsumers.isEmpty
        }
        tapRefusal = nil
        keyboardTap.setRows(rows)
        sideTapStatus = rowConsumers.isEmpty ? .off : .running
        return true
    }

    private func dropKeyboardTap() {
        keyboardTap?.stop()
        keyboardTap = nil
    }

    /// The side rows, a keypad digit with its number-row twin
    /// (#1074). With sides not told apart, a sided row on a
    /// `MacOSChords` chord answers either side, as Carbon would.
    private func sideTapRows(_ rows: [(KeyCombo, Int32)]) -> [SideTapRow] {
        rows.flatMap { combo, ref in
            var codes = [combo.keyCode]
            if let twin = KeypadKeys.keypadTwin(of: combo.keyCode) {
                codes.append(twin)
            }
            return codes.map {
                SideTapRow(
                    keyCode: $0,
                    modifiers: modifierSides
                        ? combo.modifiers : combo.modifiers.unsided,
                    id: liveTapID(combo, ref)
                )
            }
        }
    }

    private func liveTapID(_ combo: KeyCombo, _ ref: Int32) -> UInt32 {
        let held = reusableTapIDs.first {
            $0.value.ref == ref && $0.value.combo == combo
        }
        let id = held?.key ?? freshTapID()
        tapBindings[id] = LiveBinding(ref: ref, combo: combo)
        return id
    }

    func freshTapID() -> UInt32 {
        nextTapID &+= 1
        // Ids from `KeyboardTap.leaderBase` up are the sequences'.
        if nextTapID >= KeyboardTap.leaderBase { nextTapID = 1 }
        return nextTapID
    }

    /// Arms the tap again over the current layer, its Carbon rows
    /// left alone. A tap refused now goes through `activate`, whose
    /// Carbon fallback the side rows need.
    func rearmKeyboardTap() {
        guard !isSuspended, tapRefusal != .rows else { return }
        let layer = currentLayer
        // New rows close the tap's open sequence; the panel follows.
        noteSequenceClosed()
        if spotlightMoved
            || !armKeyboardTap(arming(orderedRows(layer), layer: layer))
        {
            activate(layer)
        }
    }

    /// Opens or closes the stamp's gate (`KeyStampGate`); the tap
    /// follows only a change.
    func setKeyStampGate(open: Bool) {
        guard keyPressStamp.setGate(open) else { return }
        keyboardTap?.applyStampGate()
    }

    /// The last key press the tap or a fired binding stamped, nil
    /// before one (#3914, #3919), read on the clock it is noted on.
    func lastKeyPress() -> KeyPressStamp.Reading? {
        keyPressStamp.reading(now: pressClock())
    }

    /// Asks macOS for the tap again — at `KiwiCore.start()`, the
    /// door a granted Accessibility comes through — and takes back
    /// what `yieldMacOSChords` handed over, on a new tap, since a
    /// lost grant may have ended the old one.
    func retryKeyboardTap() {
        guard tapRefusal != nil || macOSChords.yielded else { return }
        if macOSChords.yielded { dropKeyboardTap() }
        macOSChords.yielded = false
        tapRefusal = nil
        activate(currentLayer)
    }

    /// A press or tap the keyboard tap answered: fires the binding
    /// as a Carbon press does, with no hold glide, since the tap
    /// reports no release.
    func tapFire(_ id: UInt32) {
        if id == KeyboardTap.sequenceFireID {
            keyboardTap?.drainSequenceDecisions().forEach(sequenceDecided)
            return
        }
        if id == KeyboardTap.kiwiHubFollowID {
            if modifierTapHold.takesFollowChord { onKiwiHubFollow() }
            return
        }
        let repeated = id == KeyboardTap.kiwiHubBackRepeatID
        if repeated || id == KeyboardTap.kiwiHubBackID {
            if macOSChords.back != nil { onKiwiHubBack(repeated) }
            return
        }
        if let chord = macOSChords.recording[id] {
            macOSChords.recorder?(chord)
            return
        }
        guard !isSuspended, let live = tapBindings[id] else { return }
        pressFire(ref: live.ref, combo: live.combo, id: nil)
    }
}

extension KeybindingManager {
    /// Whether macOS refused the tap, for rows or for the stamp
    /// alone: a row the tap would answer is Carbon's (#3136).
    public var tapIsRefused: Bool { tapRefusal != nil }

    /// Releases one binding's ref and its KiwiHub marks, since
    /// Lua reuses a freed ref for the next binding (#1229).
    func releaseBinding(_ ref: Int32) {
        lua?.release(ref: ref)
        kiwiHubSideRefs.remove(ref)
        kiwiHubDoors.refs[ref] = nil
    }
}

/// What a refused keyboard tap holds back until the grant's door or
/// the sides switch asks again (#3914).
enum KeyboardTapRefusal {
    /// The rows' tap: nothing asks until then.
    case rows
    /// The rowless stamp tap: a row still asks.
    case stamp
}
