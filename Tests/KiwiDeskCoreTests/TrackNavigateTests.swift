import Foundation
import Testing

@testable import KiwiDeskCore

@MainActor
private func makeCore() -> KiwiCore {
    let directory =
        testTemporaryDirectory
        .appendingPathComponent(
            "kiwidesk-track-nav-\(UUID().uuidString)"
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

/// Track focus/swap stepping (#128): along the axis within the
/// track, across it between tracks; wrap is the #168 twin.
@Suite("Track navigation (#128)", .serialized)
@MainActor
struct TrackNavigateTests {
    @Test("Across-axis focus jumps to the adjacent track")
    func acrossFocus() {
        let core = makeCore()
        _ = makeTrackSpace(core, windows: 3, focus: WindowID(1))
        #expect(
            core.execute("focus", args: [.string("right")])
                .isSuccess
        )
        #expect(core.activeSpace?.focused == WindowID(2))
    }

    @Test("Along-axis focus steps within the track")
    func alongFocus() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 3,
            focus: WindowID(2)
        )
        // Two tracks: [1] [2, 3].
        setHeads(core, space: space, heads: [WindowID(2)])
        // The focus wrap defaults on; this pins the dead end.
        core.execute("set_focus_wrap", args: [.string("off")])
        #expect(
            core.execute("focus", args: [.string("down")])
                .isSuccess
        )
        #expect(core.activeSpace?.focused == WindowID(3))
        // At the track's end without wrap: falls through and
        // fails (nothing below the track).
        #expect(
            !core.execute("focus", args: [.string("down")])
                .isSuccess
        )
    }

    @Test("Wrap: along the axis wraps within the track")
    func wrapWithinTrack() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 3,
            focus: WindowID(3)
        )
        setHeads(core, space: space, heads: [WindowID(2)])
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("focus", args: [.string("down")])
                .isSuccess
        )
        // Past the track's last (3) lands on its first (2) —
        // not on another track.
        #expect(core.activeSpace?.focused == WindowID(2))
    }

    @Test("Wrap: across the axis wraps last to first track")
    func wrapAcrossTracks() {
        let core = makeCore()
        _ = makeTrackSpace(core, windows: 3, focus: WindowID(3))
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("focus", args: [.string("right")])
                .isSuccess
        )
        #expect(core.activeSpace?.focused == WindowID(1))
    }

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
    /// track's far end and the rest close up; the head's break,
    /// handed mark and width go to whatever heads it now.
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
            $0.handedBreaks = [WindowID(2)]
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
        #expect(after?.handedBreaks == [WindowID(4)])
        #expect(after?.trackWeights == [WindowID(4): 0.7])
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

    @Test("Across-axis swap trades windows between tracks")
    func acrossSwap() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 2,
            focus: WindowID(1)
        )
        #expect(
            core.execute("swap", args: [.string("right")])
                .isSuccess
        )
        #expect(
            core.state.workspaces[space]?.windows
                == [WindowID(2), WindowID(1)]
        )
        // Boundaries stayed at the slots.
        #expect(
            core.state.workspaces[space]?.trackBreaks
                == Set([WindowID(1), WindowID(2)])
        )
    }
}

/// `move_to_track` (#128): joining neighbors, opening edge
/// tracks, and refusing no-ops.
@Suite("move_to_track (#128)", .serialized)
@MainActor
struct MoveToTrackTests {
    @Test("Moves the focused window into the adjacent track")
    func joinsNeighbor() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 3,
            focus: WindowID(1)
        )
        // Tracks [1] [2] [3] → move 1 next: [2] holds 1 too.
        #expect(
            core.execute(
                "move_to_track",
                args: [.string("next")]
            ).isSuccess
        )
        let after = core.state.workspaces[space]!
        #expect(
            after.windows == [
                WindowID(2), WindowID(1), WindowID(3),
            ]
        )
        #expect(
            after.trackBreaks.contains(WindowID(2))
                && after.trackBreaks.contains(WindowID(3))
        )
        #expect(!after.trackBreaks.contains(WindowID(1)))
    }

    @Test("Past the edge opens a new track")
    func opensEdgeTrack() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 3,
            focus: WindowID(2)
        )
        setHeads(core, space: space, heads: [WindowID(3)])
        // Tracks [1, 2] [3] → move 2 prev: new first track.
        #expect(
            core.execute(
                "move_to_track",
                args: [.string("prev")]
            ).isSuccess
        )
        let after = core.state.workspaces[space]!
        #expect(
            after.windows == [
                WindowID(2), WindowID(1), WindowID(3),
            ]
        )
        // Three tracks now: [2] [1] [3].
        #expect(
            TrackLayout.counts(
                of: after.windows,
                breaks: after.trackBreaks,
                cap: 0
            ) == [1, 1, 1]
        )
    }

    @Test("A lone edge window going outward is a no-op")
    func edgeNoOp() {
        let core = makeCore()
        _ = makeTrackSpace(core, windows: 2, focus: WindowID(2))
        #expect(
            !core.execute(
                "move_to_track",
                args: [.string("next")]
            ).isSuccess
        )
    }

    @Test("The cap blocks opening past the overflow track (#192)")
    func capBlocks() {
        let core = makeCore()
        let space = makeTrackSpace(
            core,
            windows: 2,
            focus: WindowID(2)
        )
        // Two tracks [1][2] at the floor — one normal track plus
        // the overflow track, two on screen (#1354) — already at
        // the cap: no third track can open.
        setHeads(core, space: space, heads: [WindowID(2)])
        core.execute(
            "track.set_limit",
            args: [.number(Double(TrackParams.minLimit))]
        )
        #expect(
            !core.execute(
                "move_to_track",
                args: [.string("next")]
            ).isSuccess
        )
    }

    @Test("Compass directions are rejected (prev/next only)")
    func directionsRejected() {
        let core = makeCore()
        _ = makeTrackSpace(core, windows: 2, focus: WindowID(1))
        let response = core.execute(
            "move_to_track",
            args: [.string("down")]
        )
        #expect(!response.isSuccess)
        #expect(response.error == "expected prev|next")
    }
}
