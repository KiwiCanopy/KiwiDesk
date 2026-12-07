import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Space switch re-issues every frame without probing past
/// the learned bounds (#1488): `force` is an explicit apply,
/// under whose probe verdict every cell asks its window and no
/// plate stands (#3808), and a switch riding it would unplate
/// every return.
/// Display and `min_window_size` pinned (#531, #660).
@Suite("Space switch re-issues without probing (#1488)", .serialized)
@MainActor
struct SpaceSwitchReissueTests {
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let w3 = WindowID(3)

    /// Three own-track windows on a pinned 1200×800 display, w1
    /// carrying a corroborated 700 pt floor its track cannot
    /// hold, so an unforced retile plates it and, focused, opens
    /// it at its size. What a pass ISSUES is read off the
    /// placement ledger, which every frame-set stamps (#1161) —
    /// the state frames stay put with no AX echo to move them.
    private func makeCore() -> KiwiCore {
        let directory =
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwidesk-switch-reissue-\(UUID().uuidString)"
            )
        let core = makeTestCore(configDirectory: directory)
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        #expect(core.tiler.settings.minWindowSizes == MinWindowSizes(all: 300))
        for id in 1...3 {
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
        let space = core.state.workspaces.space(of: w1)!
        core.state.workspaces.ensureSpace(SpaceID(2))
        core.execute(
            "track.set_new_window",
            args: [.string("own_track")]
        )
        core.execute(
            "set_mode",
            args: [.string(space.raw), .string("track")]
        )
        for asked in [CGFloat(500), CGFloat(450)] {
            for _ in 0..<2 {
                core.tiler.boundLearner.recordAsk(
                    w1,
                    size: CGSize(width: asked, height: 700)
                )
                core.tiler.boundLearner.observe(
                    w1,
                    currentSize: CGSize(width: 700, height: 700),
                    settledRead: true
                )
            }
        }
        #expect(core.tiler.sizeBound(for: w1)?.minWidth == 700)
        core.state.workspaces.focus(w1, in: space)
        core.retile()
        return core
    }

    /// Whether w1's cell is plated in its Space.
    private func isPlated(_ core: KiwiCore) -> Bool {
        guard let space = core.state.workspaces.space(of: w1)
        else { return false }
        return core.tiler.cellPlates[space]?[w1] != nil
    }

    @Test("Coming back to a Space keeps the plate")
    func returnKeepsThePlate() throws {
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        core.execute("focus_space", args: [.string("2")])
        core.execute("focus_space", args: [.string("1")])
        // The ledger's clock is frozen by `makeTestCore`, so the
        // bound cannot pass between the stamp and this read
        // (tests.md, #1456).
        let issued = { (id: WindowID) in
            core.tiler.placements.recent(id)
        }
        let floored = try #require(issued(w1))
        #expect(floored.width >= 700 - 0.5)
        #expect(isPlated(core))
    }

    @Test("Coming back re-issues frames the echoes already report")
    func returnReissuesSettledFrames() throws {
        // The re-issue half: with every state frame already at
        // its slot an event pass has nothing to issue, so the
        // return's frames reach the ledger only because the
        // switch re-issues past the "already there" check —
        // the park's corner stamp would otherwise stand.
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        for (id, frame) in core.tiler.calculatedFrames(
            state: core.state
        ) {
            core.state.apply(.windowResized(id, frame))
        }
        core.execute("focus_space", args: [.string("2")])
        let parked = try #require(
            core.tiler.placements.recent(w1)
        )
        core.execute("focus_space", args: [.string("1")])
        let returned = try #require(
            core.tiler.placements.recent(w1)
        )
        #expect(returned != parked)
        #expect(returned.width >= 700 - 0.5)
    }

    @Test("An explicit apply still probes past the bounds")
    func explicitApplyProbes() throws {
        // The half the switch gave up, kept for the apply that
        // asked for it (#1055): every cell asks its window.
        guard NSScreen.main != nil else { return }
        let core = makeCore()
        #expect(isPlated(core))
        core.retile(pass: .apply)
        #expect(!isPlated(core))
    }
}
