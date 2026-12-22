import Foundation
import Testing

@testable import KiwiDeskCore

/// #888's definition: "Desktop N activates" means the MAIN
/// display's current Desktop became N.
///
/// Serialized, and every body synchronous `@MainActor` — the
/// fixture drives process-global DEBUG overrides, and
/// `.serialized` binds per suite, so set-assert-reset in one hop
/// is what keeps the #888 suites from racing each other. An
/// `async` body opens the window the serialization does not
/// close. The fixture is `DesktopAuthorityFixture.swift`.
@Suite("Main-display Desktop authority (#888)", .serialized)
@MainActor
struct DesktopAuthorityTests {
    @Test("The active Desktop is the main display's current one")
    func mainAnswers() {
        defer { resetAuthorityOverrides() }
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-A"
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        #expect(topology.activeDesktopNumber() == 1)
        // A secondary display's swipe moves the answer nowhere.
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 21
        )
        #expect(topology.activeDesktopNumber() == 1)
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 11,
            secondaryCurrent: 21
        )
        #expect(topology.activeDesktopNumber() == 2)
    }

    @Test("An unresolvable main display falls back to the global read")
    func fallsBack() {
        defer { resetAuthorityOverrides() }
        // Main UUID absent from the snapshot (shared mode's
        // synthetic managed display, an unplugged screen): the
        // global active space answers. `activeSpaceIDOverride` is
        // pinned because that fallback reads it — unpinned, this
        // fixture would reach the live WindowServer.
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-X"
        NativeSpaces.activeSpaceIDOverride = 20
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        #expect(topology.activeDesktopNumber() == 3)
    }

    @Test("A fullscreen Desktop on the main display is nil")
    func fullscreenIsNil() {
        defer { resetAuthorityOverrides() }
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-A"
        NativeSpaces.spacesOverride = [
            authoritySpace(10, display: "UUID-A"),
            authoritySpace(
                99,
                display: "UUID-A",
                current: true,
                isUser: false
            ),
            authoritySpace(20, display: "UUID-B", current: true),
        ]
        #expect(topology.activeDesktopNumber() == nil)
    }

    /// The snapshot answers the authority AND the per-display
    /// current Spaces from ONE reading — the property the switch
    /// handler and the event emit both rest on, since two
    /// readings taken moments apart can disagree about which
    /// display switched.
    @Test("One snapshot carries the authority and every display")
    func snapshotIsOneReading() {
        defer { resetAuthorityOverrides() }
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-A"
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 11,
            secondaryCurrent: 20
        )
        let snapshot = topology.desktopSnapshot()
        #expect(snapshot.authority == 2)
        #expect(snapshot.mainUUID == "UUID-A")
        #expect(snapshot.currentSpaces["UUID-A"] == 11)
        #expect(snapshot.currentSpaces["UUID-B"] == 20)
        // Numbering inside the snapshot, so a consumer cannot
        // number a Space in a topology the authority was not
        // counted in.
        #expect(snapshot.number(of: 20) == 3)
    }

    /// The Desktops a binding can fire on: the main display's,
    /// carrying their GLOBAL Mission Control numbers (#888).
    /// Narrowing which Desktops are offered must never renumber
    /// them — a row reading "Desktop 1" that wrote a binding on
    /// another Desktop would be worse than the over-offer it
    /// fixes.
    @Test("The main display's Desktops keep their global numbers")
    func mainDesktopsKeepGlobalNumbers() {
        defer { resetAuthorityOverrides() }
        // SkyLight lists the SECONDARY display first, so the main
        // display's Desktops are 3 and 4 — the case a positional
        // answer would get wrong.
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-A"
        NativeSpaces.spacesOverride = [
            authoritySpace(20, display: "UUID-B", current: true),
            authoritySpace(21, display: "UUID-B"),
            authoritySpace(10, display: "UUID-A", current: true),
            authoritySpace(11, display: "UUID-A"),
        ]
        #expect(
            topology.desktopSnapshot().mainDisplayDesktops
                == [3, 4]
        )
    }

    /// Shared mode and no-SkyLight: every Desktop is the main
    /// display's, so the answer degenerates to all of them —
    /// exactly the pre-#888 offer.
    @Test("An unnameable main display offers every Desktop")
    func unnameableMainOffersEverything() {
        defer { resetAuthorityOverrides() }
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-X"
        NativeSpaces.activeSpaceIDOverride = 10
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        #expect(
            topology.desktopSnapshot().mainDisplayDesktops
                == [1, 2, 3, 4]
        )
    }

    /// A fullscreen space on the main screen is not a Desktop a
    /// binding can name, so it is not offered — and it does not
    /// shift the numbers of the ones that are.
    ///
    /// **Stated limitation** (`guard-prover`, 2026-08-18):
    /// deleting `mainDisplayDesktops`' own `&& $0.isUser` clause
    /// in isolation does NOT red this test, because
    /// `NativeSpaces.number(of:in:)` filters to user spaces
    /// itself and the `compactMap` drops the nil it returns for a
    /// fullscreen space. The clause is defence in depth, not the
    /// only filter. What this test does catch is a change to how
    /// the numbers are DERIVED — positional numbering, or a
    /// bypass of `number(of:)` — which is the failure that
    /// actually shifts the offered Desktops.
    @Test("A fullscreen space is not an offered Desktop")
    func fullscreenIsNotOffered() {
        defer { resetAuthorityOverrides() }
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-A"
        NativeSpaces.spacesOverride = [
            authoritySpace(10, display: "UUID-A", current: true),
            authoritySpace(
                99,
                display: "UUID-A",
                isUser: false
            ),
            authoritySpace(11, display: "UUID-A"),
            authoritySpace(20, display: "UUID-B", current: true),
        ]
        #expect(
            topology.desktopSnapshot().mainDisplayDesktops
                == [1, 2]
        )
    }

    /// A Desktop VERB reaches every screen, so the list a
    /// keybinding is offered is every user Desktop — not the
    /// main display's, which is the narrower answer a profile
    /// binding takes (#888).
    ///
    /// Pinned against the same secondary-listed-first topology
    /// as `mainDesktopsKeepGlobalNumbers`, so the two answers
    /// are visibly different over ONE arrangement: the narrow
    /// one is [3, 4] there and this one is all four. A change
    /// that pointed the shortcut rows at the narrow list would
    /// otherwise look right on every single-screen machine.
    @Test("Every user Desktop is bindable, not the main one's")
    func userDesktopsSpanEveryScreen() {
        defer { resetAuthorityOverrides() }
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-A"
        NativeSpaces.spacesOverride = [
            authoritySpace(20, display: "UUID-B", current: true),
            authoritySpace(21, display: "UUID-B"),
            authoritySpace(10, display: "UUID-A", current: true),
            authoritySpace(11, display: "UUID-A"),
        ]
        let snapshot = topology.desktopSnapshot()
        #expect(snapshot.userDesktops == [1, 2, 3, 4])
        #expect(snapshot.mainDisplayDesktops == [3, 4])
    }

    /// A fullscreen space carries no Mission Control number, so
    /// it is not bindable and does not shift the ones that are.
    ///
    /// **Stated limitation**, the same one
    /// `fullscreenIsNotOffered` records one accessor over:
    /// deleting `userDesktops`' own `.filter(\.isUser)` does NOT
    /// red this, because `NativeSpaces.number(of:in:)` filters
    /// to user spaces itself and the `compactMap` drops the nil
    /// it returns. That clause is defence in depth. What this
    /// DOES catch is a change to how the numbers are derived —
    /// positional numbering, or a bypass of `number(of:)` —
    /// which is the failure that actually shifts which Desktops
    /// a shortcut offers.
    @Test("A fullscreen space is not a bindable Desktop")
    func fullscreenIsNotBindable() {
        defer { resetAuthorityOverrides() }
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-A"
        NativeSpaces.spacesOverride = [
            authoritySpace(10, display: "UUID-A", current: true),
            authoritySpace(99, display: "UUID-B", isUser: false),
            authoritySpace(20, display: "UUID-B", current: true),
        ]
        #expect(
            topology.desktopSnapshot().userDesktops == [1, 2]
        )
    }

    /// The #670 verdict, per display and inside the snapshot: the
    /// bar-sync arm asks about the MAIN display, not about
    /// whatever holds focus.
    @Test("The user-space verdict answers per display")
    func verdictIsPerDisplay() {
        defer { resetAuthorityOverrides() }
        var topology = SpaceTopology()
        topology.pinnedMainUUID = "UUID-A"
        NativeSpaces.spacesOverride = [
            authoritySpace(
                99,
                display: "UUID-A",
                current: true,
                isUser: false
            ),
            authoritySpace(20, display: "UUID-B", current: true),
        ]
        let snapshot = topology.desktopSnapshot()
        #expect(!snapshot.currentSpaceIsUser(on: "UUID-A"))
        #expect(snapshot.currentSpaceIsUser(on: "UUID-B"))
        // An unknown display counts as user: standing down needs
        // positive evidence, never a lookup miss.
        #expect(snapshot.currentSpaceIsUser(on: "UUID-X"))
        #expect(snapshot.currentSpaceIsUser(on: nil))
    }

    /// `authoritySnapshot` reads through the core it is handed: a
    /// main display other than the fixture's default must show.
    @Test("The fixture snapshot reads the core's main display")
    func fixtureSnapshotReadsTheCore() {
        defer { resetAuthorityOverrides() }
        let core = makeAuthorityCore()
        core.desktopMemory.topology.pinnedMainUUID = "UUID-B"
        let snapshot = authoritySnapshot(core)
        #expect(snapshot.mainUUID == "UUID-B")
        #expect(snapshot.authority == 3)
    }
}
