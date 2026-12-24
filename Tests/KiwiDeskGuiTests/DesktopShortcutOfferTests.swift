import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// WHICH macOS Desktops get a keybinding row (#884's verbs, GUI
/// half).
///
/// The offer is `live ∪ bound`, **per family**: every Desktop
/// that exists, plus every Desktop a binding for THAT family's
/// verb names — so a shortcut survives its screen being
/// unplugged instead of going invisible (#92's argument one noun
/// over), while a binding never conjures a row for a verb the
/// user did not bind.
///
/// `DesktopAwayRowTests` holds what an offered-but-absent row
/// LOOKS like; this holds which Desktops are in the list at all.
/// Split at the §2.1 ceiling.
@Suite("Desktop shortcut offers")
@MainActor
struct DesktopShortcutOfferTests {

    /// A macOS with no Desktop bridge draws NO Desktop rows —
    /// `KiwiCore.bindableDesktops` answers an empty list there,
    /// and an empty list is what makes the three families draw
    /// nothing. Offering them would offer three verbs that
    /// refuse on this machine and can never do otherwise.
    @Test("no Desktops means no Desktop rows")
    func withoutDesktopsNothingIsOffered() {
        let expander = ShortcutsFamilyRows(
            spaces: ["1"],
            icons: [:],
            desktops: KeybindingCatalog.DesktopOffer.none,
            resizeStep: 42,
            layerNames: [KeyLayer.defaultName],
            currentLayer: KeyLayer.defaultName
        )
        for key in Self.desktopFamilies {
            #expect(expander.rows(for: key)?.isEmpty == true)
        }
    }

