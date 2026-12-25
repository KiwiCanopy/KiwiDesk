import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The KiwiHub page's edits, and what the other pages say of a side
/// it turned off (#4166).
@Suite("KiwiHub page (#4166)")
@MainActor
struct KiwiHubSidesPageTests {
    private func makeModel() -> SettingsModel {
        LocalizationManager.shared.select("en")
        let model = makeTestModel(core: makeTestCore())
        model.guiManaged = true
        return model
    }

    @Test("a tick turns a side off and on, and keeps its place")
    func tick() {
        let model = makeModel()
        model.setKiwiHubSide(.view, on: false)
        #expect(model.core.kiwiHubSides == [.windows, .shortcuts, .desktops])
        #expect(!model.isKiwiHubSideOn(.view))
        #expect(model.appWide.kiwiHubSides.ordered == KiwiHubSide.allCases)
        model.setKiwiHubSide(.view, on: true)
        #expect(model.core.kiwiHubSides == KiwiHubSide.allCases)
    }

    @Test("the last side stays on")
    func lastSide() {
        let model = makeModel()
        for side in KiwiHubSide.allCases {
            model.setKiwiHubSide(side, on: false)
        }
        #expect(model.core.kiwiHubSides == [.desktops])
    }

    @Test("Move Up and Move Down go one place and stop at the ends")
    func steps() {
        let model = makeModel()
        model.stepKiwiHubSide(.windows, by: -1)
        #expect(model.appWide.kiwiHubSides.ordered == KiwiHubSide.allCases)
        model.stepKiwiHubSide(.windows, by: 1)
        let moved: [KiwiHubSide] = [.shortcuts, .windows, .view, .desktops]
        #expect(model.appWide.kiwiHubSides.ordered == moved)
        model.stepKiwiHubSide(.desktops, by: 1)
        #expect(model.appWide.kiwiHubSides.ordered == moved)
        model.stepKiwiHubSide(.windows, by: -1)
        #expect(model.appWide.kiwiHubSides.ordered == KiwiHubSide.allCases)
    }

    @Test("a drop writes the order it was dropped in")
    func reorder() {
        let model = makeModel()
        let order: [KiwiHubSide] = [.desktops, .view, .windows, .shortcuts]
        model.reorderKiwiHubSides(order)
        #expect(model.core.kiwiHubSides == order)
    }

    @Test("under init.lua the page writes nothing")
    func luaOwned() {
        let model = makeModel()
        model.guiManaged = false
        #expect(model.kiwiHubSidesReason == .appWideLuaOwned)
        model.setKiwiHubSide(.view, on: false)
        model.stepKiwiHubSide(.windows, by: 1)
        #expect(model.core.kiwiHubSides == KiwiHubSide.allCases)
        model.guiManaged = true
        #expect(model.kiwiHubSidesReason == nil)
    }

