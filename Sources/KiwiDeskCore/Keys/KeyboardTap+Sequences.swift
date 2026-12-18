import AppKit
import os

/// The open sequence's pass-or-swallow trace (#3382), one line per
/// key-down a sequence decides. `privacy: .public`, or macOS
/// redacts every line (#951). It logs a key the router answers
/// with more than `.pass`, which it does only while a sequence is
/// open or opening, never ordinary typing, and never a repeat.
/// A line says what was decided, never the key code (#3936).
let sequenceLog = Logger(subsystem: KiwiLog.subsystem, category: "keys")

/// The `.sequences` consumer's tap-thread state (#1871): the router
/// and the decisions the main actor has yet to take.
struct SequenceTapState: Sendable {
    var router = KeySequenceRouter()
    var waiting: [KeySequenceDecision] = []
    /// The epoch a main close asked for; taken at the next event.
    var closeRequested: UInt64?
    var generation: UInt64 = 0

    /// New rows: the open sequence closes, and nothing decided over
    /// the old rows is left to drain.
    mutating func reset(_ rows: KeyboardTapRows) {
        router.setSequences(rows.sequences, passing: rows.sequencePassing)
        if !rows.sequences.isEmpty {
            let open = rows.sequencePassing.staysOpen
                .compactMap { $0.comboString() }.joined(separator: " ")
            let closing = rows.sequencePassing.closes
                .compactMap { $0.comboString() }.joined(separator: " ")
            let capturing = rows.sequencePassing.captures
                .compactMap { $0.combo.comboString() }
                .joined(separator: " ")
            let line =
                "key sequence: passes open [\(open)] capturing "
                + "[\(capturing)] closing [\(closing)]"
            sequenceLog.log("\(line, privacy: .public)")
        }
        router.scrollKeys = rows.sequenceScrollKeys
        generation = rows.sequenceGeneration
        waiting = []
        closeRequested = nil
    }

    /// Applies a main-actor close, if one is waiting: the sequence
    /// closes, and later decisions carry its epoch. The main actor
    /// has already told the panel, and drops the older ones.
    mutating func takeClose() {
        guard let epoch = closeRequested else { return }
        closeRequested = nil
        router.close()
        generation = epoch
    }

    /// Records a decision the main actor must take; false for one
    /// it need not hear.
    mutating func record(_ outcome: KeySequenceRouter.Outcome) -> Bool {
        switch outcome {
        case .pass, .repeated, .passed(closing: false): return false
        default: break
        }
        waiting.append(
            KeySequenceDecision(
                outcome: outcome,
                progress: router.progress,
                generation: generation
            )
        )
        return true
    }
}

/// The `.sequences` consumer (#1871): the open-or-closed state is
/// decided here, on the tap's thread, from the key-downs the tap
/// itself sees, so no key after a leader reaches the front app. The
/// main actor hears each decision through `fire(sequenceFireID)`.
extension KeyboardTap {
    /// The id that asks the main actor to drain the decisions.
    static let sequenceFireID: UInt32 = .max
    /// KiwiHub's chords, side rows in the leaders' range: they go
    /// through `fire`, never `fireOrOpen`. A further reserved id
    /// joins here, counting down.
    static let kiwiHubFollowID: UInt32 = .max - 1
    static let kiwiHubBackID: UInt32 = .max - 2
    /// Its repeats, which step as ⇧⌥⇥'s do in the panel.
    static let kiwiHubBackRepeatID: UInt32 = .max - 3
    /// Tap-leader rows ride `.modifierTaps` under ids from here up,
    /// the sequence's index added.
    static let leaderBase: UInt32 = 0xF000_0000

    static func leaderID(_ index: Int) -> UInt32 {
        leaderBase + UInt32(index)
    }

    /// Whether `event` is the consumer's to swallow: a leader, and
    /// every key-down while a sequence is open save a macOS shortcut
    /// it lets through (#3173). A mouse-down passes, and the router
    /// decides whether it closes an open one (#3412); this is the one
    /// door a click closes by.
    func sequenceEvent(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let code = UInt32(event.getIntegerValueField(.keyboardEventKeycode))
        let held = HotkeyModifiers.held(by: event.flags)
        let isRepeat =
            event.getIntegerValueField(.keyboardEventAutorepeat) != 0
        let now = clock()
        let (swallow, heard, decided, kept) = sequenceState.withLock {
            state -> (Bool, Bool, KeySequenceRouter.Outcome?, Bool) in
            state.takeClose()
            var swallow = false
            var decided: KeySequenceRouter.Outcome?
            var kept = false
            switch type {
            case .keyDown:
                let outcome = state.router.press(
                    keyCode: code,
                    held: held,
                    isRepeat: isRepeat,
                    now: now
                )
                swallow = outcome.swallows
                // A held key's repeats are left out of the trace.
                if outcome != .pass, outcome != .repeated {
                    decided = outcome
                }
                _ = state.record(outcome)
            case .leftMouseDown, .rightMouseDown, .otherMouseDown:
                let wasOpen = state.router.isOpen
                _ = state.record(state.router.mouseDown(at: now))
                kept = wasOpen && state.router.isOpen
            default:
                break
            }
            return (swallow, !state.waiting.isEmpty, decided, kept)
        }
        if let decided {
            sequenceLog.log("\(Self.trace(decided), privacy: .public)")
        }
        if kept {
            sequenceLog.log("key sequence: click kept by a capture")
        }
        if heard { fire(Self.sequenceFireID) }
        return swallow
    }

    /// The trace line for a decided key. Takes the outcome alone, so
    /// the line holds no key code or modifiers (#3936), and leaves
    /// out a payload that names the key or its row.
    static func trace(_ outcome: KeySequenceRouter.Outcome) -> String {
        let name =
            switch outcome {
            case .fired: "fired"
            case .scroll: "scroll"
            case .pass, .stepped, .back, .closed, .unbound, .repeated,
                .passed:
                "\(outcome)"
            }
        return "key sequence: \(name) -> "
            + (outcome.swallows ? "swallow" : "pass")
    }

    /// `.modifierTaps` fires `id`, or opens the sequence a tap leader
    /// names, on the thread that decided it.
    func fireOrOpen(_ id: UInt32) {
        guard id >= Self.leaderBase, id != Self.sequenceFireID else {
            fire(id)
            return
        }
        let heard = sequenceState.withLock {
            $0.takeClose()
            _ = $0.record($0.router.openLeader(Int(id - Self.leaderBase)))
            return !$0.waiting.isEmpty
        }
        if heard { fire(Self.sequenceFireID) }
    }

    /// Closes an open sequence after the tap was off.
    func closeSequenceAfterGap() {
        let heard = sequenceState.withLock { state -> Bool in
            guard state.router.isOpen else { return false }
            state.router.close()
            return state.record(.closed)
        }
        if heard { fire(Self.sequenceFireID) }
    }

    func drainSequenceDecisions() -> [KeySequenceDecision] {
        sequenceState.withLock { state in
            defer { state.waiting = [] }
            return state.waiting
        }
    }

    func requestSequenceClose(generation: UInt64) {
        sequenceState.withLock { $0.closeRequested = generation }
    }
}
