import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Which replay keeps the sizes set by hand (#4236): an in-place
/// restart all of them, a window away included; a wake the live
/// ones; a quit or a crash none.
@Suite("Hand-set sizes across a replay (#4236)", .serialized)
@MainActor
struct SizeCarryTests {
    private let one = SpaceID("1")
    private let first = WindowID(1)
    private let second = WindowID(2)
    private let third = WindowID(3)

    private func makeCore(
        _ ids: [WindowID],
        mode: LayoutMode
    ) -> KiwiCore {
        let core = makeTestCore()
        // Wide enough that no retile shaves a width to fit (#944).
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.activate(one)
        core.setSpaceMode(one, mode, keepingSizes: false)
        for id in ids { core.state.apply(.windowCreated(window(id))) }
        core.state.workspaces.withSpace(one) {
            $0.windows = ids
            if mode == .track { $0.trackBreaks = Set(ids) }
        }
        return core
    }

    private func window(_ id: WindowID) -> ManagedWindow {
        ManagedWindow(id: id, pid: pid_t(id.raw), appName: "A\(id.raw)")
    }

    private func crossed(_ snapshot: StateSnapshot) throws -> StateSnapshot {
        try JSONDecoder().decode(
            StateSnapshot.self,
            from: JSONEncoder().encode(snapshot)
        )
    }

    @Test(
        "a wake keeps the live sizes",
        arguments: [LayoutMode.stack, .track]
    )
    func wakeKeepsLiveSizes(_ mode: LayoutMode) throws {
        let core = makeCore([first, second, third], mode: mode)
        let asleep = core.state.snapshot()
        core.state.workspaces.withSpace(one) {
            if mode == .track {
                $0.trackWeights = [self.second: 1.5]
            } else {
                $0.stackWeights = [self.second: 2]
            }
        }
        let before = try #require(core.state.workspaces[one])
        core.restore(asleep.droppingPending())
        let after = try #require(core.state.workspaces[one])
        #expect(after.windows == before.windows)
        #expect(after.trackBreaks == before.trackBreaks)
        #expect(after.stackWeights == before.stackWeights)
        #expect(after.trackWeights == before.trackWeights)
    }

    @Test("a quit's snapshot carries no size")
    func ordinarySnapshotDropsWidths() throws {
        let old = makeCore([first, second], mode: .track)
        old.state.workspaces.withSpace(one) {
            $0.trackWeights = [self.second: 1.5]
        }
        let new = makeCore([first, second], mode: .track)
        new.restore(try crossed(old.state.snapshot()))
        let row = try #require(new.state.workspaces[one])
        #expect(row.trackBreaks == [first, second])
        #expect(row.trackWeights == [:])
    }

    /// Window 2's app is hidden through the restart, and shown again
    /// after it or while KiwiDesk was gone.
    @Test(
        "an in-place restart keeps an away window's",
        arguments: [true, false]
    )
    func inPlaceKeepsAwayShare(hiddenAtBoot: Bool) throws {
        let old = makeCore([first, second, third], mode: .stack)
        old.state.workspaces.withSpace(one) {
            $0.stackWeights = [self.second: 2]
        }
        old.handle(.windowHidden(second))
        let snapshot = try crossed(
            try #require(old.crash.stopCapture(inPlace: true))
        )
        let new = makeCore(
            hiddenAtBoot ? [first, third] : [first, third, second],
            mode: .stack
        )
        new.restore(snapshot)
        if hiddenAtBoot {
            #expect(new.state.workspaces[one]?.stackWeights == [:])
            new.handle(.windowCreated(window(second)))
        }
        #expect(new.state.workspaces[one]?.stackWeights == [second: 2])
    }

    /// Window 2 has a column to itself, of a set width.
    @Test(
        "an in-place restart keeps an away window's column",
        arguments: [true, false]
    )
    func inPlaceKeepsAwayColumn(hiddenAtBoot: Bool) throws {
        let old = makeCore([first, second, third], mode: .track)
        old.state.workspaces.withSpace(one) {
            $0.trackWeights = [self.second: 1.5]
        }
        old.handle(.windowHidden(second))
        let snapshot = try crossed(
            try #require(old.crash.stopCapture(inPlace: true))
        )
        let new = makeCore(
            hiddenAtBoot ? [first, third] : [first, third, second],
            mode: .track
        )
        new.restore(snapshot)
        if hiddenAtBoot { new.handle(.windowCreated(window(second))) }
        let row = try #require(new.state.workspaces[one])
        #expect(row.trackBreaks == [first, second, third])
        #expect(row.trackWeights == [second: 1.5])
    }

    /// The master is in the Dock through the restart: its place
    /// waits behind the row, as every waiting window's does.
    @Test("an in-place restart keeps a minimized window's")
    func inPlaceKeepsMinimized() throws {
        let old = makeCore([first, second, third], mode: .stack)
        old.state.workspaces.withSpace(one) {
            $0.stackWeights = [self.second: 2]
        }
        old.handle(.windowDestroyed(second, wasMinimized: true))
        let quit = try crossed(old.state.snapshot())
        #expect(quit.filedWindows == [first, third])
        let snapshot = try crossed(
            try #require(old.crash.stopCapture(inPlace: true))
        )
        let new = makeCore([first, third], mode: .stack)
        new.restore(snapshot)
        #expect(new.state.minimizedFrom(second) == one)
        #expect(!new.returningSpaces.contains(one))
        let effects = new.state.apply(.windowCreated(window(second)))
        #expect(effects.appearedWasMinimized)
        #expect(new.state.workspaces[one]?.windows == [first, third, second])
        #expect(new.state.workspaces[one]?.stackWeights == [second: 2])
    }

    /// A rule floated window 2, so it never divided the row.
    @Test("an in-place restart carries no place that held no share")
    func inPlaceDropsShareless() throws {
        let old = makeCore([first, second, third], mode: .stack)
        old.state.windows.setFloating(second, true)
        old.handle(.windowDestroyed(second, wasMinimized: true))
        try #require(old.state.minimizedFrom(second) == one)
        let new = makeCore([first, third], mode: .stack)
        new.restore(
            try crossed(try #require(old.crash.stopCapture(inPlace: true)))
        )
        #expect(new.state.minimizedFrom(second) == nil)
    }

    @Test("a wake keeps the place of a window minimized since")
    func wakeKeepsMinimizedPlace() {
        let core = makeCore([first, second, third], mode: .stack)
        let asleep = core.state.snapshot()
        core.handle(.windowDestroyed(first, wasMinimized: true))
        core.restore(asleep.droppingPending())
        #expect(core.state.minimizedFrom(first) == one)
        core.handle(.windowCreated(window(first)))
        #expect(core.state.workspaces[one]?.windows == [first, second, third])
    }

    /// Windows 2 and 3 share a column, and both are away.
    @Test("an in-place restart keeps a column all of whose windows left")
    func inPlaceKeepsAbsentColumn() throws {
        let old = makeCore([first, second, third], mode: .track)
        old.state.workspaces.withSpace(one) {
            $0.trackBreaks = [self.first, self.second]
            $0.trackWeights = [self.second: 1.5]
        }
        old.handle(.windowHidden(second))
        old.handle(.windowHidden(third))
        let snapshot = try crossed(
            try #require(old.crash.stopCapture(inPlace: true))
        )
        let new = makeCore([first], mode: .track)
        new.restore(snapshot)
        for id in [third, second] {
            new.handle(.windowCreated(window(id)))
        }
        let row = try #require(new.state.workspaces[one])
        #expect(row.windows == [first, second, third])
        #expect(row.trackBreaks == [first, second])
        #expect(row.trackWeights == [second: 1.5])
    }

    @Test("a renumbered Space takes its pocket windows' place along")
    func renumberMovesThePocketPlace() {
        var slot = PocketSlot(window: second, phase: .pocketed)
        slot.place = .init(space: one, rank: 1)
        var snapshot = makeCore([first], mode: .stack).state.snapshot()
        var other = PocketSlot(window: third, phase: .pocketed)
        other.place = .init(
            space: one,
            arrangement: .profile("Other"),
            rank: 1
        )
        snapshot.pocket = [slot, other]
        let renamed = snapshot.renamingSpaces([one: SpaceID("2")])
        #expect(
            renamed.pocket.map(\.place?.space) == [SpaceID("2"), one]
        )
    }

    @Test("a wake keeps no width of a column its replay merged")
    func wakeDropsMergedWidth() throws {
        let core = makeCore([first, second, third], mode: .track)
        core.state.workspaces.withSpace(one) {
            $0.trackBreaks = [self.first, self.third]
        }
        let asleep = core.state.snapshot()
        core.state.workspaces.withSpace(one) {
            $0.trackBreaks.insert(self.second)
            $0.trackWeights = [self.second: 1.5, self.third: 0.5]
        }
        core.restore(asleep.droppingPending())
        let row = try #require(core.state.workspaces[one])
        #expect(row.trackBreaks == [first, third])
        #expect(row.trackWeights == [third: 0.5])
    }

    /// 6.x wrote the widths on the record beside the session; its
    /// update relaunch onto this build keeps them.
    @Test("an older in-place record hands its Track widths over")
    func olderInPlaceRecord() throws {
        let old = makeCore([first, second], mode: .track)
        old.state.workspaces.withSpace(one) {
            $0.trackWeights = [self.second: 1.5]
        }
        let data = try JSONEncoder().encode(
            try #require(old.crash.stopCapture(inPlace: true))
        )
        var file = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        var spaces = try #require(file["spaces"] as? [[String: Any]])
        let index = try #require(
            spaces.firstIndex { $0["id"] as? String == "1" }
        )
        var session = try #require(
            spaces[index]["session"] as? [String: Any]
        )
        let removed = session.removeValue(forKey: "track_weights")
        let widths = try #require(removed)
        spaces[index]["session"] = session
        spaces[index]["track_weights"] = widths
        file["spaces"] = spaces
        let snapshot = try JSONDecoder().decode(
            StateSnapshot.self,
            from: JSONSerialization.data(withJSONObject: file)
        )
        let new = makeCore([first, second], mode: .track)
        new.restore(snapshot)
        #expect(new.state.workspaces[one]?.trackWeights == [second: 1.5])
    }
}
