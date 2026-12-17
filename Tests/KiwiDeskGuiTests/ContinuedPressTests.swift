import AppKit
import Testing

@testable import KiwiDesk

/// The press that starts tiling must not also turn the grant page,
/// where Continue takes Start Tiling's place (#3959); that Continue
/// asks is `OnboardingGrantActionTests`'.
@Suite("A press that goes on (#3959)")
@MainActor
struct ContinuedPressTests {
    private func click(
        _ type: NSEvent.EventType,
        count: Int,
        at time: TimeInterval = 0
    ) throws -> NSEvent {
        try #require(
            NSEvent.mouseEvent(
                with: type,
                location: .zero,
                modifierFlags: [],
                timestamp: time,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: count,
                pressure: 1
            )
        )
    }

    private func returnKey(
        _ type: NSEvent.EventType = .keyDown,
        repeated: Bool
    ) throws -> NSEvent {
        try #require(
            NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                characters: "\r",
                charactersIgnoringModifiers: "\r",
                isARepeat: repeated,
                keyCode: 36
            )
        )
    }

    @Test("a double-click's second click and a held key go on")
    func goesOn() throws {
        #expect(try click(.leftMouseUp, count: 2).continuesPress)
        #expect(try click(.leftMouseDown, count: 2).continuesPress)
        #expect(try click(.leftMouseUp, count: 3).continuesPress)
        #expect(try returnKey(repeated: true).continuesPress)
    }

    @Test("a press of its own does not")
    func ownPress() throws {
        #expect(try !click(.leftMouseUp, count: 1).continuesPress)
        #expect(try !returnKey(repeated: false).continuesPress)
        #expect(try !returnKey(.keyUp, repeated: false).continuesPress)
        // An event with neither count nor repeat must not raise.
        let other = try #require(
            NSEvent.otherEvent(
                with: .applicationDefined,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 0,
                data1: 0,
                data2: 0
            )
        )
        #expect(!other.continuesPress)
    }

    /// An accessibility press after a double-click reads the old
    /// click again and must get through.
    @Test("each event is refused once")
    func refusedOnce() throws {
        var press = ContinuedPress()
        let second = try click(.leftMouseUp, count: 2, at: 1)
        let third = try click(.leftMouseUp, count: 3, at: 2)
        let next = try click(.leftMouseUp, count: 1, at: 3)
        let answers = [second, second, third, next, nil].map {
            press.refuses($0)
        }
        #expect(answers == [true, false, true, false, false])
    }
}
