import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The KiwiHub page's edits and its list (#4166);
/// `KiwiHubOffSideRowTests` owns what the other pages say.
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
        #expect(model.core.kiwiHubSides == KiwiHubSides().shown)
    }

    @Test("the last side stays on")
    func lastSide() {
        let model = makeModel()
        for side in KiwiHubSides().shown {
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
        let moved: [KiwiHubSide] = [
            .shortcuts, .windows, .view, .desktops, .clipboard,
        ]
        #expect(model.appWide.kiwiHubSides.ordered == moved)
        model.stepKiwiHubSide(.clipboard, by: 1)
        #expect(model.appWide.kiwiHubSides.ordered == moved)
        model.stepKiwiHubSide(.windows, by: -1)
        #expect(model.appWide.kiwiHubSides.ordered == KiwiHubSide.allCases)
    }

    @Test("a drop writes the order it was dropped in")
    func reorder() {
        let model = makeModel()
        let order: [KiwiHubSide] = [
            .desktops, .clipboard, .view, .windows, .shortcuts,
        ]
        model.reorderKiwiHubSides(order)
        #expect(model.appWide.kiwiHubSides.ordered == order)
        #expect(
            model.core.kiwiHubSides == order.filter { $0 != .clipboard }
        )
    }

    @Test("under init.lua the page writes nothing")
    func luaOwned() {
        let model = makeModel()
        model.guiManaged = false
        #expect(model.kiwiHubSidesReason == .appWideLuaOwned)
        model.setKiwiHubSide(.view, on: false)
        model.stepKiwiHubSide(.windows, by: 1)
        #expect(model.core.kiwiHubSides == KiwiHubSides().shown)
        model.guiManaged = true
        #expect(model.kiwiHubSidesReason == nil)
    }

    @Test("the summary counts the sides that are on")
    func summary() {
        let model = makeModel()
        model.setKiwiHubSide(.windows, on: false)
        #expect(
            PageSummary.subtitle(for: .kiwiHub, model: model)
                == "Sides on: 3 of 5"
        )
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

    @Test("a shortcut row opens each side")
    func rowsFollowTheSides() {
        let drawn = ShortcutsFamilyRows(
            spaces: [],
            icons: [:],
            desktops: .none,
            resizeStep: 42,
            layerNames: [KeyLayer.defaultName],
            currentLayer: KeyLayer.defaultName
        )
        let rosters = [
            KeybindingCatalog.navigationGroups(spaces: [])
                .flatMap(\.commands),
            SettingKey.allCases.compactMap(drawn.rows(for:)).flatMap(\.self),
        ].map { Set($0.map(\.lua)) }
        for side in KiwiHubSide.allCases {
            for listed in rosters {
                #expect(listed.contains(side.lua))
            }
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
            "dragOrder??stored",
            "varstored:[KiwiHubSide]{model.appWide.kiwiHubSides.ordered}",
            "row(side).focusable(held(side)).focused($focused,equals:side)"
                + ".environment(\\.isEnabled,live(side))"
                + ".accessibilityElement(children:.combine)"
                + ".accessibilityLabel(spoken(side))"
                + ".disabled(held(side))"
                + ".rowActions{actions(side)}"
                + ".modifier(GreyOut(active:isEnabled&&!live(side),",
            "ifheld(side){note(minimum)}",
            "ifside==.clipboard{ClipboardSideNotes(model:model)",
            // The Clipboard box answers where init.lua owns the rest.
            "isEnabled&&(side==.clipboard||!locked)",
            "ifside==.windows,!model.isKiwiHubSideOn(side){"
                + "note(KiwiHubSideWords.lastAppOff)}",
            "set:{tick(side,on:$0)}",
            "guardlive(side),boxReason(side)==nilelse{return}"
                + "tick(side,on:!on)",
            "model.setKiwiHubSide(",
            // A drag cut off by another app still lands (#299).
            ".onChange(of:activeState){_,nowinifnow!=.key,"
                + "dragged!=nil{endDrag()}}",
            // The box alone greys, never the name beside it.
            "{EmptyView()}.toggleStyle(.checkbox).labelsHidden()"
                + ".modifier(GreyOut("
                + "active:boxReason(side)!=nil,help:boxReason(side)??\"\"))"
                + "name(side)}}",
            "isEnabled&&!locked&&model.appWide.kiwiHubSides.isLast(side)",
            "varmovable:Bool{isEnabled&&!locked}",
            ".gesture(drag(side),including:movable?.all:.none)"
                + ".dimsWhenDisabled().modifier(GreyOut(active:!movable))",
            "guardmovable,dragged==nilelse{return}",
            ".help(movable?LayoutCycleWords.dragHelp:\"\")",
            "ShortcutsOpenBinding.openerChord(",
            "dimmed:!model.isKiwiHubSideOn(side)",
        ] {
            #expect(
                list.occurrences(of: needle) == 1,
                Comment(rawValue: needle)
            )
        }
    }

    @Test("the card says under init.lua what is set there")
    func cardGreys() throws {
        let card = try squashed(
            "Components/KiwiHub/KiwiHubSidesCard.swift",
            "struct KiwiHubSidesCard: View"
        )
        // The rows grey, never the card: Clipboard has no other
        // switch in Settings (#4167).
        #expect(!card.contains("GreyOut("))
        #expect(card.contains("ifluaOwned{Text(KiwiHubSideWords.luaOwned)"))
        // One reason and no second instruction while it greys.
        #expect(
            card.contains(
                "}else{CrossReferenceRow(prose:KiwiHubSideWords.foot,"
            )
        )
    }
}
