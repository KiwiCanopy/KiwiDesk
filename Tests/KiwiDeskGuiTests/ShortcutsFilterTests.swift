import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Which rows of the Shortcuts page a filter leaves (#4152).
@Suite("Shortcuts filter (#4152)", .serialized)
@MainActor
struct ShortcutsFilterTests {
    init() { LocalizationManager.shared.select("en") }

    private static func model() -> SettingsModel {
        let model = makeTestModel()
        model.config.spaces = [SpaceID("1"), SpaceID("2")]
        model.config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "control+option+h",
                        lua: KeybindingCatalog.focusDirections[0].lua,
                        kind: .navigation
                    ),
                    KeyBinding(
                        combo: "control+option+t",
                        lua: "do_a_thing()",
                        kind: .custom,
                        desc: "Tea timer"
                    ),
                ]
            )
        ]
        return model
    }

    private static func rows(_ model: SettingsModel) -> ShortcutsFilterRows {
        let layer = KeyLayer.defaultName
        return .of(
            model,
            expander: .ofDraft(model, layer: layer),
            bindings: model.shortcutsLayerBindings,
            layer: layer
        )
    }

    private static func ask(
        _ hold: ShortcutsFilterHold,
        _ text: String,
        _ model: SettingsModel,
        segment: ShortcutsSegment = .builtIn
    ) -> ShortcutsFilter {
        hold.filter(
            text,
            layer: KeyLayer.defaultName,
            segment: segment,
            words: .english,
            entries: rows(model).all
        )
    }

    private static func row(_ key: SettingKey, _ model: SettingsModel)
        throws -> String
    {
        try #require(
            ShortcutsFamilyRows.ofDraft(model, layer: KeyLayer.defaultName)
                .rows(for: key)?.first?.lua
        )
    }

    /// A key placed on the page and read by no entry would vanish
    /// under every filter.
    @Test("every census key of the page has a named entry or its own list")
    func censusIsCovered() {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        let rows = Self.rows(model)
        let entries = rows.all
        var walked = 0
        for key in SettingKey.allCases {
            guard let area = key.placement.area,
                SettingsDestination(area: area) == .shortcuts,
                !ShortcutsFilterRows.ownLists.contains(key)
            else { continue }
            walked += 1
            // A family with no row now has nothing to find.
            if let drawn = rows.expander.rows(for: key), drawn.isEmpty {
                continue
            }
            // `ShortcutsFilterDrawnTests` holds the cue's own.
            if key == .shortcuts(.desktopCue), !rows.drawsDesktopCue {
                continue
            }
            // A run's leader lists its followers' rows.
            let run = ShortcutsRowOrder.interleavedRuns.first {
                $0.contains(key)
            }
            let mounts = run?.first ?? key
            #expect(entries.contains { $0.key == mounts }, "\(key.id)")
        }
        #expect(walked > 40)
        for entry in entries where entry.counts {
            #expect(
                entry.names.contains { !$0.isEmpty }
                    || entry.part == .keySequences,
                "\(entry.id) has no name"
            )
        }
    }

    @Test("a name and a shortcut both find a row, and nothing else stays")
    func nameAndKeys() throws {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        let focus = KeybindingCatalog.focusDirections[0].lua
        let byKeys = Self.ask(ShortcutsFilterHold(), "⌃⌥H", model)
        #expect(byKeys.ids == [focus])
        #expect(byKeys.parts == [.focus])
        #expect(byKeys.count == 1)
        #expect(byKeys.shows(.shortcuts(.focusDir)))
        #expect(!byKeys.shows(.shortcuts(.focusWrap)))
        #expect(byKeys.shows(ShortcutsPagePart.conflictBanner))
        let wrap = Self.ask(ShortcutsFilterHold(), "wrap around", model)
        #expect(wrap.keys == [.shortcuts(.focusWrap)])
    }

    @Test("a matching title keeps every row under it")
    func titlesKeepTheirRows() throws {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        let title = SettingsCatalog.shortcuts.kiwiHubKeys.text
        let filter = Self.ask(ShortcutsFilterHold(), title, model)
        for key in ShortcutsRowOrder.kiwiHubAtRest {
            #expect(filter.shows(key), "\(key.id)")
        }
        let card = Self.ask(ShortcutsFilterHold(), "size & float", model)
        #expect(
            card.shown(ShortcutsRowOrder.sizeAndFloatAtRest)
                == ShortcutsRowOrder.sizeAndFloatAtRest
        )
        let off = Self.ask(ShortcutsFilterHold(), "tiling off", model)
        #expect(off.shows(anyOf: TilingOffBlock.keys))
        #expect(off.shown(TilingOffBlock.keys).count == 4)
    }

    /// Recording, clearing or adding under the filter removes
    /// nothing until the text, the layer or the part changes.
    @Test("a row joins and never leaves while the text stands")
    func rowsAreHeld() throws {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        let hold = ShortcutsFilterHold()
        let focus = KeybindingCatalog.focusDirections[0].lua
        #expect(Self.ask(hold, "⌃⌥H", model).ids == [focus])
        model.config.layers[0].bindings[0].combo = "option+j"
        #expect(Self.ask(hold, "⌃⌥H", model).ids == [focus])
        // Another row takes the chord and joins.
        let other = KeybindingCatalog.swapDirections[0].lua
        model.config.layers[0].bindings.append(
            KeyBinding(
                combo: "control+option+h",
                lua: other,
                kind: .navigation
            )
        )
        #expect(Self.ask(hold, "⌃⌥H", model).ids == [focus, other])
        // New text works the matches out afresh.
        #expect(Self.ask(hold, "⌃⌥H ", model).ids == [focus, other])
        #expect(Self.ask(hold, "ctrl alt h", model).ids == [other])
    }

    @Test("a row added under the filter is drawn")
    func addedRowJoins() throws {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        let hold = ShortcutsFilterHold()
        let before = Self.ask(hold, "add binding", model, segment: .personal)
        #expect(before.ids == [ShortcutsFilterEntry.addLua])
        #expect(before.count == 0)
        let fresh = KeyBinding(kind: .custom)
        model.config.layers[0].bindings.append(fresh)
        let after = Self.ask(hold, "add binding", model, segment: .personal)
        #expect(after.ids.contains(fresh.id.uuidString))
    }

    @Test("the other part's matches are counted, never drawn")
    func otherPart() {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        let filter = Self.ask(ShortcutsFilterHold(), "tea", model)
        #expect(filter.ids.isEmpty)
        #expect(filter.elsewhere == 1)
        let personal = Self.ask(
            ShortcutsFilterHold(),
            "tea",
            model,
            segment: .personal
        )
        #expect(personal.parts == [.luaBindings])
        #expect(personal.elsewhere == 0)
        // Lua text is never matched.
        let lua = Self.ask(ShortcutsFilterHold(), "do_a_thing", model)
        #expect(lua.elsewhere == 0)
    }

    @Test("a key sequence is found by the name its row draws")
    func sequenceName() {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        let named = KeyBinding(
            combo: "control+option+w",
            kind: .sequence,
            label: "Resize keys",
            steps: []
        )
        model.config.layers[0].bindings.append(named)
        let filter = Self.ask(
            ShortcutsFilterHold(),
            "resize keys",
            model,
            segment: .personal
        )
        #expect(filter.ids == [named.id.uuidString])
    }

    @Test("off, everything is shown")
    func off() {
        let filter = Self.ask(ShortcutsFilterHold(), "  ", Self.model())
        #expect(filter == .off)
        #expect(filter.shows("anything"))
        #expect(filter.shows(ShortcutsPagePart.pocket))
    }

    @Test("a chip leaves with its card")
    func chips() {
        LocalizationManager.shared.select("en")
        let filter = Self.ask(ShortcutsFilterHold(), "⌃⌥H", Self.model())
        #expect(
            ShortcutsJumpGroup.shown(desktopsDrawn: true, filter: filter)
                == [.focus]
        )
    }

    @Test("a landing on a named row clears the filter first")
    func landingClears() {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        model.nav.shortcutsFilter = "tea"
        model.shortcutsPage.built = [.focus]
        model.showShortcutsSegment(
            holding: SettingsCatalog.shortcuts.focusKeys.id
        )
        #expect(model.nav.shortcutsFilter.isEmpty)
        #expect(model.shortcutsPage.built.isEmpty)
        #expect(!model.clearShortcutsFilter())
    }
}
