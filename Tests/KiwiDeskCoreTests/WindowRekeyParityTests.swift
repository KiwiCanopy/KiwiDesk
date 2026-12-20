import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

// Forget-proof guard for the WindowID-keyed map list the native-tab
// re-key must migrate (#308, AGENTS.md §5 mirror rule).
// `StateCoordinator.rekey` and `Space.rekey` each hand-enumerate
// every id-keyed container; forgetting one is silent data loss.
// These tests DISCOVER those containers by reflection: a full-state
// scan proves the re-key leaves no reference to the old id (and adds
// the new one), and a count pin fails red when a container is added
// to the fixture without being migrated.
//
// Two limitations, per the parity-test rule. Reflection can only see
// a map once it holds an entry, so an added-but-unpopulated map is
// not caught here — the behavioral `WindowRekeyTests` are the
// round-trip backing that a populated map is actually swapped. And
// `windowContainers` does not recurse into collection *elements*, so
// a container whose element WRAPS the id in a struct
// (`minimizeOrder`, #673) never reaches the count pin — nor does a
// bare id sitting in a struct rather than in any container at all
// (`scrollRest.slot.window`, #966; `DepartedSlot.handedTo`,
// #1387). Only the `String(describing:)` scan sees those, because
// it renders the nested `WindowID` — so `rekeyMigratesMinimized`
// and the fixture's `scrollRest` and linked record are their net
// here, and the count is not.

private let old = WindowID(9001)
private let new = WindowID(9002)

private func window(_ id: WindowID) -> ManagedWindow {
    ManagedWindow(id: id, pid: 7, appName: "App", title: "T")
}

/// A coordinator with the old id populating every WindowID-keyed
/// container reachable from `StateCoordinator` and its spaces.
/// `minimizeOrder` is excluded on purpose: a live tracked window is
/// never also minimized, so that container is covered by its own
/// test below.
private func trackedFixture() -> StateCoordinator {
    var state = StateCoordinator(defaultSpace: SpaceID(1))
    state.apply(.windowCreated(window(WindowID(1))))
    state.apply(.windowCreated(window(old)))
    state.workspaces.withSpace(SpaceID(1)) { space in
        space.stackWeights[old] = 2.0
        space.runSizes[old] = RunSize(share: 0.6, zone: 1)
        space.trackBreaks.insert(old)
        space.handedBreaks.insert(old)
        space.trackWeights[old] = 1.5
        space.runHeads.insert(old)
        space.runTails.insert(old)
        // Not a container — a bare id inside a struct (#966), so
        // the count pin below cannot see it and the
        // `String(describing:)` scan is its only net.
        space.scrollRest = ScrollRest(
            offset: -400,
            focus: old,
            position: 800,
            restingOn: nil
        )
    }
    state.setFloating(old, true)
    state.crossSession.placed.insert(old)
    state.remember(old, in: SpaceID(1))
    state.restoredFrames[old] = .init(
        frame: CGRect(
            x: 1,
            y: 2,
            width: 3,
            height: 4
        )
    )
    state.stickyReachOverrides[old] = true
    state.floatFrames[old] = .init(
        pid: 7,
        frame: CGRect(x: 5, y: 6, width: 7, height: 8)
    )
    state.floatAspects[old] = .init(pid: 7, ratio: 1.5)
    state.tiledOverRule[old] = 7
    state.maximizedFloatReturn[old] = .init(
        pid: 7,
        frame: CGRect(x: 9, y: 9, width: 9, height: 9)
    )
    state.keptIntents[old] = .init(pid: 7, parked: .init(floating: true))
    state.departedSlots[old] = .init(rank: 0)
    state.closedDepartures.insert(old)
    state.departedOwners[old] = .init(
        pid: 1,
        app: "Hidden",
        bundleID: nil,
        kind: .hidden
    )
    state.unjudgedFilings.insert(old)
    state.titledRulePending[old] = Date(timeIntervalSince1970: 1)
    state.focusRecency[old] = .init(pid: 7, tick: 1)
    state.visionFill.drawn.insert(old)
    // A bare id inside a record VALUE (#1387) — the scan's net,
    // not the count's, like `scrollRest`.
    state.departedSlots[WindowID(1)] = .init(rank: 1, handedTo: old)
    state.awayWindows[old] = AwayWindow(
        id: old,
        pid: 1,
        appName: "Away",
        appBundleID: nil,
        nativeSpace: 4
    )
    return state
}