    @Test("the summary counts the sides that are on")
    func summary() {
        let model = makeModel()
        model.setKiwiHubSide(.windows, on: false)
        #expect(
            HomeCardContent.subtitle(for: .kiwiHub, model: model)
                == "Sides on: 3 of 4"
        )
    }

    /// The chord macOS answers is no conflict while the side is off,
    /// and a clash with another row still is.
    @Test("an off side's chord is macOS's, yet still reserved")
    func conflicts() {
        let model = makeModel()
        // ⌘M minimizes, and no setting switches it off.
        let opener = KeyBinding(
            combo: "command+m",
            lua: KiwiHubSide.view.lua
        )
        let other = KeyBinding(
            combo: "command+m",
            lua: "KiwiDesk.toggle_floating()"
        )
        func reads(_ rows: [KeyBinding]) -> Bool {
            model.conflictReading(for: opener, in: rows, system: .unread)
                != nil
        }
        func set(_ rows: [KeyBinding]) {
            model.config.layers = [
                KeyLayer(name: KeyLayer.defaultName, bindings: rows)
            ]
        }
        set([opener])
        #expect(model.actionableConflicts().count == 1)
        #expect(reads([opener]))
        model.setKiwiHubSide(.view, on: false)
        #expect(model.actionableConflicts().isEmpty)
        #expect(!reads([opener]))
        model.noteRecordedCombo(opener, in: [opener])
        #expect(model.keybindingWarning == nil)
        set([opener, other])
        // Both rows say it, the off side's own among them.
        #expect(reads([opener, other]))
        #expect(model.actionableConflicts().count == 2)
        model.noteRecordedCombo(opener, in: [opener, other])
        #expect(model.keybindingWarning != nil)
    }

    @Test("an off side's openers alone are marked, the caption silent")
    func marking() {
        let model = makeModel()
        let rows = [
            KeybindingCatalog.jumpToWindow, KeybindingCatalog.jumpToLastApp,
            KeybindingCatalog.showLayoutPicker,
        ]
        #expect(
            model.markingOffSides(rows).allSatisfy { $0.unavailable == nil }
        )
        model.setKiwiHubSide(.windows, on: false)
        #expect(
            model.markingOffSides(rows).map(\.unavailable)
                == [.sideOff, .sideOff, nil]
        )
        #expect(ShortcutGap.caption(for: [.sideOff]) == nil)
        #expect(
            ShortcutGap.caption(for: [.sideOff, .noMoves])
                == ShortcutGap.noMoves.hint
        )
    }

    @Test("a gesture is marked by the action that opens an off side")
    func gestures() {
        let model = makeModel()
        let view = LuaAction(lua: KiwiHubSide.view.lua)
        let last = LuaAction(lua: KiwiHubSide.lastAppLua)
        let split = GestureAction.split(GestureSplit(arms: [.left: view]))
        func hints() -> [String?] {
            [
                model.sideOffHint(.run(view)), model.sideOffHint(.run(last)),
                model.sideOffHint(split, toward: .left),
                model.sideOffHint(split, toward: .right),
                model.sideOffHint(split), model.sideOffHint(nil),
            ]
        }
        #expect(hints().allSatisfy { $0 == nil })
        model.setKiwiHubSide(.view, on: false)
        let off = ShortcutGap.sideOff.hint
        #expect(hints() == [off, nil, off, nil, nil, nil])
        model.setKiwiHubSide(.windows, on: false)
        #expect(hints() == [off, off, off, nil, nil, nil])
    }

    @Test("both links sit where the sentence puts them")
    func linksSit() {
        let slot = CrossReferenceRow.linkSlot
        #expect(KiwiHubSideWords.foot.contains(slot))
        #expect(KiwiHubSideWords.offLink.contains(slot))
    }

    @Test("Simple shows the first three sides that are on")
    func simple() {
        #expect(
            SimpleKiwiHubKeys.sides(on: KiwiHubSide.allCases)
                == [.windows, .shortcuts, .view]
        )
        #expect(SimpleKiwiHubKeys.sides(on: [.desktops]) == [.desktops])
        for side in KiwiHubSide.allCases {
            #expect(KeybindingCatalog.opener(of: side).lua == side.lua)
        }
    }

    // MARK: - Wiring

    private func squashed(_ path: String, _ declaration: String) throws
        -> String
    {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        let text = try SourceScan.strippedSource(at: url)
        let body = try #require(
            SourceScan.declarationBody(after: declaration, in: text)
        )
        return body.split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("the list draws one row per side, whatever its state")
    func listShape() throws {
        let list = try squashed(
            "Components/KiwiHub/KiwiHubSideList.swift",
            "struct KiwiHubSideList: View"
        )
        for needle in [
            "ForEach(order,id:\\.self){item($0)}",
            "row(side).focusable(held(side)).focused($focused,equals:side)"
                + ".accessibilityElement(children:.combine)"
                + ".rowActions{actions(side)}",
            "ifheld(side){note(KiwiHubSideWords.minimum)}",
            "ifside==.windows,!model.isKiwiHubSideOn(side){"
                + "note(KiwiHubSideWords.lastAppOff)}",
            "set:{tick(side,on:$0)}",
            "guardisEnabledelse{return}tick(side,on:!on)",
            "model.setKiwiHubSide(",
            // A drag cut off by another app still lands (#299).
            ".onChange(of:activeState){_,nowinifnow!=.key,"
                + "dragged!=nil{endDrag()}}",
            // The box alone greys, never the name beside it.
            "{EmptyView()}.toggleStyle(.checkbox).labelsHidden()"
                + ".accessibilityLabel(label(side)).modifier(GreyOut("
                + "active:held(side),help:KiwiHubSideWords.minimum))"
                + "name(side)",
            "isEnabled&&model.appWide.kiwiHubSides.isLast(side)",
            "guardisEnabled,dragged==nilelse{return}",
            ".help(isEnabled?LayoutCycleWords.dragHelp:\"\")",
            "ShortcutsOpenBinding.openerChord(",
            "dimmed:!model.isKiwiHubSideOn(side)",
        ] {
            #expect(
                list.occurrences(of: needle) == 1,
                Comment(rawValue: needle)
            )
        }
    }

    @Test("the card greys under init.lua and says why")
    func cardGreys() throws {
        let card = try squashed(
            "Components/KiwiHub/KiwiHubSidesCard.swift",
            "struct KiwiHubSidesCard: View"
        )
        #expect(card.contains(".modifier(GreyOut(active:luaOwned,"))
        #expect(
            card.contains(
                "ifluaOwned{Text(GeneralGateHelp.sentence(for:.luaOwned))"
            )
        )
        // One reason and no second instruction while it greys.
        #expect(
            card.contains(
                "}else{CrossReferenceRow(prose:KiwiHubSideWords.foot,"
            )
        )
    }

    @Test("a shortcut or gesture of an off side dims and links here")
    func otherPages() throws {
        let family = try squashed(
            "Components/Keybindings/KeybindingGroups.swift",
            "struct KeybindingFamilyRows: View"
        )
        #expect(family.contains("model.markingOffSides(expander."))
        let lua = try squashed(
            "Components/Lua/AdvancedLuaGroup+Row.swift",
            "func row("
        )
        #expect(
            lua.contains(
                ".keybindingRowStyle(unavailable:opensOff?"
                    + "ShortcutGap.sideOff.hint:nil)"
            )
        )
        #expect(
            lua.contains("ifopensOff{KiwiHubSideOffNote(model:model)}")
        )
        #expect(family.contains("KiwiHubSideOffNote(model:model)"))
        for (path, view) in [
            ("GestureListRow.swift", "struct GestureListRow: View"),
            (
                "GestureDirectionRows.swift",
                "struct GestureDirectionRow: View"
            ),
        ] {
            let row = try squashed("Components/Gestures/" + path, view)
            #expect(
                row.contains(".keybindingRowStyle(unavailable:sideOffHint)"),
                Comment(rawValue: path)
            )
            #expect(
                row.contains(
                    "ifsideOffHint!=nil{KiwiHubSideOffNote(model:model)"
                ),
                Comment(rawValue: path)
            )
        }
    }
}
