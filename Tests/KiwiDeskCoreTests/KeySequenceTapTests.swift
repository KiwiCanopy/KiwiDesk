import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// How key sequences reach the one keyboard tap (#1871): the
/// `.sequences` consumer is declared first and swallows, a leader
/// never reaches Carbon, a tap leader rides `.modifierTaps`, and the
/// main actor acts on what the tap decided.
@Suite("Key sequence tap", .serialized)
@MainActor
struct KeySequenceTapTests {
    private func rig() -> (KeybindingManager, () -> [FakeKeyboardTap]) {
        let manager = KeybindingManager(registrar: NoopHotkeyRegistrar())
        manager.onLog = { _ in }
        manager.beep = {}
        manager.readSymbolicHotkey = { _ in nil }
        var made: [FakeKeyboardTap] = []
        manager.makeKeyboardTap = { consumers, fire, _ in
            let tap = FakeKeyboardTap(consumers, fire)
            made.append(tap)
            return tap
        }
        return (manager, { made })
    }

    private func sequence(_ leader: String) throws -> KeySequence {
        KeySequence(
            leader: try #require(KeyCombo.parse(leader)),
            stored: leader,
            steps: [
                KeySequence.Key(
                    combo: try #require(KeyCombo.parse("t")),
                    stored: "t",
                    action: .run(ref: 7)
                )
            ]
        )
    }

