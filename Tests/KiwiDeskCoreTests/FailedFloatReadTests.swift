import AppKit
import Testing

@testable import KiwiDeskCore

/// An app that does not answer reads as an empty role or subrole,
/// which detection would take for a panel. A recheck leaves the
/// window's verdict standing on it, in both its forms.
@Suite("Failed float reads")
@MainActor
struct FailedFloatReadTests {
    private let id = WindowID(46)
    private let pid: pid_t = 900_046
    private let element = AXUIElementCreateApplication(900_046)

    /// Which of the two reads failed.
    private enum Read: CaseIterable {
        case noRole, noSubrole, neither
    }

    private func facts(_ read: Read) -> WindowFacts {
        WindowFacts(
            role: read == .noSubrole ? kAXWindowRole : "",
            subrole: read == .noRole ? kAXStandardWindowSubrole : "",
            layer: 0
        ) { "Window" }
    }

    private func make(
        _ verdict: FloatVerdict?,
        _ facts: WindowFacts
    ) -> EventLoop {
        let loop = makeTestCore().eventLoop
        loop.detectedFloating[id] = verdict
        loop.detectedFullscreen[id] = false
        let (role, subrole) = (facts.role, facts.subrole)
        loop.offMain.readFacts = { _, _ in
            WindowFacts(role: role, subrole: subrole, layer: 0) { "Window" }
        }
        loop.readFullscreen = { _ in false }
        return loop
    }

    private func floats(_ loop: EventLoop, _ recheck: () -> Void) -> [Bool] {
        var changes: [Bool] = []
        loop.onEvent = {
            if case .windowFloatChanged(_, let floating) = $0 {
                changes.append(floating)
            }
        }
        recheck()
        return changes
    }

    /// The main-actor form.
    private func live(_ loop: EventLoop) -> [Bool] {
        floats(loop) {
            loop.recheckFloat(
                element,
                id: id,
                pid: pid,
                app: AppRef(pid: pid)
            )
        }
    }

    /// The off-main form, over what the list reader really files.
    private func listed(_ loop: EventLoop) throws -> [Bool] {
        let target = id
        loop.resolveWindowID = { _ in target }
        let reader = loop.listedWindowReader(
            pid: pid,
            app: AppRef(pid: pid),
            tracked: [id]
        )
        let windows = reader.read([element], layer: { _ in 0 }).0
        let reading = try #require(windows.first?.tracked)
        return floats(loop) {
            loop.recheckFloat(
                id: id,
                pid: pid,
                app: AppRef(pid: pid),
                reading: reading,
                since: loop.offMain.writes
            )
        }
    }

    @Test("a failed live read floats no tiled window")
    func liveKeepsTheTile() {
        for read in Read.allCases {
            let loop = make(.tiles, facts(read))
            #expect(live(loop).isEmpty)
            #expect(loop.detectedFloating[id] == .tiles)
        }
    }

    @Test("a failed list read floats no tiled window")
    func listKeepsTheTile() throws {
        for read in Read.allCases {
            let loop = make(.tiles, facts(read))
            #expect(try listed(loop).isEmpty)
            #expect(loop.detectedFloating[id] == .tiles)
        }
    }

    /// A changed guess owes a new judgement (#2173): the next read
    /// that answers pays it, never the failed one, and a panel that
    /// has no subrole keeps refusing a Tile.
    @Test("an owed judgement waits for a read that answers")
    func owedJudgementWaits() throws {
        let loop = make(.floats(.panel), facts(.neither))
        loop.rejudged = [id]
        #expect(live(loop).isEmpty)
        #expect(try listed(loop).isEmpty)
        #expect(loop.detectedFloating[id] == .floats(.panel))
        #expect(loop.rejudged == [id])
    }

    /// A failed read answers false for full screen, so only a true one
    /// proves it was read.
    @Test("a live read outdates only the values it read")
    func liveOutdatesWhatItRead() {
        for (read, fullscreen, fresh) in [
            (Read.noRole, true, [.fullscreen, .subrole]),
            (.noRole, false, [.subrole]),
            (.neither, true, [.fullscreen]),
            (.neither, false, []),
        ] as [(Read, Bool, [OffMainReconcile.FreshValue])] {
            let loop = make(.tiles, facts(read))
            loop.readFullscreen = { _ in fullscreen }
            let mark = loop.offMain.writes
            _ = live(loop)
            let wrote = OffMainReconcile.FreshValue.allCases.filter {
                loop.offMain.wroteFresh($0, of: id, since: mark)
            }
            #expect(wrote == fresh)
        }
    }

    @Test("a read that answers still floats a dialog")
    func dialogFloats() throws {
        let dialog = WindowFacts(
            role: kAXWindowRole,
            subrole: kAXDialogSubrole,
            layer: 0
        ) { "Window" }
        #expect(live(make(.tiles, dialog)) == [true])
        #expect(try listed(make(.tiles, dialog)) == [true])
    }
}
