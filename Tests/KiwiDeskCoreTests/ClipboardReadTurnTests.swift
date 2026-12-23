import Foundation
import Testing

@testable import KiwiDeskCore

/// Which change is read next, and when a read is given up (#4167).
@Suite("Clipboard read turn (#4167)")
struct ClipboardReadTurnTests {
    /// The turn behind a reference: `#expect` and `#require` call no
    /// mutating method.
    private final class Turn {
        private var turn = ClipboardReadTurn()

        func offer(_ count: Int) {
            turn.offer(.init(count: count, app: nil), date: clipboardNoon)
        }
        func next() -> ClipboardReadTurn.Read? { turn.next() }
        func tick() -> Bool { turn.tick() }
        func counts(_ id: Int) -> Bool { turn.counts(id) }
        func returned(_ id: Int) -> Bool { turn.returned(id) }
        func finish(_ id: Int) -> Bool { turn.finish(id) }
        func cancel() { turn.cancel() }

        /// Ticks until a read is abandoned, nil where none is.
        func ticksToAbandon() -> Int? {
            (1...ClipboardReadTurn.patienceTicks * 2)
                .first { _ in turn.tick() }
        }
    }

    private let turn = Turn()

    @Test("One read counts at a time, and the newest change is next")
    func oneAtATime() throws {
        #expect(turn.next() == nil)
        turn.offer(1)
        let first = try #require(turn.next())
        #expect(first.change.count == 1)
        turn.offer(2)
        turn.offer(3)
        #expect(turn.next() == nil)
        #expect(turn.returned(first.id))
        // Its answer is still being kept.
        #expect(turn.next() == nil)
        #expect(turn.finish(first.id))
        #expect(turn.next()?.change.count == 3)
    }

    @Test("A slow read gives way only to a newer change")
    func patience() throws {
        turn.offer(1)
        let slow = try #require(turn.next())
        #expect(turn.ticksToAbandon() == nil)
        turn.offer(2)
        #expect(turn.tick())
        #expect(!turn.counts(slow.id))
        let second = try #require(turn.next())
        turn.offer(3)
        #expect(turn.ticksToAbandon() == ClipboardReadTurn.patienceTicks)
        #expect(!turn.returned(slow.id))
        #expect(!turn.finish(second.id))
    }

    @Test("Reads that hang are bounded, across a stop too")
    func bound() throws {
        var ids: [Int] = []
        for count in 1...ClipboardReadTurn.readsAtOnce {
            turn.offer(count)
            ids.append(try #require(turn.next()).id)
            turn.cancel()
        }
        turn.offer(99)
        #expect(turn.next() == nil)
        #expect(!turn.returned(ids[0]))
        #expect(turn.next()?.change.count == 99)
    }

    @Test("A stop drops the read and the change that waits")
    func cancel() throws {
        turn.offer(1)
        let read = try #require(turn.next())
        turn.offer(2)
        turn.cancel()
        #expect(turn.next() == nil)
        #expect(!turn.returned(read.id))
        #expect(!turn.finish(read.id))
    }
}