    @Test("the sequences consumer is first, swallows and hears clicks")
    func consumerShape() {
        #expect(KeyboardTapConsumer.allCases.first == .sequences)
        #expect(KeyboardTapConsumer.sequences.swallows)
        let mask = KeyboardTapConsumer.sequencesMask
        #expect(mask & (1 << CGEventType.keyDown.rawValue) != 0)
        for click in [
            CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown,
        ] {
            #expect(mask & (1 << click.rawValue) != 0)
        }
        #expect(
            KeyboardTapRows(sequences: [
                KeySequence(
                    leader: KeyCombo(keyCode: 49, modifiers: [.control]),
                    stored: "ctrl+space",
                    steps: []
                )
            ]).consumers == [.sequences]
        )
    }

    @Test("a rowless refusal still lets a later sequence ask")
    func rowlessRefusalYieldsToRows() throws {
        let (manager, _) = rig()
        var asked: [Set<KeyboardTapConsumer>] = []
        manager.makeKeyboardTap = { consumers, _, _ in
            asked.append(consumers)
            return nil
        }
        manager.bind(try #require(KeyCombo.parse("cmd+h")), ref: 1)
        #expect(asked == [[.pressStamp]])
        // No row wanted it, so the refusal shows nothing, fails no
        // shortcut, and holds for the next rowless arming.
        #expect(manager.sideTapStatus == .off)
        #expect(manager.activationFailures.isEmpty)
        manager.bind(try #require(KeyCombo.parse("cmd+j")), ref: 2)
        #expect(manager.sideTapStatus == .off)
        #expect(asked.count == 1)
        // The grant's door asks again.
        manager.retryKeyboardTap()
        #expect(asked.count == 2)
        #expect(manager.sideTapStatus == .off)
        #expect(manager.activationFailures.isEmpty)
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        #expect(asked.last == [.sequences, .pressStamp])
    }

    @Test("a defined sequence reaches the tap, its leader not Carbon")
    func reachesTheTap() throws {
        let (manager, taps) = rig()
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        let tap = try #require(taps().last)
        #expect(tap.consumers == [.sequences, .pressStamp])
        #expect(tap.sequences.map(\.stored) == ["ctrl+alt+space"])
        #expect(manager.activeBindings.isEmpty)
    }

    @Test("the manager hands the tap the macOS chords to let through")
    func passChordsReachTheTap() throws {
        let (manager, taps) = rig()
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        let tap = try #require(taps().last)
        let screenshot = try #require(KeyCombo.parse("cmd+shift+3"))
        let selection = try #require(KeyCombo.parse("cmd+shift+4"))
        let spotlight = try #require(KeyCombo.parse("cmd+space"))
        #expect(tap.passing.staysOpen.contains(screenshot))
        #expect(
            tap.passing.captures.contains(
                SequencePassCapture(combo: selection, spentByClick: true)
            )
        )
        #expect(tap.passing.closes.contains(spotlight))
    }

    @Test("new scroll keys reach the tap alone and close nothing")
    func scrollKeysKeepItOpen() throws {
        let (manager, taps) = rig()
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        let tap = try #require(taps().last)
        manager.sequenceOpen = true
        var told: [KeySequenceProgress?] = []
        manager.onSequenceProgress = { told.append($0) }
        let handed = tap.handed
        var keys = KiwiHubKeys()
        keys.down = "ctrl+n"
        manager.sequenceScrollKeys = keys
        #expect(tap.scrollKeys == keys)
        #expect(tap.handed == handed)
        #expect(taps().count == 1)
        #expect(told.isEmpty)
        #expect(manager.sequenceOpen)
    }

    @Test("a tap leader rides the modifier-tap router under its id")
    func tapLeader() throws {
        let (manager, taps) = rig()
        manager.defineSequence(try sequence("cmd+cmd"), in: "default")
        let tap = try #require(taps().last)
        #expect(
            tap.consumers == [.sequences, .modifierTaps, .pressStamp]
        )
        #expect(tap.tapRows.map(\.id) == [KeyboardTap.leaderID(0)])
    }

    @Test("a suspended manager hands the tap no sequence")
    func suspendedHandsNone() throws {
        let (manager, taps) = rig()
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        manager.suspend()
        #expect(taps().last?.sequences.isEmpty == true)
        // A sequence defined while suspended reaches no tap either.
        manager.defineSequence(try sequence("ctrl+alt+k"), in: "default")
        #expect(taps().last?.sequences.isEmpty == true)
    }

    @Test("a refused tap names the leader a failure")
    func refusedTapFails() throws {
        let manager = KeybindingManager(registrar: NoopHotkeyRegistrar())
        manager.onLog = { _ in }
        manager.makeKeyboardTap = { _, _, _ in nil }
        let held = try sequence("ctrl+alt+space")
        manager.defineSequence(held, in: "default")
        #expect(manager.activationFailures.contains(held.leader))
    }

    @Test("decisions drive the panel; an unbound key beeps")
    func decisionsDriveThePanel() throws {
        let (manager, taps) = rig()
        var beeps = 0
        manager.beep = { beeps += 1 }
        var seen: [KeySequenceProgress?] = []
        manager.onSequenceProgress = { seen.append($0) }
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        let tap = try #require(taps().last)
        let open = KeySequenceProgress(leader: "ctrl+alt+space", path: [])
        tap.decisions = [
            KeySequenceDecision(
                outcome: .stepped,
                progress: open,
                generation: manager.sequenceGeneration
            ),
            KeySequenceDecision(
                outcome: .unbound,
                progress: open,
                generation: manager.sequenceGeneration
            ),
            KeySequenceDecision(
                outcome: .closed,
                progress: nil,
                generation: manager.sequenceGeneration
            ),
        ]
        manager.tapFire(KeyboardTap.sequenceFireID)
        #expect(seen == [open, nil])
        #expect(beeps == 1)
    }

    @Test("a decision made over older rows is dropped")
    func staleDecisionIsDropped() throws {
        let (manager, taps) = rig()
        var seen: [KeySequenceProgress?] = []
        manager.onSequenceProgress = { seen.append($0) }
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        let stale = manager.sequenceGeneration
        manager.defineSequence(try sequence("ctrl+alt+k"), in: "default")
        let tap = try #require(taps().last)
        tap.decisions = [
            KeySequenceDecision(
                outcome: .stepped,
                progress: KeySequenceProgress(leader: "x", path: []),
                generation: stale
            )
        ]
        manager.tapFire(KeyboardTap.sequenceFireID)
        #expect(seen.isEmpty)
        #expect(manager.sequenceGeneration != stale)
    }

    @Test("a main-actor close asks the tap and tells the panel")
    func mainCloses() throws {
        let (manager, taps) = rig()
        var seen: [KeySequenceProgress?] = []
        manager.onSequenceProgress = { seen.append($0) }
        manager.closeSequence()  // no sequence defined, nothing asked
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        let tap = try #require(taps().last)
        let open = KeySequenceProgress(leader: "ctrl+alt+space", path: [])
        let gen = manager.sequenceGeneration
        tap.decisions = [
            KeySequenceDecision(
                outcome: .stepped,
                progress: open,
                generation: gen
            )
        ]
        manager.tapFire(KeyboardTap.sequenceFireID)
        manager.closeSequence()
        #expect(tap.closeRequests == 1)
        #expect(seen == [open, nil])
    }

    @Test("a leader in flight when the main actor closes stays closed")
    func closeBeatsALeaderInFlight() throws {
        let (manager, taps) = rig()
        var seen: [KeySequenceProgress?] = []
        manager.onSequenceProgress = { seen.append($0) }
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        let tap = try #require(taps().last)
        let before = manager.sequenceGeneration
        // The panel is shut, yet the tap is asked: a leader's step
        // may be on its way.
        manager.closeSequence()
        #expect(tap.closeRequests == 1)
        #expect(manager.sequenceGeneration != before)
        // The tap takes the epoch the manager now holds.
        #expect(tap.closeEpoch == manager.sequenceGeneration)
        let open = KeySequenceProgress(leader: "ctrl+alt+space", path: [])
        tap.decisions = [
            KeySequenceDecision(
                outcome: .stepped,
                progress: open,
                generation: before
            ),
            KeySequenceDecision(
                outcome: .stepped,
                progress: open,
                generation: manager.sequenceGeneration
            ),
        ]
        manager.tapFire(KeyboardTap.sequenceFireID)
        #expect(seen == [open])
    }

    @Test("new rows close the panel with the tap's sequence")
    func reactivateCloses() throws {
        let (manager, taps) = rig()
        var seen: [KeySequenceProgress?] = []
        manager.onSequenceProgress = { seen.append($0) }
        manager.defineSequence(try sequence("ctrl+alt+space"), in: "default")
        let tap = try #require(taps().last)
        let open = KeySequenceProgress(leader: "ctrl+alt+space", path: [])
        tap.decisions = [
            KeySequenceDecision(
                outcome: .stepped,
                progress: open,
                generation: manager.sequenceGeneration
            )
        ]
        manager.tapFire(KeyboardTap.sequenceFireID)
        manager.reset()
        #expect(seen == [open, nil])
    }

    @Test("the tap state records only what the main actor must hear")
    func tapStateRecords() throws {
        var state = SequenceTapState()
        state.router.setSequences([try sequence("ctrl+alt+space")])
        let passed = state.record(.pass)
        let repeated = state.record(.repeated)
        let opened = state.router.openLeader(0)
        let heard = state.record(opened)
        #expect(!passed && !repeated && heard)
        #expect(state.waiting.last?.progress?.path == [])
        state.closeRequested = 9
        state.takeClose()
        #expect(!state.router.isOpen)
        #expect(state.closeRequested == nil)
        #expect(state.generation == 9)
    }
}
