import Foundation
import Testing

@testable import KiwiDeskCore

@MainActor
private func makeCore() -> KiwiCore {
    let directory =
        testTemporaryDirectory
        .appendingPathComponent(
            "kiwidesk-track-swap-wrap-\(UUID().uuidString)"
        )
    return makeTestCore(configDirectory: directory)
}

/// Boots `count` windows into the active space, switches it to
/// track mode (seeding one window per track), and focuses
/// `focus`. Returns the space id.
@MainActor
private func makeTrackSpace(
    _ core: KiwiCore,
    windows count: Int,
    focus: WindowID
) -> SpaceID {
    for id in 1...count {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(UInt32(id)),
                    pid: pid_t(id),
                    appName: "App\(id)"
                )
            )
        )
    }
    let space = core.state.workspaces.space(of: WindowID(1))!
    // own_track so mode-entry seeds one window per track — the
    // multi-track fixture these tests exercise. #437 flipped the
    // default to fill-then-spill, whose seed would pack them.
    core.execute(
        "track.set_new_window",
        args: [.string("own_track")]
    )
    core.execute(
        "set_mode",
        args: [.string(space.raw), .string("track")]
    )
    core.state.workspaces.focus(focus, in: space)
    return space
}

/// Merges the seeded one-per-track partition into the given
/// layout: keeps breaks only on the listed heads.
@MainActor
private func setHeads(
    _ core: KiwiCore,
    space: SpaceID,
    heads: [WindowID]
) {
    core.state.workspaces.withSpace(space) {
        $0.trackBreaks = Set(heads)
    }
}

/// A Track swap past the edge (#3755): along a track it pushes,
/// across it a window alone in its track moves the whole track,
/// and one sharing its track trades.
@Suite("Track swap wrap (#3755)", .serialized)
@MainActor
struct TrackSwapWrapTests {
    /// #3755: a window alone in its track moves the whole track
    /// round to the far end, the other tracks shifting along.
    @Test("swap across moves a lone window's track to the far end")
    func swapWrapsLoneTrack() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 3,
            focus: WindowID(3)
        )
        // Index 0 heads implicitly: the move must make it explicit.
        setHeads(core, space: space, heads: [WindowID(2), WindowID(3)])
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("swap", args: [.string("right")])
                .isSuccess
        )
        let after = core.state.workspaces[space]
        #expect(after?.windows == [3, 1, 2].map { WindowID($0) })
        #expect(
            TrackLayout.counts(
                of: after?.windows ?? [],
                breaks: after?.trackBreaks ?? [],
                cap: 0
            ) == [1, 1, 1]
        )
    }

    /// #3755: along its track the window goes round to the
    /// track's far end and the rest close up; the head's break
    /// and width go to whatever heads it now.
    @Test("swap along pushes within the track, keeping its head")
    func swapWrapsWithinTrack() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 4,
            focus: WindowID(4)
        )
        setHeads(core, space: space, heads: [WindowID(2)])
        core.state.workspaces.withSpace(space) {
            $0.trackWeights = [WindowID(2): 0.7]
        }
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("swap", args: [.string("down")])
                .isSuccess
        )
        let after = core.state.workspaces[space]
        #expect(after?.windows == [1, 4, 2, 3].map { WindowID($0) })
        #expect(after?.trackBreaks == [WindowID(4)])
        #expect(after?.trackWeights == [WindowID(4): 0.7])
    }

    /// A handed break's departure record names its holder (#1387),
    /// so a push that would move it trades instead.
    @Test("swap along a track holding a handed break trades")
    func swapWrapTradesOverHandedBreak() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 4,
            focus: WindowID(4)
        )
        setHeads(core, space: space, heads: [WindowID(2)])
        core.state.workspaces.withSpace(space) {
            $0.handedBreaks = [WindowID(2)]
        }
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("swap", args: [.string("down")])
                .isSuccess
        )
        let after = core.state.workspaces[space]
        #expect(after?.windows == [1, 4, 3, 2].map { WindowID($0) })
        #expect(after?.handedBreaks == [WindowID(2)])
    }

    @Test("swap across moves a lone track to the back, too")
    func swapWrapsLoneTrackBackward() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 3,
            focus: WindowID(1)
        )
        // 1 heads implicitly at index 0: at the back it needs its
        // own break.
        setHeads(core, space: space, heads: [WindowID(2), WindowID(3)])
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("swap", args: [.string("left")])
                .isSuccess
        )
        let after = core.state.workspaces[space]
        #expect(after?.windows == [2, 3, 1].map { WindowID($0) })
        #expect(
            TrackLayout.counts(
                of: after?.windows ?? [],
                breaks: after?.trackBreaks ?? [],
                cap: 0
            ) == [1, 1, 1]
        )
    }

    /// #3755: a window sharing its track is a cell, not a card —
    /// across the wrap it trades, as Grid does.
    @Test("swap across from a shared track trades")
    func swapWrapTradesFromSharedTrack() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 3,
            focus: WindowID(3)
        )
        setHeads(core, space: space, heads: [WindowID(2)])
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("swap", args: [.string("right")])
                .isSuccess
        )
        #expect(
            core.state.workspaces[space]?.windows
                == [3, 2, 1].map { WindowID($0) }
        )
    }

    /// A folded overflow track holds a break past its head; moving
    /// it would merge or split tracks, so `push` refuses and the
    /// caller trades (#3755).
    @Test("push refuses a run holding a second break")
    func pushRefusesFoldedRun() {
        var space = Space(id: "1", mode: .track)
        space.windows = [1, 2, 3].map { WindowID($0) }
        space.trackBreaks = [WindowID(2), WindowID(3)]
        let pushed = space.push(
            WindowID(3),
            to: WindowID(2),
            in: [WindowID(2), WindowID(3)]
        )
        #expect(!pushed)
        #expect(space.windows == [1, 2, 3].map { WindowID($0) })
        #expect(space.trackBreaks == [WindowID(2), WindowID(3)])
    }
}
