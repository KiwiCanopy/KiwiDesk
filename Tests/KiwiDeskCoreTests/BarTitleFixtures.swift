import AppKit
import Foundation

@testable import KiwiDeskCore

// Shared fixtures for the bar-title suites
// (`BarTitleRefreshTests`, `BarTitleRefreshOutputTests`,
// `BarTitleTextTests`), registered in `.claude/rules/tests-helpers.md`'s
// shared-helper list.
//
// The copy count is not the argument (§2.4 keeps duplication
// that merely costs lines). The painted-bar builders below are
// shared because a drifted copy would weaken a guard: the gate
// reads only what `sync` ACCEPTED, and `sync` drops a bar with
// no items or a sub-1x1 strip without a word, so a copy that
// falls under either filter tests a bar nobody paints.

@MainActor
func makeBarCore() -> KiwiCore {
    let directory =
        testTemporaryDirectory
        .appendingPathComponent(
            "kiwidesk-tests-\(UUID().uuidString)"
        )
    return makeTestCore(configDirectory: directory)
}

func titledWindow(
    _ id: UInt32,
    app: String = "Finder",
    title: String
) -> ManagedWindow {
    ManagedWindow(
        id: WindowID(id),
        pid: 100,
        appName: app,
        title: title,
        isFloating: false
    )
}

// MARK: - Painted bars

// The title-refresh gate reads what the managers PAINTED, so its
// fixtures hand the managers a bar directly rather than seeding
// state and hoping a driver builds one. `sync` is the drivers'
// own entry point, so nothing here bypasses production code — it
// starts one step later, with no screen to match and no
// WindowServer to ask.

let barTitleDisplay = DisplayID(7)

/// Pins the shelf glide short for a test that awaits a landing — a
/// PIN every writer writes alike and none restores, so no suite's
/// restore can leave another's value behind across an `await`
/// (tests.md ▸ process-global state, #3307). A core-driven test pins the
/// setting instead, since `updateBars()` derives the glide from it.
@MainActor
func pinShelfGlide() {
    BarMotion.shelfGlide = 0.05
}

/// Pins the reveal at its shipped length for a test that plays one,
/// a PIN as `pinShelfGlide` is: every test core's `updateBars()`
/// writes `BarMotion.revealLength` from its own pace, and one left
/// at Off or an instant reveal plays no reveal at all (#3307).
@MainActor
func pinRevealLength() {
    BarMotion.revealLength = AnimationSettings().revealSeconds(
        at: AppWideSettings()
    )
}
let barTitleStrip = CGRect(x: 0, y: 0, width: 1440, height: 28)

func appBarItem(
    _ id: UInt32,
    text: String,
    count: Int = 1
) -> AppBarOverlay.Item {
    AppBarOverlay.Item(
        id: WindowID(id),
        text: text,
        icon: nil,
        count: count
    )
}

@MainActor
func paintedAppBar(
    edge: AppBarEdge = .top,
    items: [AppBarOverlay.Item]
) -> AppBarManager.Bar {
    var style = AppBarLook()
    style.edge = edge
    // Pinned (tests.md #660): the default flipped on in #1369 and
    // `glassEnabled` picks the hosting mode, so an unpinned leaf
    // would change what `sync` is handed per host.
    style.liquidGlass = false
    return AppBarManager.Bar(
        placement: PlacementID(display: barTitleDisplay, area: 0),
        space: SpaceID("1"),
        items: items,
        activeIndex: 0,
        strip: barTitleStrip,
        style: style,
        capAxis: barTitleStrip.width
    )
}

/// `spaces` Spaces on the fixture strip; `glass` takes the plain
/// Liquid Glass finish (`GlassFillOnTopTests`).
@MainActor
func paintedSpaceBar(
    edge: AppBarEdge = .top,
    front: WindowID?,
    spaces: Int = 1,
    glass: Bool = false
) -> SpaceBarManager.Bar {
    var style = SpaceBarLook()
    style.edge = edge
    style.showFrontApp = front != nil
    // Both pinned in BOTH arms (tests.md #660): the leaf's default
    // is on since #1369, and the shape's is plain — a fixture that
    // reasons from either would move with a retune.
    style.liquidGlass = glass
    style.backgroundStyle = .plain
    return SpaceBarManager.Bar(
        placement: PlacementID(display: barTitleDisplay, area: 0),
        items: (1...max(spaces, 1)).map { n in
            SpaceBarOverlay.Item(
                space: SpaceID(String(n)),
                spaceGlyph: .text(String(n), tinted: true),
                apps: [],
                active: n == 1,
                after: .none
            )
        },
        frontApp: front.map { _ in
            SpaceBarItemView.App(
                name: "Finder",
                icon: nil,
                glyph: nil,
                focused: true,
                count: 1
            )
        },
        frontWindow: front,
        strip: barTitleStrip,
        style: style,
        stateMarkColors: StateMarkColors(
            sticky: "#ffffff",
            floating: "#ffffff",
            pocket: "#ffffff"
        )
    )
}
