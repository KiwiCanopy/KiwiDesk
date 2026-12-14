import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The tap's `.pressStamp` consumer (#3914): a fresh key-down that
/// carries ⌘, ⌃ or ⌥, or Return or Enter, stamps the time and
/// passes; plain typing, repeats and every other event stamp
/// nothing. A stamp-only tap follows the stamp's gate.
@Suite("The keyboard tap's press stamp (#3914)")
struct KeyPressStampTapTests {
    private func tap(
        at time: TimeInterval,
        _ consumers: Set<KeyboardTapConsumer> = [.pressStamp]
    ) -> KeyboardTap {
        KeyboardTap.unstarted(
            consumers: consumers,
            fire: { _ in },
            clock: { time },
            scheduleLapse: { _, _ in }
        )
    }

    private func key(
        _ code: CGKeyCode,
        _ flags: CGEventFlags = [],
        repeating: Bool = false
    ) throws -> CGEvent {
        let event = try #require(
            CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true)
        )
        event.flags = flags
        if repeating {
            event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        }
        return event
    }

    @Test("A ⌘Tab's Tab stamps and passes")
    func commandTabStamps() throws {
        let tap = tap(at: 5)
        #expect(!tap.handledForTesting(.keyDown, try key(48, .maskCommand)))
        #expect(tap.pressStamp.reading(now: 5.25)?.age == 0.25)
    }

    @Test("⌃ and ⌥ chords, Return and Enter stamp")
    func otherPicksStamp() throws {
        let picks: [(CGKeyCode, CGEventFlags)] = [
            (124, [.maskControl]), (124, [.maskAlternate]),
            (36, []), (76, []),
        ]
        for (code, flags) in picks {
            let tap = tap(at: 5)
            _ = tap.handledForTesting(.keyDown, try key(code, flags))
            #expect(tap.pressStamp.reading(now: 5) != nil)
        }
    }

    @Test("Plain typing, ⇧ letters and repeats stamp nothing")
    func typingDoesNotStamp() throws {
        let tap = tap(at: 5)
        _ = tap.handledForTesting(.keyDown, try key(0))
        _ = tap.handledForTesting(.keyDown, try key(0, .maskShift))
        _ = tap.handledForTesting(
            .keyDown,
            try key(48, .maskCommand, repeating: true)
        )
        #expect(tap.pressStamp.reading(now: 6) == nil)
    }

    @Test("A key-up or modifier change stamps nothing")
    func othersDoNotStamp() throws {
        let tap = tap(at: 5)
        let up = try #require(
            CGEvent(keyboardEventSource: nil, virtualKey: 48, keyDown: false)
        )
        up.flags = .maskCommand
        #expect(!tap.handledForTesting(.keyUp, up))
        #expect(!tap.handledForTesting(.flagsChanged, up))
        #expect(tap.pressStamp.reading(now: 6) == nil)
    }

    @Test("The stamp is listen-only on key-down alone")
    func maskAndOption() {
        #expect(
            KeyboardTapConsumer.pressStamp.mask
                == CGEventMask(1) << CGEventType.keyDown.rawValue
        )
        #expect(!KeyboardTapConsumer.pressStamp.swallows)
        #expect(KeyboardTapConsumer.options([.pressStamp]) == .listenOnly)
    }

    @Test("A stamp-only tap follows the gate; a row's tap stays on")
    func followsTheGate() {
        let alone = tap(at: 5)
        alone.applyStampGate()
        #expect(!alone.enabledForTesting)
        #expect(alone.pressStamp.setGate(true))
        alone.applyStampGate()
        #expect(alone.enabledForTesting)
        #expect(alone.pressStamp.setGate(false))
        #expect(!alone.pressStamp.setGate(false))
        alone.applyStampGate()
        #expect(!alone.enabledForTesting)
        let sided = tap(at: 5, [.sides, .pressStamp])
        sided.applyStampGate()
        #expect(sided.enabledForTesting)
    }

    @Test("A timeout re-enables only a tap the gate wants on")
    func timeoutHonoursTheGate() {
        let closed = tap(at: 5)
        closed.applyStampGate()
        var calls: [Bool] = []
        #expect(!closed.reenableAfterTimeout { calls.append($0) })
        #expect(calls.isEmpty)
        _ = closed.pressStamp.setGate(true)
        closed.applyStampGate()
        #expect(closed.reenableAfterTimeout { calls.append($0) })
        #expect(calls == [true])
    }

    @Test("A gate closed during the re-enable turns the tap off again")
    func closedMidReenable() {
        let tap = tap(at: 5)
        _ = tap.pressStamp.setGate(true)
        tap.applyStampGate()
        var calls: [Bool] = []
        let on = tap.reenableAfterTimeout { enable in
            calls.append(enable)
            guard enable else { return }
            _ = tap.pressStamp.setGate(false)
            tap.applyStampGate()
        }
        #expect(!on)
        #expect(calls == [true, false])
    }
}
