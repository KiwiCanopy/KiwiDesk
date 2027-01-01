import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// `move_to_window` puts one window beside another by id (#4528),
/// through the reorder of its own Space or a Space move. On the main
/// actor for `KiwiCore`: one core per case, a few commands, no AppKit
/// view, and an animation that is cancelled, never awaited.
@Suite("move_to_window (#4528)", .serialized)
@MainActor
struct MoveToWindowTests {
    private static let one = SpaceID("1")
    private static let two = SpaceID("2")

    /// Space 1 (active): 1, 2, 3 focused. Space 2: 4, 5.
    private func makeCore(twoIn mode: LayoutMode = .bsp) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-beside-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 875)
        }
        for raw in [UInt32(1), 2, 3] {
            core.state.apply(.windowCreated(window(raw)))
        }
        for raw in [UInt32(4), 5] {
            core.state.windows.upsert(window(raw))
            core.state.workspaces.add(id(raw), to: Self.two)
        }
        core.state.workspaces.withSpace(Self.two) { $0.mode = mode }
        #expect(core.focusedWindowID == id(3))
        return core
    }

    private func window(_ raw: UInt32) -> ManagedWindow {
        ManagedWindow(id: id(raw), pid: 9_001, appName: "A")
    }

    private func id(_ raw: UInt32) -> WindowID { WindowID(900_000 + raw) }

    private func row(_ core: KiwiCore, _ space: SpaceID) -> [UInt32] {
        (core.state.workspaces[space]?.windows ?? []).map {
            $0.raw - 900_000
        }
    }

    @discardableResult
    private func move(
        _ core: KiwiCore,
        _ side: String,
        _ target: UInt32,
        _ window: UInt32? = nil,
        follow: Bool = false
    ) -> CommandResponse {
        core.execute(
            follow ? "move_to_window_and_follow" : "move_to_window",
            args: [.number(Double(id(target).raw)), .string(side)]
                + (window.map { [.number(Double(id($0).raw))] } ?? [])
        )
    }

    @Test("the focused window reorders within its Space")
    func reorders() {
        let core = makeCore()
        #expect(move(core, "before", 1).isSuccess)
        #expect(row(core, Self.one) == [3, 1, 2])
        #expect(core.focusedWindowID == id(3))
        #expect(move(core, "after", 3, 2).isSuccess)
        #expect(row(core, Self.one) == [3, 2, 1])
        #expect(core.focusedWindowID == id(3))
    }

    @Test("from another Space it moves over, beside the one named")
    func crosses() {
        let core = makeCore()
        #expect(move(core, "before", 5, 1).isSuccess)
        #expect(row(core, Self.one) == [2, 3])
        #expect(row(core, Self.two) == [4, 1, 5])
        #expect(core.state.workspaces.activeSpace == Self.one)
        #expect(core.focusedWindowID == id(3))
    }

    /// The Space's own rule would open a track of its own.
    @Test("in a Track space it joins the track of the one named")
    func joinsTheTrack() {
        let core = makeCore(twoIn: .track)
        core.state.workspaces.withSpace(Self.two) {
            $0.trackBreaks = [id(4), id(5)]
        }
        #expect(move(core, "after", 4, 1).isSuccess)
        #expect(row(core, Self.two) == [4, 1, 5])
        #expect(
            core.state.workspaces[Self.two]?.trackBreaks == [id(4), id(5)]
        )
    }

    enum Loan: CaseIterable { case holderGoes, headTaken, headTakenFromAway }

    /// Window 3 holds hidden window 2's column and width.
    @Test(
        "a hidden column's width comes back with its window (#4236)",
        arguments: Loan.allCases
    )
    func returnsTheLoan(_ loan: Loan) {
        let core = makeCore()
        core.state.workspaces.withSpace(Self.one) {
            $0.mode = .track
            $0.trackBreaks = [id(1), id(2)]
            $0.trackWeights = [id(2): 1.5]
        }
        core.handle(.windowHidden(id(2)))
        let held = core.state.workspaces[Self.one]
        #expect(held?.handedBreaks == [id(3)])
        #expect(held?.trackWeights == [id(3): 1.5])
        let response =
            switch loan {
            case .holderGoes: move(core, "after", 1, 3)
            case .headTaken: move(core, "before", 3, 1)
            case .headTakenFromAway: move(core, "before", 3, 4)
            }
        #expect(response.isSuccess)
        #expect(core.state.workspaces[Self.one]?.trackWeights == [:])
        core.handle(.windowCreated(window(2)))
        #expect(
            core.state.workspaces[Self.one]?.trackWeights == [id(2): 1.5]
        )
    }

    @Test("a follow goes to the window, in its Space and in another")
    func follows() {
        let core = makeCore()
        #expect(move(core, "after", 2, 1, follow: true).isSuccess)
        #expect(row(core, Self.one) == [2, 1, 3])
        #expect(core.focusedWindowID == id(1))
        #expect(move(core, "after", 4, follow: true).isSuccess)
        #expect(row(core, Self.two) == [4, 1, 5])
        #expect(core.state.workspaces.activeSpace == Self.two)
        #expect(core.focusedWindowID == id(1))
        // Already there: it only goes there.
        core.execute("focus_space", args: [.string("1")])
        #expect(move(core, "after", 4, 1, follow: true).isSuccess)
        #expect(core.focusedWindowID == id(1))
    }

    @Test("a window from a Space without tiling tiles beside its target")
    func fromUntiled() {
        let core = makeCore()
        core.state.workspaces.withSpace(Self.one) { $0.mode = .floating }
        #expect(move(core, "after", 4, 1).isSuccess)
        #expect(row(core, Self.two) == [4, 1, 5])
    }

    @Test("one undo takes the move back")
    func undoes() {
        let core = makeCore()
        move(core, "before", 1)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(row(core, Self.one) == [1, 2, 3])
    }

    /// #150, #193: it stands in the middle of a pile unstacked.
    @Test(
        "a move in or out of the shown row arms its z-order restore",
        .enabled(if: NSScreen.main != nil),
        arguments: ["scrolling", "track"],
        [true, false]
    )
    func armsRestore(_ mode: String, into: Bool) throws {
        let screen = try #require(NSScreen.screens.first)
        let core = makeCore()
        core.execute("set_mode", args: [.string("1"), .string(mode)])
        core.execute("scroll.set_slot_size", args: [.number(900)])
        if mode == "track" {
            core.state.workspaces.withSpace(Self.one) {
                $0.trackBreaks = []
            }
            // Wider than the area: the one pile a scrolled run leaves
            // (#2235).
            core.execute("set_min_window_size", args: [.number(1500)])
        }
        core.tiler.animation.cancelAll(snapToTargets: true)
        // Holds a scheduled restore pending instead of firing it.
        core.tiler.animation.animate(
            window: WindowID(999),
            on: screen,
            from: CGRect(x: 0, y: 0, width: 100, height: 100),
            to: CGRect(x: 800, y: 0, width: 100, height: 100)
        )
        core.pendingZOrderRestore = false
        #expect(
            (into ? move(core, "before", 2, 4) : move(core, "after", 4, 1))
                .isSuccess
        )
        #expect(core.tiler.animation.activeCount > 0)
        #expect(core.pendingZOrderRestore)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    enum Broken: CaseIterable {
        case itself, unknown, side, floats, targetFloats, untiled
        case fullScreen, fullScreenAtHome, targetFullScreen
        case pocketed, sticky, visiting, visits
    }

    @Test(
        "what has no place beside another is refused",
        arguments: Broken.allCases
    )
    func refuses(_ broken: Broken) {
        let core = makeCore()
        func change(_ raw: UInt32, _ write: (inout ManagedWindow) -> Void) {
            var window = window(raw)
            write(&window)
            core.state.windows.upsert(window)
        }
        var (side, target, moved) = ("after", UInt32(4), UInt32(1))
        switch broken {
        case .itself: target = 1
        case .unknown: target = 77
        case .side: side = "left"
        case .floats: change(1) { $0.isFloating = true }
        case .targetFloats: change(4) { $0.isFloating = true }
        case .untiled:
            core.state.workspaces.withSpace(Self.two) {
                $0.mode = .floating
            }
        case .fullScreen: change(1) { $0.isFullscreen = true }
        case .fullScreenAtHome:
            change(1) { $0.isFullscreen = true }
            target = 2
        case .targetFullScreen: change(4) { $0.isFullscreen = true }
        case .pocketed:
            core.state.workspaces.remove(id(4))
        case .sticky: change(1) { $0.stickyScope = .global }
        case .visiting:
            // Shown in Space 1, a member of Space 2.
            change(4) { $0.stickyScope = .global }
            moved = 5
        case .visits:
            change(4) { $0.stickyScope = .global }
            (target, moved) = (5, 4)
        }
        let before = [Self.one, Self.two].map { row(core, $0) }
        #expect(!move(core, side, target, moved).isSuccess, "\(broken)")
        #expect([Self.one, Self.two].map { row(core, $0) } == before)
    }
}