    /// A binding keeps its row when its Desktop stops existing.
    ///
    /// This is the Desktop answer to #92. A Desktop number is
    /// macOS topology, not user data: unplug a screen and
    /// Desktops 3–5 are gone, while the binding that named one
    /// is still Carbon-registered, still blocks the recorder,
    /// and would have no row for the duplicate-combo block's
    /// "Go to" to reach. `offeredDesktops` is the union that
    /// keeps it, and both surfaces consume it.
    @Test("a bound Desktop is offered even when it is gone")
    func aBoundDesktopSurvivesItsScreen() {
        let focusBinding = KeyBinding(
            combo: "ctrl+alt+5",
            lua: "KiwiDesk.focus_desktop(5)",
            kind: .navigation
        )
        let offer = KeybindingCatalog.desktopOffer(
            live: [1, 2],
            bindings: [focusBinding],
            movable: true
        )
        #expect(offer.desktops == [1, 2, 5])
        #expect(offer.absent == [5])
        // And with the bridge absent entirely, the bound one is
        // still the only thing offered — an empty live list is
        // the capability answer, not a reason to drop a row the
        // user authored.
        #expect(
            KeybindingCatalog.desktopOffer(
                live: [],
                bindings: [focusBinding],
                movable: true
            ).desktops == [5]
        )
        // A live Desktop the bindings also name is offered once,
        // and is not away.
        let live = KeybindingCatalog.desktopOffer(
            live: [1, 5],
            bindings: [focusBinding],
            movable: true
        )
        #expect(live.desktops == [1, 5])
        #expect(live.absent.isEmpty)
    }

    /// A Desktop stays in the list for as long as any shortcut names
    /// it, whichever verb that is.
    ///
    /// Asserted from EACH of the three verbs. A move row draws only
    /// for its own command (#4233), so Go to is what stays.
    @Test("any one binding keeps the Desktop's Go to row")
    func aBindingKeepsTheDesktop() {
        for lua in [
            "KiwiDesk.focus_desktop(5)",
            "KiwiDesk.move_to_desktop(5)",
            "KiwiDesk.move_to_desktop_and_follow(5)",
        ] {
            let offer = KeybindingCatalog.desktopOffer(
                live: [1, 2],
                bindings: [
                    KeyBinding(
                        combo: "ctrl+alt+cmd+5",
                        lua: lua,
                        kind: .navigation
                    )
                ],
                movable: true
            )
            #expect(
                offer.desktops == [1, 2, 5],
                Comment(rawValue: "\(lua) dropped a row")
            )
            #expect(offer.absent == [5])
            let expander = ShortcutsFamilyRows(
                spaces: ["1"],
                icons: [:],
                desktops: offer,
                resizeStep: 42,
                layerNames: [KeyLayer.defaultName],
                currentLayer: KeyLayer.defaultName
            )
            #expect(
                expander.rows(for: .shortcuts(.focusDesktop))?.count == 3
            )
            let moves = expander.renderedRows(
                for: .shortcuts(.moveToDesktop)
            )
            #expect(
                moves.map(\.lua)
                    == (lua.contains("move") ? [lua] : [])
            )
        }
    }

    /// Where KiwiDesk switches Desktops and moves no window (#3931),
    /// a move row is drawn only to show and clear a bound one.
    @Test("with no moves, only bound move rows remain, dimmed")
    func movesUnavailable() {
        func offer(_ luas: [String]) -> KeybindingCatalog.DesktopOffer {
            KeybindingCatalog.desktopOffer(
                live: [1, 2],
                bindings: luas.map {
                    KeyBinding(
                        combo: "ctrl+alt+cmd+5",
                        lua: $0,
                        kind: .navigation
                    )
                },
                movable: false
            )
        }
        func rows(
            _ offer: KeybindingCatalog.DesktopOffer,
            _ key: SettingKey
        ) -> [String] {
            let expander = ShortcutsFamilyRows(
                spaces: ["1"],
                icons: [:],
                desktops: offer,
                resizeStep: 42,
                layerNames: [KeyLayer.defaultName],
                currentLayer: KeyLayer.defaultName
            )
            return (expander.rows(for: key) ?? []).map(\.lua)
        }
        let plain = offer(["KiwiDesk.focus_desktop(1)"])
        #expect(rows(plain, .shortcuts(.focusDesktop)).count == 2)
        #expect(rows(plain, .shortcuts(.moveToDesktop)).isEmpty)
        #expect(rows(plain, .shortcuts(.moveToDesktopFollow)).isEmpty)
        let bound = offer(["KiwiDesk.move_to_desktop(2)"])
        #expect(
            rows(bound, .shortcuts(.moveToDesktop))
                == ["KiwiDesk.move_to_desktop(2)"]
        )
        #expect(rows(bound, .shortcuts(.moveToDesktopFollow)).isEmpty)
        #expect(bound.absent.isEmpty)
    }

    /// A Desktop on screen is never "not connected": the row says
    /// what this macOS cannot do, in Settings and the sheet alike.
    @Test("a move row this macOS refuses says so")
    func movesUnavailableSaysWhy() throws {
        LocalizationManager.shared.select("en")
        let binding = KeyBinding(
            combo: "ctrl+alt+cmd+2",
            lua: "KiwiDesk.move_to_desktop(2)",
            kind: .navigation
        )
        let follow = KeyBinding(
            combo: "ctrl+alt+cmd+3",
            lua: "KiwiDesk.move_to_desktop_and_follow(2)",
            kind: .navigation
        )
        let expander = ShortcutsFamilyRows(
            spaces: ["1"],
            icons: [:],
            desktops: KeybindingCatalog.desktopOffer(
                live: [1, 2],
                bindings: [binding, follow],
                movable: false
            ),
            resizeStep: 42,
            layerNames: [KeyLayer.defaultName],
            currentLayer: KeyLayer.defaultName
        )
        for key in [
            SettingKey.shortcuts(.moveToDesktop),
            .shortcuts(.moveToDesktopFollow),
        ] {
            let rows = try #require(expander.rows(for: key))
            #expect(rows.map(\.unavailable) == [.noMoves])
        }
        let reference = ShortcutsReferenceBuilder.build(
            layer: KeyLayer(name: KeyLayer.defaultName, bindings: [binding]),
            spaces: ["1"],
            spaceIcons: [:],
            desktops: [1, 2],
            movesToDesktops: false,
            resizeStep: 50,
            layerNames: [KeyLayer.defaultName]
        )
        #expect(reference.unavailable.map(\.gap) == [.noMoves])
        let caption = try #require(ShortcutGap.caption(for: [.noMoves]))
        #expect(caption == ShortcutGap.noMoves.hint)
        #expect(caption != ShortcutGap.caption(for: [.away]))
        #expect(ShortcutGap.caption(for: []) == nil)
    }

    /// The builder defaults to a Mac that moves windows, so its one
    /// caller is read in source.
    @Test("KiwiHub's shortcuts read whether this macOS moves windows")
    func sheetReadsTheCapability() throws {
        let path = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Jump/"
                    + "JumpPanelController+Shortcuts.swift"
            )
        let source = SourceScan.stripComments(
            try String(contentsOf: path, encoding: .utf8)
        )
        #expect(source.contains("movesToDesktops: core.canMoveToDesktops"))
    }

    private static let desktopFamilies: [SettingKey] = [
        .shortcuts(.focusDesktop),
        .shortcuts(.moveToDesktop),
        .shortcuts(.moveToDesktopFollow),
    ]
}
