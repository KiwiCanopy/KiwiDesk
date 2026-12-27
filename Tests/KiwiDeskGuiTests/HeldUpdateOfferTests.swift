import Foundation
import Sparkle
import Testing

@testable import KiwiDesk

/// One held offer, one surface at a time (#4305): a move keeps the
/// session and its open question, and everything the driver asks
/// follows the surface that draws the offer now.
@MainActor
@Suite("The held update offer's surface (#4305)")
struct HeldUpdateOfferTests {
    private final class Surface: UpdateOfferSurface {
        let name: String
        let log: Log
        var isOpen = false
        var isInSight = false
        var onSeen: () -> Void = {}

        init(_ name: String, _ log: Log) {
            self.name = name
            self.log = log
        }

        func present() {
            isOpen = true
            log.calls.append("\(name) present")
        }
        func hide() { log.calls.append("\(name) hide") }
        func close() {
            isOpen = false
            onSeen()
            log.calls.append("\(name) close")
        }
        func announce(_ phase: UpdateWindowPhase) {
            log.calls.append("\(name) announce")
        }
    }

    private final class Log {
        var calls: [String] = []
        var replies: [SPUUserUpdateChoice] = []
        var seen = 0
    }

    private func held(_ log: Log) -> (HeldUpdateOffer, Surface) {
        let first = Surface("window", log)
        let held = HeldUpdateOffer(
            offer: .unread(build: "9999.1.0"),
            session: UpdateSession { log.replies.append($0) },
            surface: first
        )
        held.onSeen = { log.seen += 1 }
        return (held, first)
    }

    @Test("a move puts the new surface up first and answers nothing")
    func moveKeepsTheSession() {
        let log = Log()
        let (held, first) = held(log)
        held.present()
        let second = Surface("popup", log)
        held.move(to: second) { held.present() }
        #expect(
            log.calls == ["window present", "popup present", "window close"]
        )
        #expect(log.replies.isEmpty)
        #expect(held.session.phase == .found)
        #expect(held.surface === second)
        #expect(held.isOpen && !first.isOpen)
    }

    @Test("phases are spoken and sightings told by the new surface alone")
    func hooksFollowTheSurface() {
        let log = Log()
        let (held, first) = held(log)
        let second = Surface("popup", log)
        held.move(to: second) {}
        log.calls = []
        held.session.announce(.preparing)
        #expect(log.calls == ["popup announce"])
        first.onSeen()
        #expect(log.seen == 0)
        second.onSeen()
        #expect(log.seen == 1)
    }

    @Test("a move to the same surface only presents it")
    func sameSurface() {
        let log = Log()
        let (held, first) = held(log)
        held.move(to: first) { held.present() }
        #expect(log.calls == ["window present"])
        first.onSeen()
        #expect(log.seen == 1)
    }
}
