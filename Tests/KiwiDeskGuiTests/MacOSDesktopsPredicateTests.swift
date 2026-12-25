import Foundation
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The half a source scan cannot reach: what the macOS Desktops
/// section's predicates RESOLVE to (#2655). Inverting the drawer's
/// `hasRows` once deleted every Desktop row with every needle, the
/// census parity and the resolver suite green — a positive
/// substring names the branch, never the predicate inside it
/// (guard-prover, 2026-09-04).
///
/// Main-actor spend (tests.md): a few `makeTestModel` builds and
/// `ShortcutsFamilyRows` fixtures. No source scan, no filesystem
/// walk, no AppKit measurement.
@MainActor
@Suite("macOS Desktops section predicates")
struct MacOSDesktopsPredicateTests {
    private func expander(
        desktops: [Int],
        moves: Set<String> = []
    ) -> ShortcutsFamilyRows {
        ShortcutsFamilyRows(
            spaces: [],
            icons: [:],
            desktops: .init(desktops: desktops, boundMoves: moves),
            resizeStep: 40,
            layerNames: [KeyLayer.defaultName],
            currentLayer: KeyLayer.defaultName
        )
    }

    private func binding(_ lua: String) -> KeyBinding {
        KeyBinding(combo: "ctrl+alt+1", lua: lua, kind: .navigation)
    }

    @Test("the section draws over rows, and is removed over none")
    func hasRowsFollowsTheFamilies() {
        #expect(MacOSDesktopsGroup.hasRows(expander(desktops: [1, 2])))
        // The drawer only over a move that has a key (#4233).
        #expect(
            !MacOSDesktopsGroup.movesHaveRows(expander(desktops: [1, 2]))
        )
        #expect(
            MacOSDesktopsGroup.movesHaveRows(
                expander(
                    desktops: [1, 2],
                    moves: ["KiwiDesk.move_to_desktop(2)"]
                )
            )
        )
        // No bridge and nothing bound: the families expand to
        // nothing, so the section is removed rather than greyed.
        #expect(!MacOSDesktopsGroup.hasRows(expander(desktops: [])))
        #expect(
            !MacOSDesktopsGroup.movesHaveRows(expander(desktops: []))
        )
    }

    /// The draft's list and search's, for one model.
    private func drawn(
        _ draft: [KeyBinding],
        saved: [KeyBinding] = [],
        movable: Bool = true
    ) -> (rows: [String], searched: Bool) {
        let model = makeTestModel()
        model.canMoveToDesktops = movable
        model.config.layers = [
            KeyLayer(name: KeyLayer.defaultName),
            KeyLayer(name: "media", bindings: draft),
        ]
        model.cleanConfig.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: saved)
        ]
        let expander = ShortcutsFamilyRows.ofDraft(
            model,
            layer: KeyLayer.defaultName
        )
        let rows = expander.renderedRows(for: .shortcuts(.moveToDesktop))
        #expect(
            MacOSDesktopsGroup.movesHaveRows(expander) == !rows.isEmpty
        )
        return (rows.map(\.lua), model.desktopMovesDrawn)
    }

    /// Exactly the commands with a key, in any layer, ordered by
    /// Desktop, on every macOS alike (#4233). Go to Desktop is seeded
    /// on every install, so it draws no move.
    @Test("a move row draws only for a command that has a key")
    func movesFollowTheExactCommand() {
        let go = binding("KiwiDesk.focus_desktop(1)")
        let follow = binding("KiwiDesk.move_to_desktop_and_follow(3)")
        let plain = binding("KiwiDesk.move_to_desktop(4)")
        for movable in [true, false] {
            let none = drawn([go], movable: movable)
            #expect(none.rows.isEmpty && !none.searched)
            // The follow of a lower Desktop leads, and no unbound
            // twin joins it.
            let two = drawn([plain, follow], movable: movable)
            #expect(two.rows == [follow.lua, plain.lua])
            #expect(two.searched)
        }
        // An unrecorded row is not a binding.
        var blank = plain
        blank.combo = ""
        #expect(drawn([blank]).rows.isEmpty)
    }

    /// Clearing the key deletes the draft's binding; the row and the
    /// drawer stay until Save, or the recorder would leave under the
    /// user's hand.
    @Test("a row cleared in the draft stays until Save")
    func clearedRowStays() {
        let plain = binding("KiwiDesk.move_to_desktop(2)")
        let cleared = drawn([], saved: [plain])
        #expect(cleared.rows == [plain.lua])
        #expect(cleared.searched)
    }
}

/// The section's own reachability (#1125, #2655). The census path
/// refuses a bridge-gated ROW at `indexes` (`DesktopBridgeRowSearchTests`),
/// but a catalog declaration carries no gate and reaches the index
/// through `extras` — so without the register search returned the
/// door to a capability the Mac has none of (guard-prover,
/// 2026-09-04).
///
/// Main-actor spend (tests.md): one index build over the catalog
/// per reach asked, cached per locale and reach. No source scan,
/// no filesystem walk.
@MainActor
@Suite("macOS Desktops search reachability")
struct MacOSDesktopsSearchTests {
    private func doorIDs() -> Set<String> {
        [
            SettingsCatalog.shortcuts.desktopsSection.id,
            SettingsCatalog.shortcuts.desktopMoves.control.id,
        ]
    }

    private func indexedDoors(
        moves: Bool,
        switch switches: Bool
    ) -> Set<String> {
        let reach = DesktopCapability(
            drive: false,
            // What this Mac can move decides nothing here (#4233).
            move: !moves,
            switch: switches
        )
        return Set(
            SettingsSearchIndex.rows(reach, desktopMovesDrawn: moves)
                .compactMap(\.anchor.anchor)
        )
        .intersection(doorIDs())
    }

    @Test("the section is offered only where it leads somewhere")
    func doorsFollowTheCapability() {
        LocalizationManager.shared.select("en")
        // The moves drawer follows its own rows.
        #expect(
            indexedDoors(moves: true, switch: true) == doorIDs(),
            "both names are search rows where a move has a key"
        )
        // Switching by key alone (#3931) draws the section and no
        // moves drawer.
        #expect(
            indexedDoors(moves: false, switch: true)
                == [SettingsCatalog.shortcuts.desktopsSection.id]
        )
        #expect(
            indexedDoors(moves: false, switch: false).isEmpty,
            Comment(
                rawValue: "a name indexed on a Mac that draws "
                    + "no section lands on nothing"
            )
        )
        // The register is what the filter reads, so an emptied
        // one is the same defect wearing a different shape.
        #expect(
            SettingsSearchIndex.moveGatedControls
                .union(SettingsSearchIndex.switchGatedControls)
                == doorIDs()
        )
    }

    /// The switch cue is a census row inside the section, so it
    /// is refused at `indexes` on the same bridge question — a
    /// hit for it would land on a section nothing draws.
    @Test("the switch cue is indexed only where its section draws")
    func cueFollowsTheBridge() {
        LocalizationManager.shared.select("en")
        func indexed(drive: Bool) -> Bool {
            let reach = DesktopCapability(
                drive: drive,
                move: false,
                switch: false
            )
            return SettingsSearchIndex.rows(reach).contains {
                $0.key == .shortcuts(.desktopCue)
            }
        }
        #expect(indexed(drive: true))
        #expect(!indexed(drive: false))
    }
}