/// The number of WindowID-keyed containers `trackedFixture`
/// populates: `WindowManager.windows`, `rememberedSpaces`,
/// `restoredFrames` (#1362), `userFloated`,
/// `stickyReachOverrides` (#1145), `floatFrames` (#1675),
/// `floatAspects` (#2973), `tiledOverRule` (#2975),
/// `maximizedFloatReturn` (#3036), `keptIntents` (#3846),
/// `departedSlots` (#1207),
/// `awayWindows` (#1146), `closedDepartures` (#1414),
/// `departedOwners` (#3822),
/// `unjudgedFilings` (#1646), `titledRulePending` (#3341),
/// `focusRecency` (#1840),
/// `crossSession.placed` (#1385), `visionFill.drawn` (#3064), plus
/// each space's `windows`, `stackWeights`, `runSizes` (#2709),
/// `trackBreaks`,
/// `handedBreaks` (#1387), `trackWeights`, `runHeads` and
/// `runTails` (#2235).
/// Bumping the fixture
/// with a new id-keyed map
/// must bump this — and then the scan test forces the re-key to
/// clear it. The fixture's `scrollRest` is deliberately NOT
/// counted: it holds a bare id, not a container, so reflection
/// never renders it here (see the limitations above).
private let expectedContainerCount = 27

/// The renderings of every WindowID-keyed container the shared
/// walker (`idContainers`) finds.
private func windowContainers(_ value: Any) -> [String] {
    idContainers(value).map(\.rendered)
}

@Suite("Window re-key map parity (#308)")
struct WindowRekeyParityTests {
    private func hasOld(_ state: StateCoordinator) -> Bool {
        String(describing: state).contains(old.description)
    }

    private func hasNew(_ state: StateCoordinator) -> Bool {
        String(describing: state).contains(new.description)
    }

    @Test("the fixture populates every discoverable id-keyed map")
    func fixtureCoversEveryContainer() {
        let containers = windowContainers(trackedFixture())
        #expect(containers.count == expectedContainerCount)
        // Every discovered container holds the old id — a new map
        // the fixture forgot would show up without it.
        #expect(
            containers.allSatisfy { $0.contains(old.description) }
        )
    }

    @Test("re-key clears the old id from every container")
    func rekeyClearsOld() {
        var state = trackedFixture()
        #expect(hasOld(state))
        state.apply(.windowRekeyed(old, new))
        let containers = windowContainers(state)
        #expect(!hasOld(state))
        #expect(hasNew(state))
        #expect(containers.count == expectedContainerCount)
        #expect(
            containers.allSatisfy { !$0.contains(old.description) }
        )
        #expect(
            containers.allSatisfy { $0.contains(new.description) }
        )
    }

    @Test("re-key migrates the minimize record too")
    func rekeyMigratesMinimized() {
        var state = StateCoordinator(defaultSpace: SpaceID(1))
        state.apply(.windowCreated(window(WindowID(1))))
        state.apply(.windowCreated(window(old)))
        // A minimize-destroy files old into `minimizeOrder` and
        // drops it from the space, so this exercises the one
        // container the tracked fixture cannot hold — and the one
        // the count pin above cannot see (struct element).
        state.apply(.windowDestroyed(old, wasMinimized: true))
        #expect(hasOld(state))
        state.apply(.windowRekeyed(old, new))
        #expect(!hasOld(state))
        #expect(hasNew(state))
    }
}
