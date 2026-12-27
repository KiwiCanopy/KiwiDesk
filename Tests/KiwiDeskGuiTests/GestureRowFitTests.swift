import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A gesture row is one line (#4152 ▸ lane 5a, ui-designer): a card
/// draws its short words where every action it holds then fits, and
/// its symbols alone where not, decided once for the whole card from
/// the rows it holds, open or shut. A user's own Lua or app name may
/// still be cut at its tail.
///
/// Main-actor spend: two hosted lists and a few hosted triggers per
/// catalog; the faces are measured as text.
@Suite("Gesture rows fit on one line (#4152)")
@MainActor
struct GestureRowFitTests {
    /// The card's interior in a page column of `width`, less a
    /// showing legacy scroller.
    private static func interior(_ width: CGFloat) -> CGFloat {
        width - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
    }

    private static let narrowest = interior(SettingsShellWidth.narrowestColumn)

    private static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

    private let model = makeTestModel()

    private var catalog: SequenceActionCatalog {
        SequenceActionCatalog(
            expander: .ofDraft(model, layer: KeyLayer.defaultName)
        )
    }

    private func seeded(_ device: GestureInput.Device) -> [GestureKey] {
        GestureListEdits.rows(
            in: model.gestureLayerMap,
            on: device,
            scope: model.gestureScope
        )
    }

    @Test("words give way to symbols one point short of the widest action")
    func theRule() {
        let fit = GestureRowFit(
            word: 80,
            action: 150,
            reach: 28,
            recorder: 112
        )
        #expect(fit.columns(in: nil).word == 80)
        let words = GestureRowColumns(word: 80, reach: 28)
        let slack = fit.actionRoom(words, in: 1000) - fit.action
        #expect(fit.columns(in: 1000 - slack) == words)
        let bare = fit.columns(in: 999 - slack)
        #expect(bare.word == nil)
        #expect(bare.reach == 28)
        // What the words held goes to the actions.
        #expect(
            fit.actionRoom(bare, in: 500) - fit.actionRoom(words, in: 500)
                == 80 + GestureListRow.columnGap
                + GestureRowColumns.wordGap
        )
    }

    /// The fit reads what a row can open to, so opening one flips
    /// nothing: a family's directions count while the row is shut.
    @Test("a row's directions and axes count while it is shut")
    func openingFlipsNothing() throws {
        LocalizationManager.shared.select("en")
        let key = try #require(
            seeded(.trackpad).first { !$0.input.directions.isEmpty }
        )
        let names = GestureActionFaces.names(key.input)
        #expect(names.first == GestureListWords.short(key.input))
        for direction in key.input.directions {
            #expect(names.contains(GestureListWords.direction(direction)))
        }
        let faces = GestureActionFaces(
            key: key,
            action: model.gestureAction(key),
            catalog: catalog
        )
        let axes =
            GestureListEdits.splitsByAxis(key.input)
            ? GestureAxis.allCases.count : 0
        #expect(
            faces.all.count == 1 + axes + key.input.directions.count
        )
    }

    /// The whole line is inside the card at the narrowest column in
    /// every catalog, every row open, and the columns it draws are the
    /// ones the rule chose.
    @Test("the seeded cards fit the narrowest column in every catalog")
    func seededCardsFit() {
        defer { LocalizationManager.shared.select("en") }
        #expect(Self.codes.count >= 11)
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            for device in [GestureInput.Device.mouse, .trackpad] {
                let every = GestureListEdits.inputs(on: device).map {
                    GestureKey($0, [.control])
                }
                for keys in [seeded(device), every] {
                    let fit = GestureListCard.fit(
                        keys,
                        on: device,
                        in: model,
                        catalog: catalog
                    )
                    let columns = fit.columns(in: Self.narrowest)
                    let width = listWidth(keys, device, columns)
                    #expect(width > 200, "\(code) \(device)")
                    #expect(
                        width <= Self.narrowest + 0.5,
                        "\(code) \(device): \(width) in \(Self.narrowest)"
                    )
                    let room = fit.actionRoom(columns, in: Self.narrowest)
                    #expect(
                        room >= min(fit.action, 120),
                        "\(code) \(device): \(room)"
                    )
                }
            }
        }
    }

    /// Text measured is text drawn: a trigger is no wider than the
    /// measure the rule reads, and a lead's name fits its column.
    @Test("the measure is the drawing, in every catalog")
    func measureIsTheDrawing() {
        defer { LocalizationManager.shared.select("en") }
        let id = UUID()
        for code in Self.codes {
            LocalizationManager.shared.select(code)
            for face in [
                SequencePickFace(
                    id: id,
                    kind: .navigation,
                    lua: "",
                    title: GestureListWords.chooseAction
                ),
                SequencePickFace(
                    id: id,
                    kind: .navigation,
                    lua: "",
                    title: GestureListWords.family(.focus)
                ),
                SequencePickFace(
                    id: id,
                    kind: .application,
                    lua: KeybindingCatalog.appCommand("com.apple.finder"),
                    title: "Finder"
                ),
                SequencePickFace(
                    id: id,
                    kind: .custom,
                    lua: "KiwiDesk.reload_config()",
                    title: "Tidy the desk"
                ),
            ] {
                let title = face.title(in: catalog)
                let fit = GestureRowFit(
                    names: [title],
                    faces: [face],
                    catalog: catalog,
                    reach: 0
                )
                let menu = SequenceActionMenu(
                    face: face,
                    catalog: catalog,
                    spokenLabel: title,
                    pins: [],
                    plainInk: SettingsTheme.ink,
                    onPick: { _ in },
                    onEditLua: {},
                    request: .constant(nil)
                )
                let drawn = NSHostingView(rootView: menu.fixedSize())
                    .fittingSize.width
                #expect(drawn > 20, "\(code)")
                #expect(
                    drawn <= fit.action + 0.5
                        && drawn > fit.action - 3,
                    "\(code) “\(title)”: \(drawn), \(fit.action)"
                )
            }
            let columns = GestureRowColumns(
                word: GestureListEdits.inputs(on: .mouse)
                    .flatMap(GestureActionFaces.names)
                    .map { GestureRowFit.width($0) }.max()
            )
            for input in GestureListEdits.inputs(on: .mouse) {
                for direction in input.directions {
                    let name = GestureListWords.direction(direction)
                    let lead = GestureArrowLead(name: name) {
                        GlyphImage(
                            GestureListWords.direction(symbol: direction)
                        )
                    }
                    .environment(\.gestureColumns, columns)
                    let drawn = NSHostingView(rootView: lead.fixedSize())
                        .fittingSize.width
                    #expect(drawn <= columns.lead, "\(code) \(name)")
                }
            }
        }
    }

    /// The picker a "Shortcut…" pick swaps in shows a name of the
    /// user's, which is cut at the slot's end, never past the card.
    @Test("a long Apple Shortcut's name is cut while choosing")
    func choosingStaysInTheSlot() {
        let name = String(repeating: "Sort the inbox ", count: 12)
        let doors = GestureActionDoors(
            choosingApp: .constant(false),
            choosingShortcut: .constant(true),
            editingLua: .constant(nil),
            picking: .constant(nil),
            core: model.core,
            id: UUID(),
            current: AppleShortcutAction.action(name),
            subject: "",
            write: { _ in }
        ) { EmptyView() }
        #expect(GestureRowFit.width(name) > 400)
        let width = NSHostingController(rootView: doors)
            .sizeThatFits(in: CGSize(width: 120, height: 40)).width
        #expect(width > 60 && width <= 120.5, "\(width)")
    }

    /// The width a card's rows ask for, every row open.
    private func listWidth(
        _ keys: [GestureKey],
        _ device: GestureInput.Device,
        _ columns: GestureRowColumns
    ) -> CGFloat {
        let entries = keys.map { GestureListEntry($0) }
        let offered = GestureListEdits.inputs(on: device)
        let list = VStack(alignment: .leading, spacing: 10) {
            ForEach(entries) { entry in
                GestureListRow(
                    model: model,
                    entry: .constant(entry),
                    others: [],
                    offered: offered,
                    catalog: catalog,
                    open: .constant(Set(entries.map(\.id))),
                    onUnbound: {},
                    onRemove: {}
                )
            }
        }
        .environment(\.gestureColumns, columns)
        .environmentObject(RecorderCoordinator())
        return NSHostingController(rootView: list)
            .sizeThatFits(in: CGSize(width: Self.narrowest, height: 4000))
            .width
    }
}
