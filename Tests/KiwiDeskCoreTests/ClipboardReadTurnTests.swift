import Foundation
import Testing

@testable import KiwiDeskCore

/// Which change is read next, and when a read is given up (#4167).
@Suite("Clipboard read turn (#4167)")
struct ClipboardReadTurnTests {
    private var turn = ClipboardReadTurn()

    private mutating func offer(_ count: Int) {
        turn.offer(.init(count: count, app: nil), date: clipboardNoon)
    }

    /// Ticks until a read is abandoned, nil where none is.
    private mutating func ticksToAbandon() -> Int? {
        (1...ClipboardReadTurn.patienceTicks * 2).first { _ in turn.tick() }
    }

    @Test("One read counts at a time, and the newest change is next")
    mutating func oneAtATime() throws {
        #expect(turn.next() == nil)
        offer(1)
        let first = try #require(turn.next())
        #expect(first.change.count == 1)
        offer(2)
        offer(3)
        #expect(turn.next() == nil)
        #expect(turn.returned(first.id))
        // Its answer is still being kept.
        #expect(turn.next() == nil)
        #expect(turn.finish(first.id))
        #expect(turn.next()?.change.count == 3)
    }

    @Test("A slow read gives way only to a newer change")
    mutating func patience() throws {
        offer(1)
        let slow = try #require(turn.next())
        #expect(ticksToAbandon() == nil)
        offer(2)
        #expect(turn.tick())
        #expect(!turn.counts(slow.id))
        let second = try #require(turn.next())
        offer(3)
        #expect(ticksToAbandon() == ClipboardReadTurn.patienceTicks)
        #expect(!turn.returned(slow.id))
        #expect(!turn.finish(second.id))
    }

    @Test("Reads that hang are bounded, across a stop too")
    mutating func bound() throws {
        var ids: [Int] = []
        for count in 1...ClipboardReadTurn.readsAtOnce {
            offer(count)
            ids.append(try #require(turn.next()).id)
            turn.cancel()
        }
        offer(99)
        #expect(turn.next() == nil)
        #expect(!turn.returned(ids[0]))
        #expect(turn.next()?.change.count == 99)
    }

    @Test("A stop drops the read and the change that waits")
    mutating func cancel() throws {
        offer(1)
        let read = try #require(turn.next())
        offer(2)
        turn.cancel()
        #expect(turn.next() == nil)
        #expect(!turn.returned(read.id))
        #expect(!turn.finish(read.id))
    }
}
