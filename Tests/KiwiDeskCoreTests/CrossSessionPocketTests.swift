import AppKit
import Testing

@testable import KiwiDeskCore

private typealias F = BootRestoreFixture

/// A window put in the pocket while the cross-session match is
/// open stays there: the pocket belongs to no Space (#4261).
@Suite("Cross-session match beside the pocket (#4261)", .serialized)
@MainActor
struct CrossSessionPocketTests: CrossSessionFixture {
    @Test(
        "The title pass leaves a pocketed window in the pocket",
        .enabled(if: NSScreen.main != nil),
        arguments: [false, true]
    )
    func titlePass(pocketed: Bool) throws {
        let core = try settledCore(pocketing: pocketed)
        #expect(core.state.isPocketed(WindowID(20)) == pocketed)
        #expect(space(core, 20) == (pocketed ? nil : F.hidden))
    }

    /// A hide forgets the window and the unhide reports it as an
    /// arrival, which the open match may claim.
    @Test(
        "A pocketed window its app hides comes back into the pocket",
        .enabled(if: NSScreen.main != nil)
    )
    func arrival() throws {
        let core = try settledCore(pocketing: true)
        let waiting = core.state.crossSession.pending.map(\.title)
        try #require(waiting == ["Preview"])
        core.handle(.windowHidden(WindowID(20)))
        try #require(core.state.windows[WindowID(20)] == nil)
        core.handle(.windowCreated(window(20, "com.ide", "Preview")))
        #expect(core.state.isPocketed(WindowID(20)))
        #expect(core.state.rememberedSpaces[WindowID(20)] == nil)
        #expect(core.state.crossSession.pending.map(\.title) == waiting)
        // The control: a window of that title still takes the record.
        core.handle(.windowCreated(window(22, "com.ide", "Preview")))
        #expect(space(core, 22) == F.hidden)
    }

    /// Window 20 belongs in the hidden Space by its title and is
    /// scanned into the shown one, then the title pass runs.
    private func settledCore(pocketing: Bool) throws -> KiwiCore {
        let core = try #require(
            boot([
                window(20, "com.ide", "Preview"),
                window(21, "com.ide", "IDE"),
            ])
        )
        leave(
            previous([
                (F.shown, "com.ide", "IDE"),
                (F.hidden, "com.ide", "Preview"),
            ]),
            in: core
        )
        arrange(core)
        try #require(space(core, 20) == F.shown)
        core.state.workspaces.focus(WindowID(20), in: F.shown)
        if pocketing {
            try #require(core.execute("pocket").isSuccess)
            try #require(core.state.isPocketed(WindowID(20)))
            try #require(space(core, 20) == nil)
        }
        core.state.workspaces.focus(WindowID(21), in: F.shown)
        core.crossSessionSettlePass()
        return core
    }
}
