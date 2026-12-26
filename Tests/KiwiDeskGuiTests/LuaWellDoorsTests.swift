import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What moves the page or the row under an open Lua well (#4152): a
/// value still being typed lands first, a row's ↺ takes the well with
/// it, and a refused Save gives it back.
@Suite("Lua well doors (#4152)", .serialized)
@MainActor
struct LuaWellDoorsTests {
    private static func model() throws -> (SettingsModel, UUID) {
        let core = makeTestCore()
        core.onLog = { _ in }
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(lua: "old()", kind: .custom)]
            ),
            KeyLayer(name: "Gaming", bindings: []),
        ]
        try core.guiConfigStore.save(config)
        let model = makeTestModel(core: core)
        model.reload()
        model.pickRoot(.advanced)
        model.navigate(to: .shortcuts)
        return (model, try #require(row(model)?.id))
    }

    private static func row(_ model: SettingsModel) -> KeyBinding? {
        model.config.layers.first?.bindings.first
    }

    /// Set by hand: `openLuaWell` would spend the turn's one commit.
    private static func open(_ model: SettingsModel, _ id: UUID) {
        model.nav.openRow = .lua(
            OpenLuaWell(id: id, lua: "old()", group: "")
        )
    }

    private static let doors:
        [(String, @MainActor @Sendable (SettingsModel) -> Void)] = [
            ("layer", { $0.pickShortcutsLayer("Gaming") }),
            ("part", { $0.pickShortcutsPart(.personal) }),
            ("page", { $0.navigate(to: .general) }),
            ("root", { $0.pickRoot(.simple) }),
            ("profile", { $0.selectEditTarget("Another profile") }),
            ("done", { $0.closeLuaWell() }),
        ]

    @Test("every door lands the group being typed, then closes")
    func doorsLandTyping() throws {
        for (name, door) in Self.doors {
            let (model, id) = try Self.model()
            Self.open(model, id)
            var landed: String?
            let token = NotificationCenter.default.addObserver(
                forName: .settingsCommitField,
                object: model,
                queue: nil
            ) { _ in
                MainActor.assumeIsolated {
                    model.writeLuaWell(\.group, "Kitchen", of: id)
                    landed = Self.row(model)?.group
                }
            }
            defer { NotificationCenter.default.removeObserver(token) }
            door(model)
            #expect(landed == "Kitchen", "\(name) dropped the typing")
            #expect(model.nav.luaWell == nil, "\(name) left it open")
        }
    }

    /// The page moves in the view's `onChange`, too late to commit.
    @Test("a landing lands the group being typed before it is asked")
    func landingCommitsFirst() throws {
        let (model, id) = try Self.model()
        Self.open(model, id)
        model.nav.pendingReveal = nil
        var asked: Bool?
        let token = NotificationCenter.default.addObserver(
            forName: .settingsCommitField,
            object: model,
            queue: nil
        ) { _ in
            MainActor.assumeIsolated {
                model.writeLuaWell(\.group, "Kitchen", of: id)
                asked = model.nav.pendingReveal != nil
            }
        }
        defer { NotificationCenter.default.removeObserver(token) }
        model.land(on: SettingsAnchor(destination: .general))
        #expect(asked == false)
        #expect(Self.row(model)?.group == "Kitchen")
        #expect(model.nav.pendingReveal != nil)
    }

    @Test("a click folding the drawer closes the well before it folds")
    func foldCloses() throws {
        let page = try Self.squashed("Sections/ShortcutsSection")
        #expect(
            page.contains(
                "summary:luaSummary,"
                    + "onToggle:{if!$0{model.closeLuaBindingWell()}})"
            )
        )
    }

    /// Focus left to the page rings the whole of it (#4152).
    @Test("a click that closes the well leaves the page no focus")
    func clickLeavesNoFocus() throws {
        let model = try Self.squashed("SettingsModel+LuaWell")
        #expect(
            model.contains(
                "guard!SettingsInputSource.movesFocuselse{return}"
                    + "NSApp?.windows.first{$0.delegateis"
                    + "SettingsWindowController}?"
                    + ".makeFirstResponder(nil)"
            )
        )
        #expect(
            try Self.squashed("SettingsModel+OpenRow").contains(
                "guardleft!=openelse{return}nav.openRow=left"
                    + "dropClickedFocus()}funcreopenRow("
            )
        )
        let revert = try Self.squashed("SettingsDiffRowSource+Live")
        #expect(
            revert.contains(
                "letwas=nav.openRowrevertingUnderOpenSpace{revert()}"
                    + "ifwas?.id!=nav.openRow?.id"
                    + "||was?.well?.id!=nav.luaWell?.id{"
                    + "dropClickedFocus()}"
            )
        )
        // The row's part of a close: its caret and its spoken fault.
        let well = try Self.squashed("Components/Lua/LuaWell")
        #expect(well.contains("model.closeLuaWell()onClose(.done)"))
        #expect(well.contains("model.cancelLuaWell()onClose(.cancel)"))
        // Both ways a click closes it, whatever was clicked.
        for door in ["funccloseLuaWell()", "funccancelLuaWell()"] {
            let start = try #require(model.range(of: door)).upperBound
            let end = try #require(
                model.range(
                    of: "dropClickedFocus()}",
                    range: start..<model.endIndex
                )
            )
            #expect(!model[start..<end.lowerBound].contains("func"))
        }
    }

    /// A page shorter than the window scrolls only once the well has
    /// grown it, so the scroll is asked for twice (#4152).
    @Test("an opening well is scrolled to again once it stands")
    func scrollsTwice() throws {
        let scroll = try Self.squashed("Components/Common/OpeningRow")
        #expect(
            scroll.contains("go()returnTask{@MainActorintry?awaitTask.sleep(")
        )
        #expect(
            scroll.contains(
                "guard!Task.isCancelled,isOpen()else{return}go()}"
            )
        )
        for (file, open) in [
            ("ShortcutsSection+Draft", "row!=nil&&model.nav.openRow?.id==row"),
            (
                "SpacesSection+Overrides",
                "space!=nil&&model.nav.openSpace==space"
            ),
        ] {
            let page = try Self.squashed("Sections/\(file)")
            #expect(
                page.contains(
                    "scroll.hold(proxy,reduceMotion:reduceMotion){\(open)}"
                ),
                "\(file)"
            )
        }
    }

    private static func squashed(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/\(file).swift"
                )
        ).filter { !$0.isWhitespace }
    }

    @Test("naming the layer, part or page shown keeps the well")
    func sameKeeps() throws {
        let (model, id) = try Self.model()
        Self.open(model, id)
        model.pickShortcutsLayer(KeyLayer.defaultName)
        model.pickShortcutsPart(.builtIn)
        model.navigate(to: .shortcuts)
        model.pickRoot(.advanced)
        #expect(model.nav.luaWell?.id == id)
    }

    /// The reopened well's Cancel goes back to the draft's text, which
    /// ↺ has just taken away.
    @Test("a row's revert closes the well over it, and no other")
    func revertCloses() throws {
        let (model, id) = try Self.model()
        model.openLuaWell(id)
        model.writeLuaWell(\.lua, "mid()", of: id)
        model.closeLuaWell()
        model.openLuaWell(id)
        var other = SettingsDiffRow.note(
            .shortcuts(.layers),
            label: "Lua",
            note: "edited"
        )
        other.revert = .lua
        model.revert(other)
        #expect(model.nav.luaWell?.id == id)
        var row = other
        row.revert = .census
        model.revert(row)
        #expect(Self.row(model)?.lua == "old()")
        #expect(model.nav.luaWell == nil)
        model.cancelLuaWell()
        #expect(Self.row(model)?.lua == "old()")
    }

    @Test("a refused Save gives the well back, with its Cancel")
    func refusedSaveKeeps() throws {
        let (model, id) = try Self.model()
        model.openLuaWell(id)
        model.writeLuaWell(\.lua, "typed()", of: id)
        let held = model.heldGlobals
        model.reload()
        #expect(model.nav.luaWell == nil)
        model.restoreGlobals(held)
        #expect(Self.row(model)?.lua == "typed()")
        #expect(model.nav.luaWell?.id == id)
        model.cancelLuaWell()
        #expect(Self.row(model)?.lua == "old()")
        // A row that is not on the page brings no well.
        model.reopenRow(.sequence(UUID(), key: nil))
        #expect(model.nav.luaWell == nil)
    }

    /// A reload keeps the ids of rows both sides share, so the rest are
    /// no longer told apart from one added by hand (`KeepBindingIDs`).
    @Test("a reload under a filter brings in none of its rows")
    func reloadUnderFilter() throws {
        LocalizationManager.shared.select("en")
        let model = makeTestModel()
        let tea = KeyBinding(lua: "tea()", kind: .custom, desc: "Tea")
        let hold = ShortcutsFilterHold()
        func ask() -> ShortcutsFilter {
            hold.filter(
                "tea",
                layer: KeyLayer.defaultName,
                segment: .personal,
                reloads: model.shortcutsPage.reloads,
                words: .english,
                entries: ShortcutsFilterRows.of(
                    model,
                    expander: .ofDraft(model, layer: KeyLayer.defaultName),
                    bindings: model.shortcutsLayerBindings,
                    layer: KeyLayer.defaultName
                ).all
            )
        }
        func show(_ names: [String]) {
            model.config.layers = [
                KeyLayer(
                    name: KeyLayer.defaultName,
                    bindings: [tea]
                        + names.map { KeyBinding(kind: .custom, desc: $0) }
                )
            ]
        }
        show([])
        #expect(ask().count == 1)
        let before = model.shortcutsPage.reloads
        model.reload()
        #expect(model.shortcutsPage.reloads == before + 1)
        show(["Coffee", "Cocoa"])
        #expect(ask().count == 1)
        // The control: with no reload, an added row joins.
        show(["Coffee", "Cocoa", "Milk"])
        #expect(ask().count > 1)
    }

    /// The field takes every Esc it is asked, so it hands one on where
    /// it has nothing to put back.
    @Test("Esc in a group field at rest cancels the well")
    func escapePasses() throws {
        func source(_ name: String) throws -> String {
            try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/" + name
                    )
            )
            .split(whereSeparator: \.isWhitespace)
            .joined()
        }
        let field = try source("Components/Lua/ShortcutGroupField.swift")
        #expect(field.contains(".onExitCommand(perform:escape)"))
        #expect(
            field.contains(
                "letstands=!startedNew&&text==naming.shown(group)"
                    + "ifstands,letonEscape{onEscape()}else{revert()}"
            )
        )
        let well = try source("Components/Lua/LuaWell.swift")
        #expect(well.contains("onEscape:cancel)"))
        let page = try source(
            "Components/Keybindings/Filter/ShortcutsSection+Filter.swift"
        )
        #expect(page.contains("reloads:model.shortcutsPage.reloads,"))
    }
}
