import CoreGraphics
import Foundation

@testable import KiwiDeskCore

// The #888 authority suites' shared fixture: the topology they
// pin, in one file because the suites were split off a single one
// at the §2.1 ceiling. No assertions live here.
//
// **Every suite built on this pins the whole machine surface.**
// A `handleDesktopChange` fixture reaches `CGMainDisplayID`,
// `CGDisplayCreateUUIDFromDisplayID` and SkyLight's per-display
// reads on top of the space topology, so `pinTwoDisplays(core)`
// sets all of them, the display-UUID read on that core: a fixture
// that pinned only the spaces was deterministic by luck — unknown
// ids count as user (#670) — and would have started reading the
// developer's real desks the day that default changed (review,
// 2026-08-18).

@MainActor
func makeAuthorityCore() -> KiwiCore {
    makeTestCore(
        configDirectory:
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwi-core-\(UUID().uuidString)"
            )
    )
}

@MainActor
func connectAuthority(_ core: KiwiCore, _ displays: [Display]) {
    for display in displays {
        core.state.workspaces.upsertDisplay(display)
    }
}

func authorityDisplay(
    _ id: UInt32,
    _ name: String,
    x: CGFloat = 0
) -> Display {
    Display(
        id: DisplayID(id),
        name: name,
        frame: CGRect(x: x, y: 0, width: 100, height: 100)
    )
}

func authoritySpace(
    _ id: UInt64,
    display: String,
    current: Bool = false,
    isUser: Bool = true,
    identity: DesktopIdentity? = nil
) -> NativeSpace {
    NativeSpace(
        id: id,
        displayUUID: display,
        isCurrent: current,
        isUser: isUser,
        identity: identity
    )
}

/// Two displays, two Desktops each: A carries Desktops 1–2
/// (spaces 10, 11), B carries Desktops 3–4 (spaces 20, 21).
func authorityTopology(
    mainCurrent: UInt64,
    secondaryCurrent: UInt64
) -> [NativeSpace] {
    [
        authoritySpace(
            10,
            display: "UUID-A",
            current: mainCurrent == 10
        ),
        authoritySpace(
            11,
            display: "UUID-A",
            current: mainCurrent == 11
        ),
        authoritySpace(
            20,
            display: "UUID-B",
            current: secondaryCurrent == 20
        ),
        authoritySpace(
            21,
            display: "UUID-B",
            current: secondaryCurrent == 21
        ),
    ]
}

/// Pins a two-display fixture's display reads on `core`: which
/// display is main, and how a `DisplayID` maps to a SkyLight UUID
/// (#4171). The active Space is the suite's to pin
/// (`topology.pinnedActiveSpace`), since not every caller wants
/// one; the user-space verdict is the core's own (#4056).
@MainActor
func pinTwoDisplays(_ core: KiwiCore) {
    core.desktopMemory.topology.pinnedMainUUID = authorityMainUUID
    core.desktopMemory.readDisplayUUID = { id in
        id == DisplayID(1) ? "UUID-A" : "UUID-B"
    }
}

/// The main display's UUID in the #888 fixture.
let authorityMainUUID = "UUID-A"

/// A snapshot over the #888 topology, pinned on `core` or, without
/// one, on a topology naming the fixture's main display, so a
/// forgotten core cannot change the answer. For the readers that
/// take one (#1230's `virtualSpaceTarget`).
@MainActor
func authoritySnapshot(
    _ core: KiwiCore? = nil,
    mainCurrent: UInt64 = 10,
    secondaryCurrent: UInt64 = 20
) -> DesktopSnapshot {
    let spaces = authorityTopology(
        mainCurrent: mainCurrent,
        secondaryCurrent: secondaryCurrent
    )
    guard let core else {
        var fixture = SpaceTopology.pinnedOnly
        fixture.pinnedMainUUID = authorityMainUUID
        fixture.pinnedSpaces = spaces
        return fixture.desktopSnapshot()
    }
    core.desktopMemory.topology.pinnedSpaces = spaces
    return core.desktopMemory.topology.desktopSnapshot()
}

/// Both halves of the switched screens' move, as the handler's arms
/// call them, without the retile that needs a host screen.
@MainActor
func switchScreens(
    _ core: KiwiCore,
    _ diff: DisplaySwitch,
    in snapshot: DesktopSnapshot
) {
    core.rememberSwitchedScreens(diff, in: snapshot)
    _ = core.showSwitchedScreens(diff, in: snapshot)
}
