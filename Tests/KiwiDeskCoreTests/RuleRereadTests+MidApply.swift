import AppKit
import ApplicationServices
import Testing

@testable import KiwiDeskCore

/// A callback of a list's first window changes the rules while the
/// second still waits in the same reading.
extension RuleRereadTests {
    private var ids: [WindowID] { [window(slow), window(quick)] }

    /// One app listing both windows, whose first event installs `new`
    /// and asks every app again, as a rule write does.
    private func makeMidApply(
        from old: FloatRules,
        to new: FloatRules,
        tracked: Bool = false
    ) -> (loop: EventLoop, box: Box) {
        let (core, box) = makeCore(tracked: false)
        let loop = core.eventLoop
        let listed = [slow, quick].map { AXUIElementCreateApplication($0) }
        loop.axWindows = onMain { _ in listed }
        core.installFloatRules(old)
        if tracked {
            loop.elements[quick] = Dictionary(
                uniqueKeysWithValues: zip(ids, listed)
            )
            for id in ids { loop.detectedFloating[id] = .tiles }
            // Each window's first event.
            loop.readFullscreen = { _ in true }
        }
        let forward = loop.onEvent
        loop.onEvent = { event in
            forward(event)
            guard !box.changed else { return }
            box.changed = true
            core.installFloatRules(new)
            loop.reconcileAll()
        }
        return (loop, box)
    }

    private var off: FloatRules {
        FloatRules([], guess: FloatGuess(enabled: false))
    }

    /// A fixed size is judged at adoption alone, so the old rules'
    /// verdict would stay for good.
    @Test(
        "a guess changed while a list is applied judges the rest of it",
        arguments: [false, true]
    )
    func midApplyChangeJudgesTheRest(tracked: Bool) throws {
        let (loop, box) = makeMidApply(
            from: off,
            to: FloatRules([], guess: FloatGuess()),
            tracked: tracked
        )
        defer { loop.stop() }
        box.fixedSize = true
        loop.reconcileOffMain(pid: quick, app: ref(quick))
        try box.land(quick)
        #expect(box.changed)
        #expect(ids.map { loop.detectedFloating[$0] } == [.tiles, .tiles])
        try box.land(quick)
        for id in ids {
            #expect(loop.detectedFloating[id] == .floats(.fixedSize))
        }
    }

    /// A raised layer tiles a forgotten verdict (#2572), so one adopted
    /// floating is never forgotten.
    @Test("a window adopted floating on its layer keeps floating")
    func midApplyKeepsARaisedFloat() throws {
        let (loop, box) = makeMidApply(
            from: off,
            to: FloatRules([], guess: FloatGuess())
        )
        defer { loop.stop() }
        box.layer = 3
        loop.reconcileOffMain(pid: quick, app: ref(quick))
        for _ in 0..<2 {
            try box.land(quick)
            #expect(loop.detectedFloating[ids[1]] == .floats(.raisedLayer))
        }
        #expect(box.changed)
    }

    /// The rule that floated it is gone, and a fixed size floats it now.
    @Test("a float whose rule went names the reason that holds")
    func midApplyNamesTheNewReason() throws {
        let (loop, box) = makeMidApply(
            from: FloatRules(
                ["test.kiwi.\(quick)"],
                guess: FloatGuess(enabled: false)
            ),
            to: FloatRules([], guess: FloatGuess())
        )
        defer { loop.stop() }
        box.fixedSize = true
        loop.reconcileOffMain(pid: quick, app: ref(quick))
        try box.land(quick)
        #expect(loop.detectedFloating[ids[1]] == .floats(.rule))
        try box.land(quick)
        #expect(loop.detectedFloating[ids[1]] == .floats(.fixedSize))
    }

    /// A rule for another app changes no guess, so a button a sheet
    /// greys afterwards floats nothing.
    @Test("another app's rule forgets no window adopted as tiled")
    func midApplyKeepsATile() throws {
        let (loop, box) = makeMidApply(
            from: FloatRules([], guess: FloatGuess()),
            to: FloatRules(["test.kiwi.other"], guess: FloatGuess())
        )
        defer { loop.stop() }
        loop.reconcileOffMain(pid: quick, app: ref(quick))
        try box.land(quick)
        #expect(box.changed)
        box.fixedSize = true
        try box.land(quick)
        #expect(ids.map { loop.detectedFloating[$0] } == [.tiles, .tiles])
    }
}
