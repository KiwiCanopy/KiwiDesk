import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Lua binding open in its row's well (#4152): what Cancel puts
/// back, what closes the well, and what outlives it.
@Suite("Lua well (#4152)", .serialized)
@MainActor
struct LuaWellTests {
    private static let layer = KeyLayer.defaultName

    private static func model() -> (SettingsModel, KeyBinding, KeyBinding) {
        let model = makeTestModel()
        let tea = KeyBinding(
            combo: "ctrl+alt+t",
            lua: "tea()",
            kind: .custom,
            desc: "Tea timer"
        )
        let coffee = KeyBinding(lua: "coffee()", kind: .custom)
        model.config.layers = [
            KeyLayer(name: layer, bindings: [tea, coffee]),
            KeyLayer(name: "Gaming", bindings: []),
        ]
        return (model, tea, coffee)
    }

    private static func rows(_ model: SettingsModel) -> [KeyBinding] {
        model.config.layers[0].bindings
    }

    @Test("typing goes to the draft, Cancel puts text and group back")
    func cancelRestores() {
        let (model, tea, coffee) = Self.model()
        model.openLuaWell(tea.id)
        model.writeLuaWell(\.lua, "two()", of: tea.id)
        model.writeLuaWell(\.group, "Kitchen", of: tea.id)
        #expect(Self.rows(model)[0].lua == "two()")
        #expect(Self.rows(model)[0].group == "Kitchen")
        // The row's other fields are not the well's to restore.
        model.config.layers[0].bindings[0].desc = "Tea"
        model.cancelLuaWell()
        #expect(model.nav.luaWell == nil)
        #expect(Self.rows(model)[0].lua == tea.lua)
        #expect(Self.rows(model)[0].group == tea.group)
        #expect(Self.rows(model)[0].desc == "Tea")
        #expect(Self.rows(model)[1] == coffee)
    }

    @Test("closing keeps the text, and a late field write is refused")
    func closeKeeps() {
        let (model, tea, coffee) = Self.model()
        model.openLuaWell(tea.id)
        model.writeLuaWell(\.lua, "two()", of: tea.id)
        model.closeLuaWell()
        #expect(Self.rows(model)[0].lua == "two()")
        model.writeLuaWell(\.lua, "late()", of: tea.id)
        #expect(Self.rows(model)[0].lua == "two()")
        // Another row's open well admits no write to this one.
        model.openLuaWell(coffee.id)
        model.writeLuaWell(\.lua, "late()", of: tea.id)
        #expect(Self.rows(model)[0].lua == "two()")
    }

    @Test("Cancel removes a new row only while it is still empty")
    func cancelNew() {
        let (model, _, _) = Self.model()
        for named in [false, true] {
            let fresh = KeyBinding(kind: .custom)
            model.config.layers[0].bindings.append(fresh)
            model.openLuaWell(fresh.id, isNew: true)
            model.writeLuaWell(\.lua, "new()", of: fresh.id)
            if named { model.config.layers[0].bindings[2].desc = "Mine" }
            model.cancelLuaWell()
            #expect(Self.rows(model).count == (named ? 3 : 2))
        }
        #expect(Self.rows(model).last?.desc == "Mine")
        #expect(Self.rows(model).last?.lua.isEmpty == true)
        // An old row that happens to be empty stays.
        let empty = KeyBinding(kind: .custom)
        model.config.layers[0].bindings = [empty]
        model.openLuaWell(empty.id)
        model.cancelLuaWell()
        #expect(Self.rows(model).count == 1)
    }

