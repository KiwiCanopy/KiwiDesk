import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A posted press leaves the modifiers as the user's hand has them
/// (#4522). Every seam is a fake: nothing here posts a key.
@Suite("Key poster (#4522)")
@MainActor
struct KeyPosterTests {
    /// A keyboard by macOS's rule: a key event's flags replace the
    /// session's modifiers, and the hardware's stay the hand's.
    @MainActor
    private final class Keyboard {
        var held: CGEventFlags = []
        var shown: CGEventFlags = []
        var events: [CGEvent] = []
        var due: [@MainActor () -> Void] = []
        /// Runs before the next event arrives.
        var beforeNext: (() -> Void)?

        /// The user's own keys change.
        func hand(_ flags: CGEventFlags) {
            held = flags
            shown = flags
        }

        func arrive(_ event: CGEvent) {
            beforeNext?()
            beforeNext = nil
            events.append(event)
            shown = event.flags
        }

        func recheck() {
            let work = due
            due = []
            work.forEach { $0() }
        }
    }

    private func make() -> (KeyPoster, Keyboard) {
        let keyboard = Keyboard()
        var poster = KeyPoster()
        poster.held = { keyboard.held }
        poster.shown = { keyboard.shown }
        poster.post = { keyboard.arrive($0) }
        poster.after = { delay, work in
            #expect(delay == KeyPoster.recheck)
            keyboard.due.append(work)
        }
        return (poster, keyboard)
    }

    nonisolated private static let leftControl = CGEventFlags(
        rawValue: 0x40001
    )
    nonisolated private static let rightControl = CGEventFlags(
        rawValue: 0x42000
    )
    nonisolated private static let leftControlOption = CGEventFlags(
        rawValue: 0xC0021
    )

    private static let desktop = DesktopKeyPress.Shortcut(
        isOn: true,
        key: 20,
        flags: 0x4_0001
    )

    @Test("the key-down carries the shortcut's modifiers alone, ours")
    func postsTheChord() {
        let (poster, keyboard) = make()
        keyboard.hand(.maskAlternate)
        #expect(poster.press(Self.desktop))
        #expect(keyboard.events.map(\.type) == [.keyDown, .keyUp])
        #expect(keyboard.events.first?.flags == .maskControl)
        for event in keyboard.events {
            #expect(KeyPoster.posted(event))
            #expect(
                event.getIntegerValueField(.keyboardEventKeycode) == 20
            )
        }
    }

    @Test(
        "the state after the press is what the user holds",
        arguments: [
            [], Self.leftControl, Self.rightControl, Self.leftControlOption,
            .maskCommand, .maskAlphaShift,
        ] as [CGEventFlags],
        [UInt32(0x4_0000), 0x10_0000]
    )
    func releasesToTheHand(held: CGEventFlags, chord: UInt32) {
        let (poster, keyboard) = make()
        keyboard.hand(held)
        #expect(poster.press(.init(isOn: true, key: 20, flags: chord)))
        #expect(keyboard.shown == held)
        keyboard.recheck()
        #expect(keyboard.events.count == 2)
        #expect(keyboard.due.isEmpty)
    }

    /// The flags were read while ⌃ was down, and the user's release
    /// arrives ahead of the press.
    @Test(
        "a key let go as the press arrives does not stay down",
        arguments: [Self.leftControl, .maskSecondaryFn] as [CGEventFlags]
    )
    func lateRelease(held: CGEventFlags) {
        let (poster, keyboard) = make()
        keyboard.hand(held)
        keyboard.beforeNext = { keyboard.hand([]) }
        #expect(poster.press(Self.desktop))
        #expect(keyboard.shown == held)
        keyboard.recheck()
        #expect(keyboard.shown == [])
        #expect(keyboard.events.last?.type == .keyUp)
        #expect(keyboard.events.count == 3)
        keyboard.recheck()
        #expect(keyboard.events.count == 3)
        #expect(keyboard.due.isEmpty)
    }

    @Test("a key pressed as the press arrives is not lost")
    func latePress() {
        let (poster, keyboard) = make()
        keyboard.beforeNext = { keyboard.hand(Self.leftControlOption) }
        #expect(poster.press(Self.desktop))
        #expect(keyboard.shown == [])
        keyboard.recheck()
        #expect(keyboard.shown == Self.leftControlOption)
    }

    /// The correction meets the same race as the press.
    @Test("a key let go as the correction arrives is caught too")
    func releaseDuringTheCorrection() {
        let (poster, keyboard) = make()
        keyboard.beforeNext = { keyboard.hand(Self.leftControl) }
        #expect(poster.press(Self.desktop))
        keyboard.beforeNext = { keyboard.hand([]) }
        keyboard.recheck()
        #expect(keyboard.shown == Self.leftControl)
        keyboard.recheck()
        #expect(keyboard.shown == [])
    }

    /// Another tool may hold a modifier in the session alone.
    @Test("a state that never agrees is left alone after three tries")
    func givesUp() {
        let (poster, keyboard) = make()
        #expect(poster.press(Self.desktop))
        for _ in 0..<6 {
            keyboard.shown = .maskShift
            keyboard.recheck()
        }
        #expect(keyboard.events.count == 2 + KeyPoster.rechecks)
        #expect(keyboard.due.isEmpty)
    }
}