    @Test("a Save keeps the well, and Cancel then goes back to it")
    func saveMovesTheSeed() throws {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: Self.layer,
                bindings: [KeyBinding(lua: "tea()", kind: .custom)]
            )
        ]
        try core.guiConfigStore.save(config)
        let model = makeTestModel(core: core)
        model.reload()
        let id = try #require(Self.rows(model).first?.id)
        model.openLuaWell(id)
        model.writeLuaWell(\.lua, "saved()", of: id)
        try core.guiConfigStore.save(model.config)
        model.reload()
        #expect(model.nav.luaWell?.id == id)
        model.writeLuaWell(\.lua, "later()", of: id)
        model.cancelLuaWell()
        #expect(Self.rows(model)[0].lua == "saved()")
        // A reload that changes the row, as Revert does, closes it.
        model.openLuaWell(id)
        model.writeLuaWell(\.lua, "dropped()", of: id)
        model.reload()
        #expect(model.nav.luaWell == nil)
    }

    @Test("another layer or part closes the well; naming the same keeps it")
    func pageMovesClose() {
        let (model, tea, _) = Self.model()
        model.openLuaWell(tea.id)
        model.nav.shortcutsLayer = Self.layer
        model.nav.shortcutsSegment = .builtIn
        #expect(model.nav.luaWell != nil)
        model.nav.shortcutsLayer = "Gaming"
        #expect(model.nav.luaWell == nil)
        model.openLuaWell(tea.id)
        model.nav.shortcutsSegment = .personal
        #expect(model.nav.luaWell == nil)
        // Neither moves in the reset, so it closes the well itself.
        model.nav.shortcutsLayer = nil
        model.nav.shortcutsSegment = nil
        model.openLuaWell(tea.id)
        model.nav.resetSurfaces()
        #expect(model.nav.luaWell == nil)
        model.openLuaWell(tea.id)
        model.selectEditTarget("Another profile")
        #expect(model.nav.luaWell == nil)
    }

    @Test("a filter keeps the open row, counts it no match, then holds it")
    func filterHolds() {
        LocalizationManager.shared.select("en")
        let (model, tea, _) = Self.model()
        let hold = ShortcutsFilterHold()
        func ask(_ text: String, open: String?) -> ShortcutsFilter {
            hold.filter(
                text,
                layer: Self.layer,
                segment: .personal,
                open: open,
                words: .english,
                entries: ShortcutsFilterRows.of(
                    model,
                    expander: .ofDraft(model, layer: Self.layer),
                    bindings: model.shortcutsLayerBindings,
                    layer: Self.layer
                ).all
            )
        }
        let id = tea.id.uuidString
        let open = ask("zzz", open: id)
        #expect(open.ids == [id])
        #expect(open.parts == [.luaBindings])
        #expect(open.count == 0)
        #expect(open.foundNone)
        // Closed under the same text, it stays under the hand.
        #expect(ask("zzz", open: nil).ids == [id])
        #expect(ask("zzzz", open: nil).ids.isEmpty)
        let match = ask("tea", open: id)
        #expect(match.count == 1)
        #expect(!match.foundNone)
    }

    @Test("a filter clearing never folds the drawer a well was opened in")
    func drawerStays() {
        let memory = ShortcutsDrawerMemory()
        let drawer = "lua"
        for opened in [false, true] {
            memory.forget()
            _ = memory.arrive(drawer, isOpen: false, atRest: false, text: "t")
            if opened { memory.keepOpen(drawer) }
            #expect(
                memory.typed(drawer, isOpen: true, from: "t", to: "")
                    == opened
            )
        }
    }

    @Test("the clicked line keeps its place, or rises for its well")
    func lineAnchor() throws {
        let place = ShortcutRowPlace(top: 100, height: 30, viewport: 630)
        #expect(place.anchor(swapping: false, room: 250) == nil)
        let held = try #require(place.anchor(swapping: true, room: 250))
        #expect(held.y * 600 == 100)
        let low = ShortcutRowPlace(top: 580, height: 30, viewport: 630)
        let raised = try #require(low.anchor(swapping: false, room: 250))
        #expect(abs(raised.y * 600 - 350) < 0.001)
        // By default the well also clears the save pill.
        let clear = try #require(low.anchor(swapping: false))
        #expect(
            abs(
                clear.y * 600
                    - (600 - LuaWell.room - SettingsMetrics.savePillClearance)
            ) < 0.001
        )
        // No room for the whole well: the line goes to the top.
        let small = ShortcutRowPlace(top: 90, height: 30, viewport: 200)
        #expect(small.anchor(swapping: false, room: 250)?.y == 0)
        #expect(
            ShortcutRowPlace(top: 0, height: 30, viewport: 20)
                .anchor(swapping: true) == nil
        )
    }
}
